#!/usr/bin/env python3
"""depth.py - critical-path depth of an AlphaDev-model kernel.

usage: depth.py kernel.s [kernel.s ...]

Model: load = 4 cycles, register mov = 0 cycles (move elimination), cmp = 1,
cmov = 1, store = 1. Also prints the depth with register mov = 1.
A store forwards to a later load of the same cell (store-to-load forwarding, 0 extra).
"""
import sys

def parse(path):
    prog = []
    for raw in open(path):
        s = raw.split("#")[0].strip()
        if not s:
            continue
        op, rest = s.split(None, 1)
        a, b = [x.strip() for x in rest.split(",")]
        prog.append((op, a, b))
    return prog

def depth(prog, movcost):
    reg = {}
    mem = {}
    flag = 0
    best = 0
    store_depth = {}
    for op, a, b in prog:
        if op == "mov" and "(%0)" in a:
            t = mem.get(a, 0) + 4
            reg[b] = t
        elif op == "mov" and "(%0)" in b:
            t = reg.get(a, 0) + 1
            mem[b] = t
            store_depth[b] = t
            best = max(best, t)
        elif op == "mov":
            reg[b] = reg.get(a, 0) + movcost
        elif op == "cmp":
            flag = max(reg.get(a, 0), reg.get(b, 0)) + 1
        else:
            t = max(flag, reg.get(a, 0)) + 1
            reg[b] = max(t, reg.get(b, 0))
    return best, store_depth

for p in sys.argv[1:]:
    prog = parse(p)
    d0, sd = depth(prog, 0)
    d1, _ = depth(prog, 1)
    loads = sum(1 for op, a, b in prog if op == "mov" and "(%0)" in a)
    print(f"{p}: len={len(prog)} loads={loads} critical_path={d0} cycles (mov=0), {d1} cycles (mov=1); "
          + "stores: " + ", ".join(f"{k}@{v}" for k, v in sd.items()))
