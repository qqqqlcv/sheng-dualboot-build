#!/usr/bin/env python3
"""Make the macOS 27.3 UniXNU payload boot straight through with less console output."""
from __future__ import annotations

import ast
from pathlib import Path
import sys

board = Path(sys.argv[1]) / "board.toml"
text = board.read_text(encoding="utf-8")
marker = '["os_overrides"."macos-27.3-26C5035r"."payload"]'
start = text.find(marker)
if start < 0:
    raise SystemExit("macOS payload override section not found")
end = text.find("\n[", start + len(marker))
if end < 0:
    end = len(text)
section = text[start:end]
old = '"timeout" = 1'
if section.count(old) != 1:
    raise SystemExit("expected one macOS payload timeout = 1")
section = section.replace(old, '"timeout" = 0')
import re

match = re.search(r'"kernel_args"\s*=\s*(\[[^\n]*\])', section)
if not match:
    raise SystemExit("macOS payload kernel_args not found")
args = ast.literal_eval(match.group(1))
before = list(args)
for quiet_arg in ("-v", "serial=3", "vc-text=1", "log=1", "debug=0x14e", "exec-log=1"):
    args = [value for value in args if value != quiet_arg]
removed = [value for value in before if value not in args]
if not {"log=1", "debug=0x14e"}.issubset(set(removed)):
    raise SystemExit(f"expected debug/log switches were not present; removed={removed}")
replacement = '"kernel_args" = [' + ", ".join(repr(value) for value in args) + "]"
section = section[:match.start()] + replacement + section[match.end():]
board.write_text(text[:start] + section + text[end:], encoding="utf-8", newline="\n")
print(f"quiet boot: timeout=0, removed kernel arguments {removed}; remaining {len(args)} args")
