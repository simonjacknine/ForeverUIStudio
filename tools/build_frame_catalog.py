"""Build the in-game frame index from a checkout of the Forever FrameXML repository."""
import argparse
import json
import os
from pathlib import Path
import re
import xml.etree.ElementTree as ET


def eligible(line):
    for rule, values in re.findall(r"\[(AllowLoadGameType|ExcludeLoadGameType|AllowLoad)\s+([^\]]+)\]", line, re.I):
        words = set(re.findall(r"\w+", values.lower()))
        applies = bool(words & {"game", "both"}) if rule.lower() == "allowload" else bool(words & {"mainline", "camelot"})
        if applies == (rule.lower() == "excludeloadgametype"):
            return False
    return True


def resolve(base, value):
    path = value.replace("\\", "/").replace("[Family]", "Mainline").replace("[Game]", "Camelot")
    return Path(os.path.abspath(base / path))


FRAME_TYPES = set("Frame Button CheckButton ItemButton EditBox ScrollFrame StatusBar Slider GameTooltip ColorSelect "
                  "MessageFrame ScrollingMessageFrame SimpleHTML Cooldown Model PlayerModel DressUpModel TabardModel "
                  "ModelScene CinematicModel MovieFrame Minimap ModelFFX Browser QuestPOIFrame ArchaeologyDigSiteFrame".split())
GLOBAL = re.compile(r"[A-Za-z_]\w*")
CREATE = re.compile(r"""\bCreateFrame\s*\(\s*["'](\w+)["']\s*,\s*["'](\w+)["']\s*[,)]""")
# These dispatch events or implement internal UI/debug tooling. They have no
# standalone user-facing content to inspect as an additional studio window.
INTERNAL = set("CombatLogDriverFrame DispatcherDebugFrame DispatcherFrame FrameStackAnchorHighlightTemplate1 "
               "GamepadGroupTargetingFrame SmartNavigationDebug SmartNavigationSecureHelper TexelSnappingVisualizer "
               "UIPanelLayoutFrame inputBindingAxisListener".split())


def collect(root):
    records = {}
    seen = set()
    files = []
    frame_types = {name.lower() for name in FRAME_TYPES}
    templates = {}

    def visit(path, addon):
        if (path, addon) in seen or not path.is_file() or not path.is_relative_to(root):
            return
        seen.add((path, addon))
        source = path.relative_to(root).as_posix()
        data = path.read_text(encoding="utf-8-sig", errors="replace")
        if path.suffix.lower() == ".lua":
            files.append((addon, source, data))
            return
        if path.suffix.lower() != ".xml":
            return
        doc = ET.fromstring(data)
        files.append((addon, source, doc))
        for node in doc.iter():
            tag = node.tag.rsplit("}", 1)[-1]
            attrs = node.attrib
            if attrs.get("name") and (attrs.get("intrinsic") == "true" or attrs.get("virtual") == "true"):
                templates[attrs["name"]] = (node, source)
            if attrs.get("intrinsic") == "true" and tag.lower() in frame_types:
                frame_types.add(attrs["name"].lower())
            if tag in {"Include", "Script"} and attrs.get("file"):
                visit(resolve(path.parent, attrs["file"]), addon)

    def index_file(addon, source, doc):
        def add(name, origin=source):
            if name not in INTERNAL:
                records.setdefault(name, (addon, origin))

        if isinstance(doc, str):
            for line in doc.splitlines():
                for kind, name in CREATE.findall(line.partition("--")[0]):
                    if kind.lower() in frame_types and GLOBAL.fullmatch(name):
                        add(name)
            return

        def inherited(node, parent_name, active):
            # Only materialize resolvable children of a concrete instance. The
            # instance owns the load-on-demand addon, the template the source.
            names = node.get("inherits", "").split(",")
            tag = node.tag.rsplit("}", 1)[-1]
            if tag in templates and templates[tag][0].get("intrinsic") == "true":
                names.insert(0, tag)
            for key in map(str.strip, names):
                if key in active or key not in templates:
                    continue
                template, origin = templates[key]
                chain = active | {key}
                inherited(template, parent_name, chain)
                for child in template:
                    walk(child, parent_name, chain, origin)

        def walk(node, parent_name=None, active=frozenset(), origin=source):
            tag = node.tag.rsplit("}", 1)[-1]
            attrs = node.attrib
            if attrs.get("virtual") == "true" or attrs.get("intrinsic") == "true":
                return
            if tag.lower() in frame_types:
                name = attrs.get("name", "")
                if name.startswith("$parent") and parent_name and GLOBAL.fullmatch(parent_name):
                    name = name.replace("$parent", parent_name, 1)
                elif active:
                    name = ""  # A literal template name does not identify a unique instance.
                if GLOBAL.fullmatch(name):
                    add(name, origin)
                    parent_name = name
                elif parent_name and GLOBAL.fullmatch(attrs.get("parentKey", "")):
                    parent_name += "." + attrs["parentKey"]
                    add(parent_name, origin)
                else:
                    parent_name = None
                if parent_name:
                    inherited(node, parent_name, active)
            for child in node:
                walk(child, parent_name, active, origin)
        walk(doc)

    for toc in sorted(root.glob("Blizzard_*/*.toc")):
        addon = toc.parent.name
        if toc.stem.lower() not in {addon.lower(), addon.lower() + "_mainline"}:
            continue
        lines = [line.strip() for line in toc.read_text(encoding="utf-8-sig", errors="replace").splitlines() if eligible(line)]
        meta = {}
        for line in lines:
            if line.startswith("##") and ":" in line:
                key, value = line[2:].split(":", 1)
                meta[key.strip().lower()] = value.split("[")[0].strip().lower()
        if meta.get("allowload")=="glue":
            continue
        if "allowloadgametype" in meta and not set(re.findall(r"\w+",meta["allowloadgametype"])) & {"mainline","camelot"}:
            continue
        if set(re.findall(r"\w+", meta.get("excludeloadgametype", ""))) & {"mainline", "camelot"}:
            continue
        for line in lines:
            if not line or line.startswith("#"):
                continue
            entry = re.split(r"\s+\[",line)[0].strip()
            visit(resolve(toc.parent,entry),addon)
    for addon, source, doc in files:
        index_file(addon, source, doc)
    return records


def write(root, output):
    records = collect(root)
    groups = {}
    for name, origin in records.items():
        groups.setdefault(origin, []).append(name)
    lines = ["-- Generated by tools/build_frame_catalog.py from Forever FrameXML.", "local _,S=...", "S.frameSources={"]
    for (addon,source), names in sorted(groups.items()):
        lines.append("    {" + ",".join(map(json.dumps,(addon,source," ".join(sorted(names))))) + "},")
    output.write_text("\n".join(lines + ["}", ""]),encoding="utf-8")
    sources = {source for addon, source in groups}
    print(f"{len(records)} frame paths in {len(sources)} source files")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addons",type=Path)
    parser.add_argument("output",type=Path)
    args=parser.parse_args()
    write(args.addons.resolve(),args.output)
