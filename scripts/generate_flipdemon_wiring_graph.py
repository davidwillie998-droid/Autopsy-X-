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
ALL_INCLUDE_RE = re.compile(r'^\s*#include\s+[<"]([^>"]+)[>"]', re.MULTILINE)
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


def resolve_include(root: Path, including_file: Path, include_name: str):
    """Resolve repository-local MQL5 includes; classify terminal library includes."""
    if include_name.startswith("AutopsyX/"):
        candidates = [root / "MQL5/Include" / include_name]
    else:
        candidates = [
            including_file.parent / include_name,
            root / "MQL5/Include" / include_name,
        ]
    for candidate in candidates:
        if candidate.is_file():
            return candidate.resolve(), "local"
    if include_name.startswith(("Trade/", "Indicators/", "Arrays/", "Math/", "Files/")):
        return None, "platform"
    return None, "unresolved"


def build_transitive_include_graph(root: Path, direct_includes: list[str]) -> dict:
    """Walk every local header reachable from the EA's direct AutopsyX includes."""
    include_root = root / "MQL5/Include/AutopsyX"
    pending = [(include_root / name, f"AutopsyX/{name}") for name in direct_includes]
    visited: set[Path] = set()
    edges: set[tuple[str, str, str]] = set()
    platform_dependencies: set[str] = set()
    unresolved: set[tuple[str, str]] = set()
    while pending:
        file_path, include_label = pending.pop()
        if not file_path.is_file():
            unresolved.add(("EA", include_label))
            continue
        resolved_path = file_path.resolve()
        if resolved_path in visited:
            continue
        visited.add(resolved_path)
        source_label = resolved_path.relative_to(root.resolve()).as_posix()
        source = file_path.read_text(encoding="utf-8-sig")
        for dependency in ALL_INCLUDE_RE.findall(source):
            target_path, kind = resolve_include(root, file_path, dependency)
            if kind == "local" and target_path is not None:
                target_label = target_path.relative_to(root.resolve()).as_posix()
                edges.add((source_label, dependency, target_label))
                if target_path not in visited:
                    pending.append((target_path, dependency))
            elif kind == "platform":
                platform_dependencies.add(dependency)
            else:
                unresolved.add((source_label, dependency))
    fan_in: dict[str, int] = {}
    for _, _, target in edges:
        fan_in[target] = fan_in.get(target, 0) + 1
    return {
        "node_count": len(visited),
        "nodes": sorted(path.relative_to(root.resolve()).as_posix() for path in visited),
        "edge_count": len(edges),
        "edges": [
            {"source": source, "include": include_name, "target": target}
            for source, include_name, target in sorted(edges)
        ],
        "fan_in": dict(sorted(fan_in.items(), key=lambda item: (-item[1], item[0]))),
        "platform_dependencies": sorted(platform_dependencies),
        "unresolved_dependencies": [
            {"source": source, "include": include_name}
            for source, include_name in sorted(unresolved)
        ],
    }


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

    dependency_graph = build_transitive_include_graph(root, includes)

    return {
        "schema_version": 2,
        "scope": "direct EA event-function calls plus recursive local include dependency closure",
        "source": "MQL5/Experts/AutopsyX/AutopsyX_FlipDemon_Extreme.mq5",
        "direct_autopsyx_includes": includes,
        "direct_autopsyx_include_count": len(includes),
        "transitive_include_graph": dependency_graph,
        "global_declarations": globals_found,
        "global_declaration_count": len(globals_found),
        "events": event_graph,
        "limitations": [
            "The include graph resolves recursive local header dependencies, not transitive function calls.",
            "Does not resolve virtual dispatch or prove conditional branches execute at runtime.",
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
