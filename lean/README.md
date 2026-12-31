# Machine-Checked Lean 4 Proofs for Shorter AlphaDev-Beating Sorting Kernels

Pure Lean 4 (v4.37.0, zero external dependencies, zero `sorry`, zero `native_decide`) formal verification of the five AlphaDev-beating x86-64 sorting kernels from [borkchop/shorter-sort-kernels](https://github.com/borkchop/shorter-sort-kernels):

- **VarSort5** (`kernels/varsort5_52.s`, 52 instructions vs AlphaDev's 63): `SortLean.varsort5_correct`
- **Sort6** (`kernels/sort6_56.s`, 56 instructions vs AlphaDev's 57): `SortLean.sort6_correct`
- **Sort7 (73-instr)** (`kernels/sort7_73.s`, 73 instructions vs AlphaDev's 76): `SortLean.sort7_73_correct`
- **Sort7 (74-instr)** (`kernels/sort7_74.s`, 74 instructions vs AlphaDev's 76): `SortLean.sort7_74_correct`
- **Sort8** (`kernels/sort8_90.s`, 90 instructions vs AlphaDev's 91): `SortLean.sort8_correct`

## What is proved

For every kernel, over exact signed 32-bit (`Int32`) AT&T x86-64 semantics (`mov`, `cmp`, `cmpl`, `cmovl`, `cmovle`, `cmovg`, `cmovge`, `je`, `jle`):
1. **Sortedness**: output slice is non-decreasing in signed 32-bit order on all `Int32` inputs (including `INT32_MIN`, `INT32_MAX`, and arbitrary ties).
2. **Permutation**: output slice is a `List.Perm` of the input slice.
3. **Frame / canary preservation**: every memory slot outside the sorted range (including `buffer[0]` in VarSort5) is untouched, and the result is independent of arbitrary initial register values and flags.
4. **Source correspondence**: `SortLean/Kernels.lean` is generated directly from `../kernels/*.s` by `gen_kernels.py`, and each kernel has a Lean-checked theorem (`*_matches_file`) proving its AST pretty-prints line-for-line equal to the published `.s` file.

## Proof method

Instead of enumerating weak orderings (545,835 for Sort8), `SortLean/BoolProof.lean` proves a general **Two-Threshold Boolean Equivariance Theorem** reducing full `Int32` correctness of copy-move/swap-move kernels to `2^k` Boolean inputs (at most 256 for Sort8), closed entirely by pure Lean 4 kernel `decide`. Every main theorem depends only on Lean's standard axioms `[propext, Classical.choice, Quot.sound]`.

## Trust base

The proofs are checked by Lean's kernel. They trust the instruction semantics in `SortLean/Machine.lean`, a short model of the x86-64 instructions above, which is meant to be read and audited directly.

## Build and verify

Requires [elan](https://github.com/leanprover/elan). From the repository root:

```bash
cd lean
python3 verify_sync.py
lake build SortLean
```
