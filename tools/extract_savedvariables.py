"""Extract Forever UI Studio JSON profiles from WoW SavedVariables/ForeverUIStudio.lua."""
import argparse
import json
from pathlib import Path
import re
import sys


class LuaParseError(ValueError):
    pass


class LuaParser:
    """Safe recursive-descent parser for WoW SavedVariables Lua data files."""

    def __init__(self, text):
        self.text = text
        self.n = len(text)
        self.i = 0

    def skip_ws(self):
        while self.i < self.n:
            ch = self.text[self.i]
            if ch in ' \t\r\n':
                self.i += 1
            elif self.text.startswith('--', self.i):
                self.i += 2
                if self.text.startswith('[[', self.i):
                    end = self.text.find(']]', self.i + 2)
                    self.i = self.n if end == -1 else end + 2
                else:
                    end = self.text.find('\n', self.i)
                    self.i = self.n if end == -1 else end + 1
            else:
                break

    def parse_assignments(self):
        result = {}
        while True:
            self.skip_ws()
            if self.i >= self.n:
                break
            name = self.parse_ident()
            self.skip_ws()
            self.expect('=')
            val = self.parse_value()
            result[name] = val
            self.skip_ws()
            if self.i < self.n and self.text[self.i] == ';':
                self.i += 1
        return result

    def expect(self, ch):
        if self.i >= self.n or self.text[self.i] != ch:
            raise LuaParseError(f'Expected {ch!r} at offset {self.i}')
        self.i += 1

    def parse_ident(self):
        m = re.match(r'[A-Za-z_][A-Za-z0-9_]*', self.text[self.i:])
        if not m:
            raise LuaParseError(f'Expected identifier at offset {self.i}')
        self.i += m.end()
        return m.group(0)

    def parse_value(self):
        self.skip_ws()
        if self.i >= self.n:
            raise LuaParseError('Unexpected end of Lua input')
        ch = self.text[self.i]
        if ch == '{':
            return self.parse_table()
        if ch in ('"', "'"):
            return self.parse_string()
        if ch == '-' or ch.isdigit() or ch == '.':
            return self.parse_number()
        ident = self.parse_ident()
        if ident == 'true':
            return True
        if ident == 'false':
            return False
        if ident == 'nil':
            return None
        raise LuaParseError(f'Unexpected token {ident!r} at offset {self.i}')

    def parse_string(self):
        quote = self.text[self.i]
        self.i += 1
        out = []
        escapes = {'n': '\n', 'r': '\r', 't': '\t', '\\': '\\', '"': '"', "'": "'", 'a': '\a', 'b': '\b', 'f': '\f', 'v': '\v'}
        while self.i < self.n:
            ch = self.text[self.i]
            self.i += 1
            if ch == quote:
                return ''.join(out)
            if ch == '\\':
                if self.i >= self.n:
                    raise LuaParseError('Unterminated escape sequence')
                nxt = self.text[self.i]
                if nxt.isdigit():
                    digits = re.match(r'[0-9]{1,3}', self.text[self.i:]).group(0)
                    self.i += len(digits)
                    out.append(chr(int(digits)))
                elif nxt == 'x' and self.i + 2 < self.n:
                    hex_digits = self.text[self.i + 1:self.i + 3]
                    self.i += 3
                    out.append(chr(int(hex_digits, 16)))
                elif nxt == '\n':
                    self.i += 1
                    out.append('\n')
                else:
                    self.i += 1
                    out.append(escapes.get(nxt, nxt))
            else:
                out.append(ch)
        raise LuaParseError('Unterminated string literal')

    def parse_number(self):
        m = re.match(r'-?(?:0[xX][0-9a-fA-F]+|[0-9]+(?:\.[0-9]*)?(?:[eE][+-]?[0-9]+)?|\.[0-9]+(?:[eE][+-]?[0-9]+)?)', self.text[self.i:])
        if not m:
            raise LuaParseError(f'Invalid number at offset {self.i}')
        token = m.group(0)
        self.i += m.end()
        if token.lower().startswith(('0x', '-0x')):
            return int(token, 16)
        if '.' in token or 'e' in token or 'E' in token:
            return float(token)
        return int(token)

    def parse_table(self):
        self.expect('{')
        entries = []
        array_index = 1
        is_array = True
        while True:
            self.skip_ws()
            if self.i >= self.n:
                raise LuaParseError('Unterminated table')
            if self.text[self.i] == '}':
                self.i += 1
                break
            if self.text[self.i] == '[':
                self.i += 1
                key = self.parse_value()
                self.skip_ws()
                self.expect(']')
                self.skip_ws()
                self.expect('=')
                val = self.parse_value()
                entries.append((key, val))
                if not isinstance(key, int):
                    is_array = False
            else:
                save = self.i
                m = re.match(r'([A-Za-z_][A-Za-z0-9_]*)\s*=', self.text[self.i:])
                if m:
                    key = m.group(1)
                    self.i += m.end()
                    val = self.parse_value()
                    entries.append((key, val))
                    is_array = False
                else:
                    self.i = save
                    val = self.parse_value()
                    entries.append((array_index, val))
                    array_index += 1
            self.skip_ws()
            if self.i < self.n and self.text[self.i] in (',', ';'):
                self.i += 1
        if not entries:
            return {}
        if is_array and [k for k, _ in entries] == list(range(1, len(entries) + 1)):
            return [v for _, v in entries]
        return dict(entries)


def parse_savedvariables(text):
    data = LuaParser(text).parse_assignments()
    db = data.get('ForeverUIStudioDB')
    if not isinstance(db, dict):
        raise LuaParseError('ForeverUIStudioDB not found in SavedVariables file.')
    return db


def extract_profiles(db, field='profiles'):
    raw_profiles = db.get(field) or {}
    if not isinstance(raw_profiles, dict):
        raise LuaParseError(f'ForeverUIStudioDB.{field} must be a table.')
    profiles = []
    for profile_id in sorted(raw_profiles):
        entry = raw_profiles[profile_id]
        if not isinstance(entry, dict) or not isinstance(entry.get('json'), str):
            continue
        parsed = json.loads(entry['json'])
        if not isinstance(parsed, dict) or not parsed.get('profileId'):
            raise LuaParseError(f'Invalid embedded profile JSON for {profile_id}')
        profiles.append(parsed)
    return profiles


def extract_designs(db):
    raw_designs = db.get('designs') or {}
    if not isinstance(raw_designs, dict):
        raise LuaParseError('ForeverUIStudioDB.designs must be a table.')
    designs = []
    for name in sorted(raw_designs):
        entry = raw_designs[name]
        if not isinstance(entry, dict) or not isinstance(entry.get('json'), str):
            continue
        parsed = json.loads(entry['json'])
        if not isinstance(parsed, dict) or parsed.get('type') != 'ForeverUIStudioDesign':
            raise LuaParseError(f'Invalid embedded design JSON for {name}')
        designs.append({
            'designName': parsed.get('designName') or name,
            'data': parsed,
            'lua': entry.get('lua') if isinstance(entry.get('lua'), str) else None,
        })
    return designs


def plan_exports(args, profiles, pairs, designs):
    """Allocate case-insensitive names before writing, reserving JSON/Lua pairs together."""
    occupied = {}
    outputs = []

    def names(directory):
        directory = directory.resolve()
        if directory not in occupied:
            directory.mkdir(parents=True, exist_ok=True)
            occupied[directory] = {p.name.casefold() for p in directory.iterdir()}
        return occupied[directory]

    def encode(data):
        return json.dumps(data, ensure_ascii=False, indent=2 if args.pretty else None, sort_keys=True) + '\n'

    def reserve(directory, name, data, lua=None):
        used = names(directory)
        base = re.sub(r'[^A-Za-z0-9._-]+', '_', str(name)).strip('.')[:180] or 'unnamed'
        if re.fullmatch(r'CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9]', base.split('.')[0], re.I):
            base = '_' + base
        stem = base
        number = 1
        while any((stem + ext).casefold() in used for ext in ('.json', '.lua')):
            number += 1
            stem = f'{base}-{number}'
        if number > 1:
            print(f'Name collision. Appending suffix -{number} to the output filename.', file=sys.stderr)
        used.update((stem + ext).casefold() for ext in ('.json', '.lua'))
        outputs.append((directory / (stem + '.json'), encode(data)))
        if lua:
            outputs.append((directory / (stem + '.lua'), lua.rstrip() + '\n'))

    if args.out:
        used = names(args.out.parent)
        if args.out.name.casefold() in used:
            raise FileExistsError(f'Output already exists. Choose a new --out path: {args.out}')
        used.add(args.out.name.casefold())
        outputs.append((args.out, encode(profiles)))
    if args.split_dir:
        for profile in profiles:
            reserve(args.split_dir, profile['profileId'], profile)
    for pair in pairs:
        reserve(args.alpha_pairs_dir, pair['profileId'], pair)
    for design in designs:
        reserve(args.designs_dir, design['designName'], design['data'], design['lua'])
    return outputs


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('savedvariables', type=Path, help='Path to SavedVariables/ForeverUIStudio.lua')
    parser.add_argument('--out', type=Path, help='Write combined JSON array of profiles to this file')
    parser.add_argument('--split-dir', type=Path, help='Write one JSON file per profileId into this directory')
    parser.add_argument('--alpha-pairs-dir', type=Path, help='Write profiles as recorded at B/W capture time')
    parser.add_argument('--designs-dir', type=Path, help='Write Design Mode layouts (.json and .lua) into this directory')
    parser.add_argument('--pretty', action='store_true', help='Indent output JSON')
    args = parser.parse_args(argv)
    if not any((args.out, args.split_dir, args.alpha_pairs_dir, args.designs_dir)):
        parser.error('Specify --out, --split-dir, --alpha-pairs-dir or --designs-dir.')
    db = parse_savedvariables(args.savedvariables.read_text(encoding='utf-8-sig'))
    profiles = extract_profiles(db) if args.out or args.split_dir else []
    pairs = extract_profiles(db, 'alphaPairs') if args.alpha_pairs_dir else []
    designs = extract_designs(db) if args.designs_dir else []
    for path, text in plan_exports(args, profiles, pairs, designs):
        with path.open('x', encoding='utf-8') as output:
            output.write(text)
    print(f'Extracted {len(profiles)} profiles, {len(pairs)} alpha pairs and {len(designs)} designs.')
    print('Local exports include original names and measurements. Review before sharing.\n'
          'Lokale Exporte enthalten Originalnamen und Messwerte. Vor Weitergabe prüfen.', file=sys.stderr)


if __name__ == '__main__':
    try:
        main()
    except (OSError, LuaParseError, json.JSONDecodeError) as exc:
        print('ERROR:', exc, file=sys.stderr)
        sys.exit(1)
