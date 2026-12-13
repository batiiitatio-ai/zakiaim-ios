#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
find_classes.py — بيقرأ dump.cs (اللي بيطلع من Il2CppDumper) وبيطلعلك
أسماء الكلاسات والحقول اللي محتاجها في gamenames.h

الاستخدام:
    python3 tools/find_classes.py dump.cs

أو من غير dump.cs (بحث بالكلمات):
    python3 tools/find_classes.py dump.cs --player Player
"""

import re
import sys

WANT_FIELDS = [
    "LocalPlayer", "localPlayer", "LocalPlayerController", "m_LocalPlayer",
    "AllPlayers", "allPlayers", "Players", "m_Players", "playerList",
    "team", "Team", "teamID", "teamId",
    "animator", "Animator",
]

CLASS_RE = re.compile(r'^\s*(?:public|internal|private|protected)?\s*(?:sealed\s+|abstract\s+|partial\s+)*class\s+([A-Za-z_][A-Za-z0-9_`<>]*)', re.M)
FIELD_RE = re.compile(r'^\s*(?:public|internal|private|protected)\s+(?:static\s+|readonly\s+|const\s+)*([A-Za-z_][A-Za-z0-9_.`<>\[\]]*)\s+([A-Za-z_][A-Za-z0-9_]*)\s*;', re.M)


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 1

    path = sys.argv[1]
    with open(path, "r", encoding="utf-8", errors="ignore") as fh:
        text = fh.read()

    # قسّم الملف لكلاسات
    blocks = []
    last_end = None
    for m in CLASS_RE.finditer(text):
        if last_end is not None:
            blocks.append((prev_name, text[last_end:m.start()]))
        prev_name = m.group(1)
        last_end = m.start()
    if last_end is not None:
        blocks.append((prev_name, text[last_end:]))

    print(f"[+] عدد الكلاسات: {len(blocks)}\n")

    hits = []
    for name, body in blocks:
        fields = FIELD_RE.findall(body)
        names = {f[1] for f in fields}
        matched = names.intersection(WANT_FIELDS)
        if len(matched) >= 2:
            hits.append((name, sorted(matched), fields))

    if not hits:
        print("[-] مفيش كلاس فيه الحقول المطلوبة. جرّب تفتح dump.cs وتدوّر يدوي على LocalPlayer.")
        return 0

    for name, matched, fields in hits:
        print(f"=== {name} ===")
        print(f"    حقول مهمة: {', '.join(matched)}")
        statics = [f for f in fields if f[1] in WANT_FIELDS]
        for t, n in statics[:12]:
            print(f"    - {t} {n}")
        print()

    print("انسخ الأسماء دي في gamenames.h:")
    for name, matched, _ in hits[:6]:
        print(f"  - {name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
