"""Compute exact pixel alpha contours from a Black (#000000) / White (#FFFFFF) screenshot pair."""
import argparse
import json
from pathlib import Path
import struct
import sys
import zlib


class ImageError(ValueError):
    pass


def _paeth(a, b, c):
    p = a + b - c
    pa = abs(p - a)
    pb = abs(p - b)
    pc = abs(p - c)
    if pa <= pb and pa <= pc:
        return a
    if pb <= pc:
        return b
    return c


def _read_png(raw, require_opaque=False):
    if not raw.startswith(b'\x89PNG\r\n\x1a\n'):
        raise ImageError('Invalid PNG signature')
    pos = 8
    width = height = bit_depth = color_type = None
    idat = bytearray()
    while pos + 8 <= len(raw):
        length, ctype = struct.unpack('>I4s', raw[pos:pos + 8])
        pos += 8
        chunk = raw[pos:pos + length]
        pos += length + 4  # skip CRC
        if ctype == b'IHDR':
            width, height, bit_depth, color_type, comp, filt, interlace = struct.unpack('>IIBBBBB', chunk)
            if bit_depth != 8 or comp != 0 or filt != 0 or interlace != 0:
                raise ImageError('Only non-interlaced 8-bit PNG screenshots are supported')
        elif ctype == b'tRNS' and require_opaque:
            raise ImageError('Use an opaque screenshot without PNG transparency')
        elif ctype == b'IDAT':
            idat.extend(chunk)
        elif ctype == b'IEND':
            break
    if width is None or color_type not in (0, 2, 4, 6):
        raise ImageError(f'Unsupported PNG color type: {color_type}')
    channels = {0: 1, 2: 3, 4: 2, 6: 4}[color_type]
    bpp = channels
    stride = width * bpp
    decomp = zlib.decompress(bytes(idat))
    if len(decomp) < height * (stride + 1):
        raise ImageError('Truncated PNG pixel stream')
    rgb = bytearray(width * height * 3)
    prev = bytearray(stride)
    idx = 0
    for y in range(height):
        ftype = decomp[idx]
        idx += 1
        row = bytearray(decomp[idx:idx + stride])
        idx += stride
        if ftype == 1:
            for i in range(bpp, stride):
                row[i] = (row[i] + row[i - bpp]) & 0xFF
        elif ftype == 2:
            for i in range(stride):
                row[i] = (row[i] + prev[i]) & 0xFF
        elif ftype == 3:
            for i in range(stride):
                left = row[i - bpp] if i >= bpp else 0
                row[i] = (row[i] + ((left + prev[i]) >> 1)) & 0xFF
        elif ftype == 4:
            for i in range(stride):
                left = row[i - bpp] if i >= bpp else 0
                up = prev[i]
                up_left = prev[i - bpp] if i >= bpp else 0
                row[i] = (row[i] + _paeth(left, up, up_left)) & 0xFF
        elif ftype != 0:
            raise ImageError(f'Unsupported PNG filter type {ftype}')
        prev = row
        if require_opaque and channels in (2, 4) and any(a != 255 for a in row[channels-1::channels]):
            raise ImageError('Transparent screenshot could reveal hidden pixels')
        base = y * width * 3
        if channels >= 3:
            for x in range(width):
                s = x * channels
                d = base + x * 3
                rgb[d] = row[s]
                rgb[d + 1] = row[s + 1]
                rgb[d + 2] = row[s + 2]
        else:
            for x in range(width):
                v = row[x * channels]
                d = base + x * 3
                rgb[d] = v
                rgb[d + 1] = v
                rgb[d + 2] = v
    return width, height, bytes(rgb)


def _read_tga(raw, require_opaque=False):
    if len(raw) < 18:
        raise ImageError('Truncated TGA header')
    id_len, cmap_type, image_type = raw[0], raw[1], raw[2]
    width, height, depth, descriptor = struct.unpack('<HHBB', raw[12:18])
    if cmap_type != 0 or image_type not in (2, 10) or depth not in (24, 32):
        raise ImageError(f'Unsupported TGA format (type={image_type}, depth={depth})')
    bpp = depth // 8
    pos = 18 + id_len
    total = width * height
    pixels = bytearray(total * 3)
    top_origin = bool(descriptor & 0x20)

    def put(idx_px, b, g, r):
        y = idx_px // width
        x = idx_px % width
        if not top_origin:
            y = height - 1 - y
        off = (y * width + x) * 3
        pixels[off] = r
        pixels[off + 1] = g
        pixels[off + 2] = b

    def pixel(offset):
        if require_opaque and bpp == 4 and descriptor & 15 and raw[offset + 3] != 255:
            raise ImageError('Transparent screenshot could reveal hidden pixels')
        return raw[offset], raw[offset + 1], raw[offset + 2]

    if image_type == 2:
        for i in range(total):
            b, g, r = pixel(pos)
            pos += bpp
            put(i, b, g, r)
    else:
        i = 0
        while i < total:
            hdr = raw[pos]
            pos += 1
            count = (hdr & 0x7F) + 1
            if hdr & 0x80:
                b, g, r = pixel(pos)
                pos += bpp
                for _ in range(count):
                    put(i, b, g, r)
                    i += 1
            else:
                for _ in range(count):
                    b, g, r = pixel(pos)
                    pos += bpp
                    put(i, b, g, r)
                    i += 1
    return width, height, bytes(pixels)


def _read_bmp(raw):
    if len(raw) < 54 or raw[:2] != b'BM':
        raise ImageError('Invalid BMP header')
    offset = struct.unpack('<I', raw[10:14])[0]
    width, height, planes, bpp, comp = struct.unpack('<iiHHI', raw[18:34])
    if planes != 1 or comp != 0 or bpp not in (24, 32):
        raise ImageError(f'Unsupported BMP format (bpp={bpp}, comp={comp})')
    top_down = height < 0
    height = abs(height)
    step = bpp // 8
    row_bytes = ((width * step + 3) // 4) * 4
    rgb = bytearray(width * height * 3)
    for y in range(height):
        src_y = y if top_down else (height - 1 - y)
        row_start = offset + src_y * row_bytes
        dst_start = y * width * 3
        for x in range(width):
            s = row_start + x * step
            d = dst_start + x * 3
            rgb[d] = raw[s + 2]
            rgb[d + 1] = raw[s + 1]
            rgb[d + 2] = raw[s]
    return width, height, bytes(rgb)


def load_rgb(path, *, require_opaque=False):
    raw = Path(path).read_bytes()
    if raw.startswith(b'\x89PNG\r\n\x1a\n'):
        return _read_png(raw, require_opaque)
    if raw.startswith(b'BM'):
        return _read_bmp(raw)
    if Path(path).suffix.lower() == '.tga':
        return _read_tga(raw, require_opaque)
    raise ImageError(f'Unsupported image format (use lossless PNG, TGA, or BMP): {path}')


def measure_box_alpha(black_rgb, white_rgb, width, height, pixel_range, offset_x=0, offset_y=0, threshold=0.01):
    if not isinstance(pixel_range, dict) or 'left' not in pixel_range:
        return {'status': 'Nicht verfügbar', 'reason': 'Keine Pixelkalibrierung im Profil'}
    if not 0 <= threshold < 1:
        raise ImageError("Threshold must be between 0 (inclusive) and 1 (exclusive)")
    if (pixel_range['left'] + offset_x < 0 or pixel_range['top'] + offset_y < 0
            or pixel_range['right'] + offset_x > width or pixel_range['bottom'] + offset_y > height):
        return {'status': 'Nicht verifiziert', 'reason': 'Beschnitt der Messfläche'}
    left = max(0, int(pixel_range['left']) + offset_x)
    top = max(0, int(pixel_range['top']) + offset_y)
    right = min(width, int(pixel_range['right']) + offset_x)
    bottom = min(height, int(pixel_range['bottom']) + offset_y)
    if left >= right or top >= bottom:
        return {'status': 'Nicht verfügbar', 'reason': 'Pixelbereich liegt außerhalb der Aufnahme'}

    min_x, min_y = right, bottom
    max_x, max_y = left - 1, top - 1
    opaque = semi = transparent = 0
    for y in range(top, bottom):
        row = y * width * 3
        for x in range(left, right):
            i = row + x * 3
            dr = white_rgb[i] - black_rgb[i]
            dg = white_rgb[i+1] - black_rgb[i+1]
            db = white_rgb[i+2] - black_rgb[i+2]
            if min(dr, dg, db) < -2 or max(dr, dg, db) - min(dr, dg, db) > 4:
                return {'status': 'Nicht verifiziert', 'reason': 'Falsche Reihenfolge oder veränderter Bildinhalt'}
            diff = (dr + dg + db) / 765.0
            alpha = max(0.0, min(1.0, 1.0 - diff))
            if alpha > threshold:
                if x < min_x:
                    min_x = x
                if x > max_x:
                    max_x = x
                if y < min_y:
                    min_y = y
                if y > max_y:
                    max_y = y
                if alpha >= 0.99:
                    opaque += 1
                else:
                    semi += 1
            else:
                transparent += 1

    total = opaque + semi + transparent
    if max_x < min_x or max_y < min_y:
        return {
            'status': 'Nicht verifiziert', 'reason': 'Keine sichtbaren Pixel',
            'method': 'Difference-Matting (#000000/#FFFFFF)',
            'threshold': threshold,
            'visiblePixelRange': None,
            'opaquePixels': 0,
            'semiTransparentPixels': 0,
            'transparentPixels': total,
            'coverage': 0.0,
        }

    vis_left = min_x - offset_x
    vis_top = min_y - offset_y
    vis_right = (max_x + 1) - offset_x
    vis_bottom = (max_y + 1) - offset_y
    return {
        'status': 'Verifiziert (Alpha-Paar)',
        'method': 'Difference-Matting (#000000/#FFFFFF)',
        'threshold': threshold,
        'visiblePixelRange': {
            'left': vis_left,
            'top': vis_top,
            'right': vis_right,
            'bottom': vis_bottom,
            'width': vis_right - vis_left,
            'height': vis_bottom - vis_top,
        },
        'insetPx': {
            'left': vis_left - int(pixel_range['left']),
            'top': vis_top - int(pixel_range['top']),
            'right': int(pixel_range['right']) - vis_right,
            'bottom': int(pixel_range['bottom']) - vis_bottom,
        },
        'opaquePixels': opaque,
        'semiTransparentPixels': semi,
        'transparentPixels': transparent,
        'coverage': round((opaque + semi) / total, 6) if total else 0.0,
    }


def resolve_offsets(profile, width, height, offset_x, offset_y):
    if offset_x is not None and offset_y is not None:
        return offset_x, offset_y
    screen = profile.get('screenResolution')
    origin = profile.get('previewOriginPx')
    if (isinstance(screen, dict) and screen.get('width') == width and screen.get('height') == height
            and isinstance(origin, dict) and isinstance(origin.get('x'), (int, float))
            and isinstance(origin.get('y'), (int, float))):
        return (
            round(origin['x']) if offset_x is None else offset_x,
            round(origin['y']) if offset_y is None else offset_y,
        )
    return offset_x or 0, offset_y or 0


def enrich_profile(profile, black_path, white_path, offset_x=None, offset_y=None, threshold=0.01):
    bw, bh, black_rgb = load_rgb(black_path)
    ww, wh, white_rgb = load_rgb(white_path)
    if (bw, bh) != (ww, wh):
        raise ImageError(f'Screenshot size mismatch: black={bw}x{bh}, white={ww}x{wh}')
    profile['verification'] = 'Nicht verifiziert'
    for region in profile.get('regions') or []:
        region.pop('alphaContour', None)

    def reject(reason):
        profile['alphaContour'] = {'status': 'Nicht verifiziert', 'reason': reason}
        return profile

    ref = profile.get('reference') or {}
    if profile.get('stale'):
        return reject('Veraltete Messung. Bitte neu vermessen.')
    if profile.get('camera'):
        return reject('Für ein Alpha-Paar zuerst die Ansicht zurücksetzen')
    if profile.get('clipped'):
        return reject('Auswahl in der Vorschau beschnitten')
    screen = profile.get('screenResolution', {})
    full = (screen.get('width'), screen.get('height')) == (bw, bh)
    if profile.get('simulation'):
        if not full or not ref.get('captureRange') or offset_x is not None or offset_y is not None:
            return reject('Simulation erfordert ein vollständiges Bild mit physischen Messwerten')
        key, ox, oy = 'captureRange', 0, 0
    else:
        preview = profile.get('previewResolution', {})
        if screen.get('width') and not full and (bw, bh) != (preview.get('width'), preview.get('height')) and offset_x is None and offset_y is None:
            return reject('Bildgröße passt weder zu Bildschirm noch Vorschau')
        key = 'pixelRange'
        ox, oy = resolve_offsets(profile, bw, bh, offset_x, offset_y)

    # A clean capture must have free black/white background in the corners.
    corners = [0, (bw-1)*3, (bh-1)*bw*3, (bw*bh-1)*3]
    if sum(max(black_rgb[i:i+3]) <= 2 and min(white_rgb[i:i+3]) >= 253 for i in corners) < 2:
        return reject('Schwarz-Weiß-Kontrollflächen fehlen oder sind vertauscht')

    def measure(area):
        result = measure_box_alpha(black_rgb, white_rgb, bw, bh, area.get(key), ox, oy, threshold)
        result['coordinates'] = 'screenPx' if key == 'captureRange' else 'previewPx'
        return result

    contour = measure(ref)
    profile['alphaContour'] = contour
    if contour.get('status') == 'Verifiziert (Alpha-Paar)':
        profile['verification'] = 'Alpha-Kontur verifiziert'
        for region in profile.get('regions') or []:
            if region.get('role') not in ('mask', 'layout'):
                result = measure(region)
                if result['status'] == 'Verifiziert (Alpha-Paar)':
                    result['status'] = 'Gesamtbild im Regionsrechteck'
                region['alphaContour'] = result
    return profile


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--black', required=True, type=Path, help='Lossless screenshot on #000000 (PNG/TGA/BMP)')
    parser.add_argument('--white', required=True, type=Path, help='Lossless screenshot on #FFFFFF (PNG/TGA/BMP)')
    parser.add_argument('--profile', required=True, type=Path, help='Exported Forever UI Studio JSON file')
    parser.add_argument('--profile-id', help='Select a single profileId if --profile contains a JSON array')
    parser.add_argument('--out', required=True, type=Path, help='Destination path for enriched JSON')
    parser.add_argument('--offset-x', type=int, help='Override horizontal canvas offset in pixels')
    parser.add_argument('--offset-y', type=int, help='Override vertical canvas offset in pixels')
    parser.add_argument('--threshold', type=float, default=0.01, help='Minimum alpha considered visible (default 0.01)')
    args = parser.parse_args(argv)

    payload = json.loads(args.profile.read_text(encoding='utf-8'))
    if isinstance(payload, list):
        if not args.profile_id:
            raise ImageError('--profile-id is required when --profile is a JSON array.')
        matches = [item for item in payload if isinstance(item, dict) and item.get('profileId') == args.profile_id]
        if len(matches) != 1:
            raise ImageError(f'Profile {args.profile_id!r} not uniquely found in array.')
        enrich_profile(matches[0], args.black, args.white, args.offset_x, args.offset_y, args.threshold)
    elif isinstance(payload, dict):
        enrich_profile(payload, args.black, args.white, args.offset_x, args.offset_y, args.threshold)
    else:
        raise ImageError('Unsupported JSON root structure.')

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True) + '\n', encoding='utf-8')
    print(f'Wrote alpha-enriched profile to {args.out}')


if __name__ == '__main__':
    try:
        main()
    except (OSError, ImageError, json.JSONDecodeError) as exc:
        print('ERROR:', exc, file=sys.stderr)
        sys.exit(1)
