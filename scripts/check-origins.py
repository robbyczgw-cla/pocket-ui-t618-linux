#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
# Copyright (c) 2026 Robby Czesany
"""Check the provenance of patches/series against CREDITS.md.

Every patch in patches/series exists, has exactly one "Origin:" trailer of the
kind ours, derived or ported, and derived/ported name a source as
"<owner>/<repo> @ <commit>". Its row in CREDITS.md ("| `NNNN` | ...") names the
same kind and the same "<owner>/<repo> @ <commit>", and has exactly one row.
Every patch file in patches/ is in the series; patches in initrd/ have one
Origin: trailer each. Exit 1 on any mismatch."""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
series = [l.strip() for l in open(os.path.join(ROOT, "patches", "series"))
          if l.strip() and not l.startswith("#")]
credits = open(os.path.join(ROOT, "CREDITS.md")).read()
found = re.findall(r"^\| `(\d{4})` \|.*$", credits, re.M)
rows = {m.group(1): m.group(0) for m in re.finditer(r"^\| `(\d{4})` \|.*$", credits, re.M)}
bad = ["CREDITS.md has %d rows for patch %s" % (found.count(n), n) for n in sorted(set(found)) if found.count(n) > 1]
for p in series:
    path = os.path.join(ROOT, "patches", p)
    if not os.path.isfile(path):
        bad.append("%s: listed in series, file missing" % p)
        continue
    text = open(path).read()
    origins = re.findall(r"^Origin: (ours|derived|ported)\b(.*)$", text, re.M)
    anyorigin = re.findall(r"^Origin:", text, re.M | re.I)
    if len(origins) != 1 or len(anyorigin) != 1:
        bad.append("%s: %d Origin: trailers, %d well-formed (want exactly 1)" % (p, len(anyorigin), len(origins)))
        continue
    kind, rest = origins[0]
    src = re.search(r"([\w.-]+/[\w.-]+) @ ([0-9a-f]{7,40})", rest)
    if kind != "ours" and not src:
        bad.append("%s: %s without '<owner>/<repo> @ <commit>'" % (p, kind))
        continue
    row = rows.get(p[:4])
    if row is None:
        bad.append("%s: no row in CREDITS.md" % p)
        continue
    if "**%s**" % kind not in row:
        bad.append("%s: CREDITS.md row does not say **%s**" % (p, kind))
    if src and "%s @ %s" % (src.group(1), src.group(2)) not in row:
        bad.append("%s: CREDITS.md row does not name %s @ %s" % (p, src.group(1), src.group(2)))
listed = set(series)
for f in sorted(os.listdir(os.path.join(ROOT, "patches"))):
    if f.endswith(".patch") and f not in listed:
        bad.append("%s: in patches/ but not in series" % f)
# patches outside the series (initrd/): exactly one well-formed Origin: each
idir = os.path.join(ROOT, "initrd")
for f in sorted(os.listdir(idir)) if os.path.isdir(idir) else []:
    if f.endswith(".patch"):
        t = open(os.path.join(idir, f)).read()
        if len(re.findall(r"^Origin: (ours|derived|ported)\b", t, re.M)) != 1 or len(re.findall(r"^Origin:", t, re.M | re.I)) != 1:
            bad.append("initrd/%s: want exactly one well-formed Origin: trailer" % f)
extra = set(rows) - {p[:4] for p in series}
for n in sorted(extra):
    bad.append("CREDITS.md row %s has no patch in series" % n)
for b in bad:
    print(b)
print("%d patches, %d problems" % (len(series), len(bad)))
sys.exit(1 if bad else 0)
