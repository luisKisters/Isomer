#!/usr/bin/env python3
"""Collects the Corresponding Source of all bundled Homebrew packages (GPL/AGPL obligation).
Run right after build.sh, with the same Homebrew state:
  python3 source-archive.py ~/Library/Caches/Isomer.noindex/Isomer.app
Creates Isomer-Source.zip next to the app (or in the folder given as second argument): the upstream source archive of every bundled version
plus the Homebrew formula used to build it (build flags and patches). Upload it to the release."""
import os, re, shutil, subprocess, sys, urllib.request

app = os.path.abspath(sys.argv[1])
overview = os.path.join(app, "Contents/Resources/Licenses/Overview.txt")
out = os.path.join(os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else os.path.dirname(app), "Isomer-Source")
shutil.rmtree(out, ignore_errors=True); os.makedirs(out)

entries = re.findall(r"^(\S+) (\S+)\n  License: .*\n  Website: .*\n  Source: (.*)$", open(overview).read(), re.M)
missing = []
for formula, version, url in entries:
    d = os.path.join(out, f"{formula}-{version}"); os.makedirs(d)
    rb = subprocess.run(["brew", "cat", formula], capture_output=True, text=True).stdout
    open(os.path.join(d, f"{formula}.rb"), "w").write(rb)
    if not url.strip():
        missing.append(formula); continue
    name = url.rstrip("/").split("/")[-1].split("?")[0]
    print("loading", formula, name)
    with urllib.request.urlopen(url) as r, open(os.path.join(d, name), "wb") as f:
        shutil.copyfileobj(r, f)
    # patches referenced by URL in the formula
    for i, p in enumerate(re.findall(r'patch[^\n]*do\s*\n\s*url "([^"]+)"', rb)):
        with urllib.request.urlopen(p) as r, open(os.path.join(d, f"patch-{i + 1}.diff"), "wb") as f:
            shutil.copyfileobj(r, f)
if missing:
    print("No source URL for:", ", ".join(missing)); sys.exit(1)
shutil.make_archive(out, "zip", os.path.dirname(out), os.path.basename(out))
shutil.rmtree(out)
print(f"Source: {out}.zip ({len(entries)} packages)")
