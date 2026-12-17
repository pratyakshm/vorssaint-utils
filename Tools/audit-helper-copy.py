#!/usr/bin/env python3
"""Audit remaining secondary caption/hint/description Text blocks in SwiftUI views.

Run after an upstream merge to spot newly introduced helper copy:
    python3 Tools/audit-helper-copy.py
"""

import glob
import re
import sys

FONT_MARKERS = (
    ".font(DS.Font.caption)",
    ".font(.caption)",
    ".font(DS.Font.footnote)",
    ".font(.footnote)",
    ".font(.caption2)",
    ".font(DS.Font.panelFloor)",
)
WARNING_MARKERS = (
    ".red",
    ".orange",
    ".yellow",
    "error",
    "warning",
    "failed",
    "unavailable",
    "denied",
    "missing",
    "permission",
    "conflict",
)
HELPER_KEYWORDS = (
    "caption",
    "hint",
    "description",
    "subtitle",
    "note",
    "footer",
    "explanation",
    "intro",
    "summary",
    "empty",
    "help",
)


def main() -> int:
    paths = sorted(glob.glob("Sources/Vorssaint/UI/**/*.swift", recursive=True))
    total = 0
    for path in paths:
        if path.endswith("SettingsCard.swift"):
            continue
        with open(path, encoding="utf-8") as fh:
            text = fh.read()
        for match in re.finditer(r"Text\(", text):
            chunk = text[match.start() : match.start() + 300]
            first_line = chunk.splitlines()[0].strip()
            if not any(f in chunk for f in FONT_MARKERS):
                continue
            if ".foregroundStyle(.secondary)" not in chunk and ".foregroundStyle(.white.opacity(" not in chunk:
                continue
            lower = chunk.lower()
            if any(w in lower for w in WARNING_MARKERS):
                continue
            if not any(k in first_line.lower() for k in HELPER_KEYWORDS):
                continue
            line_no = text.count("\n", 0, match.start()) + 1
            print(f"{path}:{line_no}: {first_line[:110]}")
            total += 1
    print(f"\nTotal helper-copy candidates: {total}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
