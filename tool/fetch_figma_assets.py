#!/usr/bin/env python3
"""Download assets referenced by a Figma MCP `get_design_context` output.

Usage: python3 tool/fetch_figma_assets.py <design_context_output.txt> <dest_dir>

Parses lines like:
  const assetPathPrefix = "https://www.figma.com/api/mcp/asset/<id>";
  const imgFoo = `${assetPathPrefix}/abc123.svg`;
and saves each asset as <dest_dir>/<snake_case_var_name>.<ext>.
Identical asset hashes are only downloaded once (later vars are reported as aliases).
Prints a `var -> path` mapping when done.
"""
import os
import re
import subprocess
import sys


def snake(name: str) -> str:
    name = re.sub(r"^img", "", name)
    name = re.sub(r"(?<!^)(?=[A-Z])", "_", name).lower()
    name = re.sub(r"[^a-z0-9_]+", "_", name).strip("_")
    return name[:60] or "asset"


def main() -> None:
    src, dest = sys.argv[1], sys.argv[2]
    text = open(src, encoding="utf-8").read()
    prefix_m = re.search(r'const assetPathPrefix = "([^"]+)"', text)
    prefix = prefix_m.group(1) if prefix_m else ""
    os.makedirs(dest, exist_ok=True)
    seen: dict[str, str] = {}
    pattern = re.compile(r'const (img\w+) = [`"](?:\$\{assetPathPrefix\})?([^`"]+)[`"]')
    for var, path in pattern.findall(text):
        url = prefix + path if path.startswith("/") else path
        ext = os.path.splitext(path)[1] or ".png"
        if url in seen:
            print(f"{var} -> {seen[url]} (alias)")
            continue
        out = os.path.join(dest, snake(var) + ext)
        if not os.path.exists(out) or os.path.getsize(out) == 0:
            subprocess.run(["curl", "-sSL", "-o", out, url], check=False)
        seen[url] = out
        size = os.path.getsize(out) if os.path.exists(out) else 0
        print(f"{var} -> {out} ({size} bytes)")


if __name__ == "__main__":
    main()
