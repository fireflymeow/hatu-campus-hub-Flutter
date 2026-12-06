#!/usr/bin/env python3
"""Convert reviewed 24-grid Lucide SVGs to prism_ui Glyph constants."""

from __future__ import annotations

import argparse
from decimal import Decimal, InvalidOperation
import hashlib
import json
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET


WORK = Path(__file__).resolve().parents[1]
VERSION = "0.468.0"
SVG = "{http://www.w3.org/2000/svg}"
ROLES = {"body", "detail", "line"}
TAGS = {
    "path": {"d"},
    "rect": {"x", "y", "width", "height", "rx", "ry"},
    "circle": {"cx", "cy", "r"},
    "ellipse": {"cx", "cy", "rx", "ry"},
    "line": {"x1", "y1", "x2", "y2"},
    "polyline": {"points"},
    "polygon": {"points"},
}
NUMBER = r"[-+]?(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][-+]?[0-9]+)?"


def decimal(value: str) -> Decimal:
    if not re.fullmatch(NUMBER, value):
        raise ValueError(f"Expected a unitless SVG number, got {value!r}")
    return Decimal(value)


def number(value: Decimal) -> str:
    text = format(value, "f")
    return text.rstrip("0").rstrip(".") if "." in text else text


def dart_string(value: str) -> str:
    value = value.replace("\\", "\\\\").replace("'", "\\'").replace("$", "\\$")
    return f"'{value}'"


def rounded_rect(element: ET.Element) -> str:
    left = decimal(element.get("x", "0"))
    top = decimal(element.get("y", "0"))
    width, height = (decimal(element.attrib[key]) for key in ("width", "height"))
    if width <= 0 or height <= 0:
        raise ValueError("Rectangle dimensions must be positive")
    rx_value = element.get("rx", element.get("ry", "0"))
    ry_value = element.get("ry", rx_value)
    rx = min(decimal(rx_value), width / 2)
    ry = min(decimal(ry_value), height / 2)
    if rx < 0 or ry < 0:
        raise ValueError("Rectangle radii must be non-negative")
    right = left + width
    bottom = top + height
    l, t, r, b = (number(value) for value in (left, top, right, bottom))
    if rx == 0 or ry == 0:
        return f"M{l} {t}H{r}V{b}H{l}Z"
    # SVG rounds rectangles with ellipse arcs; GlyphBox draws superellipses.
    arc = f"A{number(rx)} {number(ry)} 0 0 1"
    inner_left, inner_right, inner_top, inner_bottom = (
        number(value) for value in (left + rx, right - rx, top + ry, bottom - ry)
    )
    return (
        f"M{inner_left} {t}H{inner_right}{arc} {r} {inner_top}"
        f"V{inner_bottom}{arc} {inner_right} {b}"
        f"H{inner_left}{arc} {l} {inner_bottom}V{inner_top}{arc} {inner_left} {t}Z"
    )


def point_path(points: str, *, closed: bool) -> str:
    matches = re.findall(NUMBER, points)
    remaining = re.sub(NUMBER, "", points)
    if remaining.strip(" \t\r\n,") or len(matches) < 4 or len(matches) % 2:
        raise ValueError(f"Invalid SVG points: {points!r}")
    values = [number(decimal(value)) for value in matches]
    path = f"M{values[0]} {values[1]}L" + " ".join(values[2:])
    return path + "Z" if closed else path


def shape_arguments(element: ET.Element) -> tuple[str, list[str]]:
    tag = element.tag.removeprefix(SVG)
    if tag not in TAGS:
        raise ValueError(f"Unsupported SVG element: {element.tag}")
    unexpected = set(element.attrib) - TAGS[tag]
    if unexpected or len(element):
        raise ValueError(f"Unsupported content on {tag}: {sorted(unexpected)}")

    def coordinate(key: str) -> Decimal:
        return decimal(element.get(key, "0"))

    if tag == "circle":
        values = (coordinate("cx"), coordinate("cy"), decimal(element.attrib["r"]))
        if values[-1] <= 0:
            raise ValueError("Circle radius must be positive")
        return "GlyphCircle", [number(value) for value in values]
    if tag == "ellipse":
        cx, cy = (coordinate(key) for key in ("cx", "cy"))
        rx, ry = (decimal(element.attrib[key]) for key in ("rx", "ry"))
        if rx <= 0 or ry <= 0:
            raise ValueError("Ellipse radii must be positive")
        return "GlyphOval", [number(value) for value in (cx - rx, cy - ry, cx + rx, cy + ry)]
    if tag == "rect":
        path = rounded_rect(element)
    elif tag in {"polygon", "polyline"}:
        path = point_path(element.attrib["points"], closed=tag == "polygon")
    elif tag == "line":
        x1, y1, x2, y2 = (number(coordinate(key)) for key in ("x1", "y1", "x2", "y2"))
        path = f"M{x1} {y1}L{x2} {y2}"
    else:
        path = " ".join(element.attrib["d"].split())
        if not path.startswith(("M", "m")):
            raise ValueError("SVG path must start with moveto")
    return "GlyphPath", [dart_string(path)]


def glyph_name(slug: str) -> str:
    if not re.fullmatch(r"[a-z][a-z0-9]*(?:-[a-z0-9]+)*", slug):
        raise ValueError(f"Invalid Lucide icon name: {slug!r}")
    first, *rest = slug.split("-")
    return first + "".join(part[0].upper() + part[1:] for part in rest)


def convert_icon(
    name: str, data: bytes, roles: list[str], *, match_text_direction: bool = False
) -> list[str]:
    root = ET.fromstring(data)
    if root.tag != f"{SVG}svg" or root.get("viewBox", "").split() != ["0", "0", "24", "24"]:
        raise ValueError(f"{name}: expected a 24×24 SVG")
    if root.attrib.keys() - {
        "width", "height", "viewBox", "fill", "stroke",
        "stroke-width", "stroke-linecap", "stroke-linejoin",
    }:
        raise ValueError(f"{name}: unsupported SVG root attributes")
    if len(root) != len(roles):
        raise ValueError(f"{name}: expected {len(root)} roles in source element order")
    if set(roles) - ROLES or not set(roles).intersection({"body", "line"}):
        raise ValueError(f"{name}: invalid roles {roles}")
    lines = [f"  static const {name} = Glyph(["]
    for element, role in zip(root, roles, strict=True):
        constructor, args = shape_arguments(element)
        if role != "body":
            args.append(f"role: GlyphRole.{role}")
        line = f"    {constructor}({', '.join(args)}),"
        if len(line) <= 80:
            lines.append(line)
        else:
            lines += [f"    {constructor}(", *(f"      {arg}," for arg in args), "    ),"]
    closing = "  ], matchTextDirection: true);" if match_text_direction else "  ]);"
    return [*lines, closing, ""]


def generate(source: Path, role_file: Path) -> tuple[str, str]:
    config = json.loads(role_file.read_text(encoding="utf-8"))
    icons = config["icons"]
    lines = [
        f"// Derived from Lucide {VERSION} (ISC).",
        "// Copyright (c) Lucide Contributors 2022 and Cole Bemis 2013–2022 (Feather, MIT).",
        "// See the Lucide and Feather notices distributed with these icons.",
        "// Generated by tool/lucide_to_glyph.py from assets_source/icons/lucide.",
        "",
        "import 'package:prism_ui/icons/glyph.dart';",
        "",
        "abstract final class HatuGlyphs {",
    ]
    used_names = set()
    manifest = []
    for slug, annotation in icons.items():
        name = glyph_name(slug)
        if name in used_names:
            raise ValueError(f"Duplicate generated glyph name: {name}")
        used_names.add(name)
        file = f"{slug}.svg"
        data = (source / file).read_bytes()
        lines.extend(
            convert_icon(
                name,
                data,
                annotation["roles"],
                match_text_direction=annotation.get("matchTextDirection", False),
            )
        )
        manifest.append({
            "glyph": name,
            "file": file,
            "tag": VERSION,
            "sha256": hashlib.sha256(data).hexdigest(),
            "url": f"https://raw.githubusercontent.com/lucide-icons/lucide/{VERSION}/icons/{file}",
        })
    return "\n".join([*lines[:-1], "}", ""]), json.dumps(manifest, indent=2) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=WORK / "assets_source" / "icons" / "lucide")
    parser.add_argument("--roles", type=Path, default=WORK / "assets_source" / "icons" / "lucide" / "roles.json")
    parser.add_argument("--output", type=Path, default=WORK / "lib" / "ui" / "icons" / "hatu_glyphs.dart")
    parser.add_argument("--manifest", type=Path, default=WORK / "assets_source" / "icons" / "lucide" / "hatu-manifest.json")
    parser.add_argument("--check", action="store_true", help="compare generated outputs without writing")
    args = parser.parse_args()
    try:
        dart, manifest = generate(args.source, args.roles)
        for path, expected in ((args.output, dart), (args.manifest, manifest)):
            if args.check:
                if path.read_text(encoding="utf-8") != expected:
                    raise ValueError(f"Generated output differs from {path}")
            else:
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(expected, encoding="utf-8", newline="\n")
    except (OSError, ValueError, KeyError, InvalidOperation, ET.ParseError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
