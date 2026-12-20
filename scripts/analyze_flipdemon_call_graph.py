#!/usr/bin/env python3
"""Build a conservative, source-derived MQL5 function call graph.

This is static name-based analysis. It resolves calls to functions defined in
the EA and its recursively included AutopsyX headers. Overloads are retained
as candidate targets; virtual dispatch, templates, macros and runtime branches
are not inferred.
"""
from __future__ import annotations

import argparse
import json
import re
from collections import defaultdict
from pathlib import Path

from generate_flipdemon_wiring_graph import build_graph


FUNCTION_RE = re.compile(
    r"^[ \t]*(?:(?:virtual|static|inline|explicit)\s+)*"
    r"[A-Za-z_]\w*(?:::\w+)?(?:\s*[*&])?\s+"
    r"(?P<name>[A-Za-z_]\w*)\s*\([^;{}]*\)\s*"
    r"(?:const\s*)?(?:override\s*)?\{",
    re.MULTILINE,
)
CALL_RE = re.compile(r"\b([A-Za-z_]\w*)\s*\(")
CONTROL_NAMES = {
    "if", "for", "while", "switch", "catch", "sizeof", "return",
    "Print", "PrintFormat", "StringFormat",
}


def mask_comments_and_strings(source: str) -> str:
    """Replace comments and literals with spaces while preserving offsets/newlines."""
    out = list(source)
    i = 0
    state = "code"
    while i < len(source):
        ch = source[i]
        nxt = source[i + 1] if i + 1 < len(source) else ""
        if state == "code":
            if ch == "/" and nxt == "/":
                out[i] = out[i + 1] = " "
                i += 2
                state = "line"
                continue
            if ch == "/" and nxt == "*":
                out[i] = out[i + 1] = " "
                i += 2
                state = "block"
                continue
            if ch == '"':
                out[i] = " "
                state = "string"
            elif ch == "'":
                out[i] = " "
                state = "char"
        elif state == "line":
            if ch == "\n":
                state = "code"
            else:
                out[i] = " "
        elif state == "block":
            if ch == "*" and nxt == "/":
                out[i] = out[i + 1] = " "
                i += 2
                state = "code"
                continue
            if ch != "\n":
                out[i] = " "
        elif state in ("string", "char"):
            if ch == "\\":
                out[i] = " "
                if i + 1 < len(source) and source[i + 1] != "\n":
                    out[i + 1] = " "
                    i += 2
                    continue
            elif (state == "string" and ch == '"') or (state == "char" and ch == "'"):
                out[i] = " "
                state = "code"
            elif ch != "\n":
                out[i] = " "
        i += 1
    return "".join(out)


def function_spans(source: str, path: str) -> list[dict]:
    masked = mask_comments_and_strings(source)
    found = []
    for match in FUNCTION_RE.finditer(masked):
        brace = match.end() - 1
        depth = 0
        end = None
        for index in range(brace, len(masked)):
            if masked[index] == "{":
                depth += 1
            elif masked[index] == "}":
                depth -= 1
                if depth == 0:
                    end = index + 1
                    break
        if end is None:
            continue
        start_line = source.count("\n", 0, match.start()) + 1
        found.append({
            "id": f"{path}::{match.group('name')}@{start_line}",
            "name": match.group("name"),
            "path": path,
            "line": start_line,
            "body": masked[brace + 1:end - 1],
        })
    return found


def build_function_call_graph(root: Path) -> dict:
    wiring = build_graph(root)
    paths = [
        wiring["source"],
        *wiring["transitive_include_graph"]["nodes"],
    ]
    functions = []
    for relative in paths:
        path = root / relative
        if path.is_file():
            functions.extend(function_spans(
                path.read_text(encoding="utf-8-sig"), relative
            ))

    by_name = defaultdict(list)
    for function in functions:
        by_name[function["name"]].append(function)

    edges = []
    for function in functions:
        called_names = set(CALL_RE.findall(function["body"])) - CONTROL_NAMES
        for name in sorted(called_names):
            targets = by_name.get(name, [])
            for target in targets:
                if target["id"] == function["id"]:
                    continue
                edges.append({
                    "source": function["id"],
                    "target": target["id"],
                    "call_name": name,
                    "candidate_target_count": len(targets),
                })

    return {
        "scope": "name-resolved function calls across the EA and recursive local AutopsyX headers",
        "definition_count": len(functions),
        "edge_count": len(edges),
        "functions": [
            {key: value for key, value in fn.items() if key != "body"}
            for fn in sorted(functions, key=lambda item: item["id"])
        ],
        "edges": sorted(edges, key=lambda item: (
            item["source"], item["call_name"], item["target"]
        )),
        "ambiguous_call_names": sorted(
            name for name, targets in by_name.items() if len(targets) > 1
        ),
        "limitations": [
            "Name-based matching can produce multiple candidate targets for overloaded or same-named methods.",
            "Class ownership and receiver types are not fully resolved.",
            "Virtual dispatch, function pointers, macros, templates and runtime branch execution are not inferred.",
            "Calls into the MetaTrader standard library are outside the local source graph.",
            "Static call edges do not prove runtime execution or broker behavior.",
        ],
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    payload = json.dumps(build_function_call_graph(args.root), indent=2, sort_keys=True) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(payload, encoding="utf-8")
    else:
        print(payload, end="")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
