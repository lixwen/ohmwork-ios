#!/usr/bin/env python3
"""
Exports all Ohmwork web repository content (curriculum, glossary, tools,
54 MDX lessons parsed into structured blocks, 54 lesson films + audio,
widget inventory, and AppIcon) into OhmworkiOS/Resources/.
"""

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

BASE = Path(__file__).resolve().parent.parent
SRC = BASE.parent / "ohmwork"
OUT = BASE / "Resources"

LUCIDE_TO_SF = {
    "Zap": "bolt.fill",
    "Shapes": "square.on.circle",
    "AudioWaveform": "waveform.path.ecg",
    "Triangle": "triangle.fill",
    "Activity": "waveform",
    "BatteryCharging": "battery.100percent.bolt",
    "Binary": "number.square",
    "Cpu": "cpu",
    "Thermometer": "thermometer.medium",
    "RadioTower": "antenna.radiowaves.left.and.right",
    "ScanSearch": "doc.text.magnifyingglass",
    "CircuitBoard": "rectangle.connected.to.line.below",
    # Tools icons
    "Palette": "paintpalette.fill",
    "Lightbulb": "lightbulb.fill",
    "Combine": "square.stack.3d.up",
    "Omega": "omega",
    "Divide": "divide.circle",
    "BatteryMedium": "battery.75percent",
    "Hourglass": "hourglass",
    "Waves": "water.waves",
    "Volume2": "speaker.wave.2.fill",
    "Timer": "timer",
}


def run_node_eval(js_code: str):
    proc = subprocess.run(
        ["node", "--input-type=module", "-e", js_code],
        capture_output=True,
        text=True,
        check=True,
    )
    return json.loads(proc.stdout)


def export_curriculum():
    ts_path = SRC / "src" / "curriculum" / "curriculum.ts"
    text = ts_path.read_text(encoding="utf-8")
    # Extract STAGES array literal
    m = re.search(r"export const STAGES:\s*Stage\[\]\s*=\s*(\[.*\])\n\nexport interface LessonRef", text, re.S)
    if not m:
        raise RuntimeError("Could not locate STAGES in curriculum.ts")
    arr_src = m.group(1)
    # Replace icon: Identifier with icon: "Identifier"
    arr_src = re.sub(r"\bicon:\s*([A-Za-z0-9_]+)", r'icon: "\1"', arr_src)
    # Strip any TS type assertions if present
    js = f"const STAGES = {arr_src};\nconsole.log(JSON.stringify(STAGES));"
    stages = run_node_eval(js)
    for stage in stages:
        for ch in stage["chapters"]:
            icon_name = ch.pop("icon")
            ch["sfSymbol"] = LUCIDE_TO_SF.get(icon_name, "bolt.fill")
            ch["lucideIcon"] = icon_name
    out_file = OUT / "Data" / "curriculum.json"
    out_file.parent.mkdir(parents=True, exist_ok=True)
    out_file.write_text(json.dumps({"stages": stages}, ensure_ascii=False, indent=2), encoding="utf-8")
    lesson_count = sum(len(ch["lessons"]) for s in stages for ch in s["chapters"])
    print(f"Exported curriculum.json: {len(stages)} stages, {sum(len(s['chapters']) for s in stages)} chapters, {lesson_count} lessons")
    return stages


def export_glossary():
    ts_path = SRC / "src" / "site" / "glossary-data.ts"
    text = ts_path.read_text(encoding="utf-8")
    m = re.search(r"export const GLOSSARY:\s*GlossaryEntry\[\]\s*=\s*(\[.*\])\s*$", text, re.S)
    if not m:
        raise RuntimeError("Could not locate GLOSSARY in glossary-data.ts")
    arr_src = m.group(1)
    js = f"const GLOSSARY = {arr_src};\nconsole.log(JSON.stringify(GLOSSARY));"
    glossary = run_node_eval(js)
    out_file = OUT / "Data" / "glossary.json"
    out_file.write_text(json.dumps({"entries": glossary}, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Exported glossary.json: {len(glossary)} entries")
    return glossary


def export_tools():
    ts_path = SRC / "src" / "site" / "tools.ts"
    text = ts_path.read_text(encoding="utf-8")
    m = re.search(r"export const TOOL_GROUPS:\s*\{[^\}]+\}\[\]\s*=\s*(\[.*?\])\n\n/\*\*", text, re.S)
    if not m:
        raise RuntimeError("Could not locate TOOL_GROUPS in tools.ts")
    arr_src = m.group(1)
    arr_src = re.sub(r"\bicon:\s*([A-Za-z0-9_]+)", r'icon: "\1"', arr_src)
    js = f"const TOOL_GROUPS = {arr_src};\nconsole.log(JSON.stringify(TOOL_GROUPS));"
    groups = run_node_eval(js)
    for g in groups:
        for t in g["tools"]:
            icon_name = t.pop("icon")
            t["sfSymbol"] = LUCIDE_TO_SF.get(icon_name, "wrench.and.screwdriver")
            t["lucideIcon"] = icon_name
    out_file = OUT / "Data" / "tools.json"
    out_file.write_text(json.dumps({"groups": groups}, ensure_ascii=False, indent=2), encoding="utf-8")
    tool_count = sum(len(g["tools"]) for g in groups)
    print(f"Exported tools.json: {len(groups)} groups, {tool_count} tools")
    return groups


def parse_jsx_props(props_str: str) -> dict:
    """Parse JSX props like title="..." options={[...]} answer={1} using Node."""
    if not props_str.strip():
        return {}
    # Tokenize key=value pairs in JSX attributes
    props = {}
    i = 0
    n = len(props_str)
    while i < n:
        while i < n and props_str[i].isspace():
            i += 1
        if i >= n:
            break
        # Read key
        k_start = i
        while i < n and (props_str[i].isalnum() or props_str[i] in "_-"):
            i += 1
        key = props_str[k_start:i]
        if not key:
            i += 1
            continue
        while i < n and props_str[i].isspace():
            i += 1
        if i < n and props_str[i] == "=":
            i += 1
            while i < n and props_str[i].isspace():
                i += 1
            if i < n and props_str[i] in ('"', "'"):
                q = props_str[i]
                i += 1
                v_start = i
                while i < n:
                    if props_str[i] == "\\" and i + 1 < n:
                        i += 2
                    elif props_str[i] == q:
                        break
                    else:
                        i += 1
                val = props_str[v_start:i]
                i += 1
                props[key] = val
            elif i < n and props_str[i] == "{":
                depth = 1
                i += 1
                v_start = i
                in_str = None
                while i < n and depth > 0:
                    ch = props_str[i]
                    if in_str:
                        if ch == "\\" and i + 1 < n:
                            i += 2
                            continue
                        if ch == in_str:
                            in_str = None
                    else:
                        if ch in ('"', "'", "`"):
                            in_str = ch
                        elif ch == "{":
                            depth += 1
                        elif ch == "}":
                            depth -= 1
                            if depth == 0:
                                break
                    i += 1
                expr = props_str[v_start:i]
                i += 1
                val = run_node_eval(f"console.log(JSON.stringify(({expr})))")
                props[key] = val
        else:
            props[key] = True
    return props


def parse_markdown_prose_blocks(text: str) -> list:
    """Parse pure markdown (headings, $$ math, tables, lists, blockquotes, paragraphs) into AST blocks."""
    lines = text.splitlines()
    blocks = []
    i = 0
    n = len(lines)

    def flush_para(buf):
        s = "\n".join(buf).strip()
        if s:
            # Join soft-wrapped single newlines into spaces or keep as single line
            joined = " ".join(line.strip() for line in buf if line.strip())
            if joined:
                blocks.append({"type": "paragraph", "text": joined})

    para_buf = []

    while i < n:
        line = lines[i]
        stripped = line.strip()

        # Blank line
        if not stripped:
            flush_para(para_buf)
            para_buf = []
            i += 1
            continue

        # Display math $$ ... $$
        if stripped.startswith("$$"):
            flush_para(para_buf)
            para_buf = []
            if stripped != "$$" and stripped.endswith("$$") and len(stripped) > 4:
                blocks.append({"type": "mathBlock", "latex": stripped[2:-2].strip()})
                i += 1
                continue
            math_lines = []
            rest = stripped[2:].strip()
            if rest:
                math_lines.append(rest)
            i += 1
            while i < n:
                cur = lines[i].strip()
                if cur.endswith("$$"):
                    before = cur[:-2].strip()
                    if before:
                        math_lines.append(before)
                    i += 1
                    break
                math_lines.append(lines[i].rstrip())
                i += 1
            blocks.append({"type": "mathBlock", "latex": "\n".join(math_lines).strip()})
            continue

        # Heading ## or ###
        hm = re.match(r"^(#{2,4})\s+(.*)$", stripped)
        if hm:
            flush_para(para_buf)
            para_buf = []
            level = len(hm.group(1))
            title = hm.group(2).strip()
            hid = re.sub(r"\s+", "-", title)
            blocks.append({"type": "heading", "level": level, "text": title, "id": hid})
            i += 1
            continue

        # Horizontal rule
        if stripped in ("---", "***", "___"):
            flush_para(para_buf)
            para_buf = []
            blocks.append({"type": "divider"})
            i += 1
            continue

        # Table
        if stripped.startswith("|") and i + 1 < n and re.match(r"^\|[\s:\-\|]+\|$", lines[i + 1].strip()):
            flush_para(para_buf)
            para_buf = []
            def split_row(row_str):
                inner = row_str.strip()
                if inner.startswith("|"):
                    inner = inner[1:]
                if inner.endswith("|"):
                    inner = inner[:-1]
                return [c.strip() for c in inner.split("|")]
            headers = split_row(stripped)
            i += 2  # skip header and separator
            rows = []
            while i < n and lines[i].strip().startswith("|"):
                rows.append(split_row(lines[i]))
                i += 1
            blocks.append({"type": "table", "headers": headers, "rows": rows})
            continue

        # Bullet list
        if re.match(r"^[-*]\s+", stripped):
            flush_para(para_buf)
            para_buf = []
            items = []
            while i < n:
                cur = lines[i].strip()
                bm = re.match(r"^[-*]\s+(.*)$", cur)
                if bm:
                    items.append(bm.group(1).strip())
                    i += 1
                elif cur and not re.match(r"^(\d+\.|#{1,4}\s|\||$$|>)", cur) and not cur.startswith("<"):
                    # continuation line
                    items[-1] += " " + cur
                    i += 1
                else:
                    break
            blocks.append({"type": "bulletList", "items": items})
            continue

        # Ordered list
        if re.match(r"^\d+\.\s+", stripped):
            flush_para(para_buf)
            para_buf = []
            items = []
            while i < n:
                cur = lines[i].strip()
                om = re.match(r"^\d+\.\s+(.*)$", cur)
                if om:
                    items.append(om.group(1).strip())
                    i += 1
                elif cur and not re.match(r"^([-*]|\d+\.|#{1,4}\s|\||$$|>)", cur) and not cur.startswith("<"):
                    items[-1] += " " + cur
                    i += 1
                else:
                    break
            blocks.append({"type": "orderedList", "items": items})
            continue

        # Blockquote
        if stripped.startswith(">"):
            flush_para(para_buf)
            para_buf = []
            qlines = []
            while i < n and lines[i].strip().startswith(">"):
                qlines.append(re.sub(r"^>\s?", "", lines[i].strip()))
                i += 1
            blocks.append({"type": "blockquote", "text": " ".join(qlines)})
            continue

        para_buf.append(line)
        i += 1

    flush_para(para_buf)
    return blocks


def parse_mdx(mdx_text: str, widget_inventory: dict, lesson_key: str) -> list:
    # Remove import statements at top
    body = re.sub(r"^import\s+.*$", "", mdx_text, flags=re.M).strip()

    # Tokenize top-level JSX blocks (<Note>...</Note>, <Tip>...</Tip>, <Warn>...</Warn>,
    # <Figure ...>...</Figure>, <Quiz ... />, and <WidgetName ... />)
    pattern = re.compile(
        r"<(?P<tag>Note|Tip|Warn|Figure)\b(?P<attrs>[^>]*)>(?P<inner>.*?)</(?P=tag)>"
        r"|<(?P<stag>[A-Z][A-Za-z0-9_]*)\b(?P<sattrs>(?:[^/>]|/(?!>)|\{[^}]*\})*?)/>",
        re.S,
    )

    blocks = []
    pos = 0
    for m in pattern.finditer(body):
        before = body[pos:m.start()]
        if before.strip():
            blocks.extend(parse_markdown_prose_blocks(before))

        if m.group("tag"):
            tag = m.group("tag")
            attrs = parse_jsx_props(m.group("attrs"))
            inner = m.group("inner").strip()
            if tag in ("Note", "Tip", "Warn"):
                inner_blocks = parse_markdown_prose_blocks(inner)
                blocks.append({
                    "type": "callout",
                    "kind": tag.lower(),
                    "title": attrs.get("title"),
                    "blocks": inner_blocks,
                })
            elif tag == "Figure":
                wm = re.search(r"<([A-Z][A-Za-z0-9_]*)\b([^>]*)/>", inner, re.S)
                if not wm:
                    raise RuntimeError(f"Figure without inner widget in {lesson_key}: {inner}")
                wname = wm.group(1)
                wprops = parse_jsx_props(wm.group(2))
                widget_inventory.setdefault(wname, []).append({"lesson": lesson_key, "props": wprops, "inFigure": True})
                blocks.append({
                    "type": "figure",
                    "caption": attrs.get("caption"),
                    "widgetName": wname,
                    "props": wprops,
                })
        else:
            stag = m.group("stag")
            sattrs = parse_jsx_props(m.group("sattrs"))
            if stag == "Quiz":
                blocks.append({
                    "type": "quiz",
                    "question": sattrs.get("question", ""),
                    "options": sattrs.get("options", []),
                    "answer": int(sattrs.get("answer", 0)),
                    "explain": sattrs.get("explain"),
                })
            else:
                widget_inventory.setdefault(stag, []).append({"lesson": lesson_key, "props": sattrs, "inFigure": False})
                blocks.append({
                    "type": "widget",
                    "widgetName": stag,
                    "props": sattrs,
                })
        pos = m.end()

    tail = body[pos:]
    if tail.strip():
        blocks.extend(parse_markdown_prose_blocks(tail))

    # Sanity check: ensure no stray JSX tags left in text blocks
    for b in blocks:
        texts = []
        if "text" in b:
            texts.append(b["text"])
        if "items" in b:
            texts.extend(b["items"])
        for t in texts:
            if re.search(r"<[A-Z][A-Za-z0-9_]*", t):
                raise RuntimeError(f"Unparsed JSX tag in {lesson_key}: {t[:120]}")

    return blocks


def export_lessons_and_films(stages):
    widget_inventory = {}
    lessons_dir = OUT / "Data" / "lessons"
    films_dir = OUT / "Films"

    lesson_count = 0
    film_count = 0
    total_audio_bytes = 0

    for stage in stages:
        for ch in stage["chapters"]:
            cid = ch["id"]
            for lesson in ch["lessons"]:
                slug = lesson["slug"]
                key = f"{cid}/{slug}"
                mdx_path = SRC / "src" / "content" / cid / f"{slug}.mdx"
                if not mdx_path.exists():
                    raise RuntimeError(f"Missing MDX: {mdx_path}")
                mdx_text = mdx_path.read_text(encoding="utf-8")
                blocks = parse_mdx(mdx_text, widget_inventory, key)

                out_lesson = lessons_dir / cid / f"{slug}.json"
                out_lesson.parent.mkdir(parents=True, exist_ok=True)
                out_lesson.write_text(
                    json.dumps({"key": key, "blocks": blocks}, ensure_ascii=False, indent=2),
                    encoding="utf-8",
                )
                lesson_count += 1

                # Film export
                src_film = SRC / "src" / "films" / cid / slug
                timing_src = src_film / "timing.json"
                audio_src = src_film / "audio.mp3"
                film_json_src = src_film / "film.json"
                if timing_src.exists() and audio_src.exists():
                    dst_film = films_dir / cid / slug
                    dst_film.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(timing_src, dst_film / "timing.json")
                    shutil.copy2(audio_src, dst_film / "audio.mp3")
                    if film_json_src.exists():
                        shutil.copy2(film_json_src, dst_film / "film.json")
                    total_audio_bytes += audio_src.stat().st_size
                    film_count += 1

    # Also record homepage & toolbox widgets
    widget_inventory.setdefault("OhmsLawLab", []).append({"lesson": "_home", "props": {"compact": True}, "inFigure": False})
    widget_inventory.setdefault("ColorCodeLab", []).append({"lesson": "_tools", "props": {}, "inFigure": False})

    inv_out = OUT / "Data" / "widget_inventory.json"
    inv_sorted = {k: widget_inventory[k] for k in sorted(widget_inventory)}
    inv_out.write_text(json.dumps({"widgets": inv_sorted, "count": len(inv_sorted)}, ensure_ascii=False, indent=2), encoding="utf-8")

    print(f"Exported {lesson_count} lesson JSONs, {len(inv_sorted)} unique widgets, {film_count} films (audio: {total_audio_bytes / (1024*1024):.2f} MB)")


def export_app_icon():
    src_icon = SRC / "public" / "apple-touch-icon.png"
    iconset = OUT / "Assets.xcassets" / "AppIcon.appiconset"
    iconset.mkdir(parents=True, exist_ok=True)
    # Resize to 1024x1024 using sips
    dst_icon = iconset / "AppIcon-1024.png"
    subprocess.run(["sips", "-z", "1024", "1024", str(src_icon), "--out", str(dst_icon)], check=True, capture_output=True)
    contents_json = {
        "images": [
            {
                "filename": "AppIcon-1024.png",
                "idiom": "universal",
                "platform": "ios",
                "size": "1024x1024",
            }
        ],
        "info": {"author": "xcode", "version": 1},
    }
    (iconset / "Contents.json").write_text(json.dumps(contents_json, indent=2), encoding="utf-8")

    assets_contents = {"info": {"author": "xcode", "version": 1}}
    (OUT / "Assets.xcassets" / "Contents.json").write_text(json.dumps(assets_contents, indent=2), encoding="utf-8")
    print("Exported AppIcon 1024x1024 into Assets.xcassets")


def main():
    if OUT.exists():
        # Clean generated Data and Films directories
        for sub in ("Data", "Films", "Assets.xcassets"):
            p = OUT / sub
            if p.exists():
                shutil.rmtree(p)
    stages = export_curriculum()
    export_glossary()
    export_tools()
    export_lessons_and_films(stages)
    export_app_icon()
    print("Data export complete!")


if __name__ == "__main__":
    main()
