import os
#!/usr/bin/env python3
import hashlib, os, subprocess, sys

PROJ = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "kernels")
FILES = ["varsort5_52.s", "sort6_56.s", "sort7_73.s", "sort7_74.s", "sort8_90.s"]

print("=== Source .s SHA-256 hashes ===")
for f in FILES:
    p = os.path.join(REPO, f)
    data = open(p, "rb").read()
    print(f"  {f}: {hashlib.sha256(data).hexdigest()} ({len(data)} bytes, {len(data.splitlines())} lines)")

before = open(os.path.join(PROJ, "SortLean/Kernels.lean"), "rb").read()
subprocess.run(["python3", os.path.join(PROJ, "gen_kernels.py")], check=True)
after = open(os.path.join(PROJ, "SortLean/Kernels.lean"), "rb").read()
assert before == after, "Kernels.lean out of sync with .s files!"
print("SYNC CHECK: PASS (SortLean/Kernels.lean matches .s files byte-for-byte)")

bad_tokens = ["sorry", "native_decide", "axiom "]
for fname in sorted(os.listdir(os.path.join(PROJ, "SortLean"))):
    if not fname.endswith(".lean"): continue
    txt = open(os.path.join(PROJ, "SortLean", fname)).read()
    for tok in bad_tokens:
        if tok in txt:
            print(f"FAIL: found {tok!r} in SortLean/{fname}")
            sys.exit(1)
print("AUDIT CHECK: PASS (zero sorry, zero native_decide, zero custom axioms)")
