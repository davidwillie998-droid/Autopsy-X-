#!/usr/bin/env python3
"""Emit a source-derived FlipDemon event/include wiring graph as JSON.

The graph intentionally records direct calls from named EA event functions.
It is a static inspection aid, not a complete MQL5 semantic call graph and not
proof of runtime behavior or native compilation.
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path

EVENTS = (
    "OnInit",
    "OnTick",
    "AxProcessTick",
    "OnTimer",
    "OnTradeTransaction",
    "OnDeinit",
)
INCLUDE_RE = re.compile(
    r'^\s*#include\s+[<"]AutopsyX/([^>"]+)[>"]', re.MULTILINE
)
GLOBAL_RE = re.compile(
    r'^\s*(?:C[A-Za-z_]\w*|S[A-Za-z_]\w*|ENUM_[A-Za-z_]\w*|'
    r'bool|int|double|long|ulong|string|datetime)\s+'
    r'(g_[A-Za-z_]\w*)\b', re.MULTILINE
)
METHOD_RE = re.compile(
    r'\b(g_[A-Za-z_]\w*)\s*\.\s*([A-Za-z_]\w*)\s*\('
)


def extract_function(source: str, name: str) -> str:
    """Return one function body using balanced braces, ignoring comments/strings."""
    signature = re.compile(
        r'\b(?:void|bool|int|double|string|ulong|datetime|long)\s+'
        + re.escape(name) + r'\s*\([^)]*\)\s*\{'
    )
    match = signature.search(source)
    if not match:
        return ""

    start = match.start()
    index = match.end() - 1
    depth = 0
    state = "code"
    while index < len(source):
        char = source[index]
        nxt = source[index + 1] if index + 1 < len(source) else ""

        if state == "code":
            if char == "/" and nxt == "/":
                state = "line_comment"
                index += 2
                continue
            if char == "/" and nxt == "*":
                state = "block_comment"
                index += 2
                continue
            if char == '"':
                state = "string"
            elif char == "'":
                state = "char"
            elif char == "{":
                depth += 1
            elif char == "}":
                depth -= 1
                if depth == 0:
                    return source[start:index + 1]
        elif state == "line_comment":
            if char == "\n":
                state = "code"
        elif state == "block_comment":
            if char == "*" and nxt == "/":
                state = "code"
                index += 2
                continue
        elif state in ("string", "char"):
            if char == "\\":
                index += 2
                continue
            if (state == "string" and char == '"') or (
                state == "char" and char == "'"
            ):
                state = "code"
        index += 1
    return ""


def build_graph(root: Path) -> dict:
    ea_path = root / "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5"
    source = ea_path.read_text(encoding="utf-8-sig")
    includes = list(dict.fromkeys(INCLUDE_RE.findall(source)))
    globals_found = sorted(set(GLOBAL_RE.findall(source)))

    event_graph = {}
    for event in EVENTS:
        body = extract_function(source, event)
        methods = sorted({
            f"{obj}.{method}" for obj, method in METHOD_RE.findall(body)
        })
        event_graph[event] = {
            "present": bool(body),
            "line_count": len(body.splitlines()) if body else 0,
            "direct_global_method_calls": methods,
        }

    return {
        "schema_version": 1,
        "scope": "direct EA event-function calls only",
        "source": "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5",
        "direct_autopsyx_includes": includes,
        "direct_autopsyx_include_count": len(includes),
        "global_declarations": globals_found,
        "global_declaration_count": len(globals_found),
        "events": event_graph,
        "limitations": [
            "Does not resolve transitive helper calls or virtual dispatch.",
            "Does not prove conditional branches execute at runtime.",
            "Does not prove model output changes score, permission or execution.",
            "Does not replace MetaEditor compilation or MT5 runtime tests.",
        ],
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    payload = json.dumps(build_graph(args.root), indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(payload, encoding="utf-8")
    else:
        print(payload, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
