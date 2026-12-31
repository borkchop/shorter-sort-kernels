# Shorter fixed-length sorting kernels than DeepMind's AlphaDev

This repository holds branchless x86-64 kernels that sort 6, 7 and 8 signed 32-bit integers in place, written in the same instruction model DeepMind's AlphaDev used. Each one has fewer instructions than the matching AlphaDev kernel in [google-deepmind/alphadev](https://github.com/google-deepmind/alphadev).

| Kernel | AlphaDev length | Ours | Verification | Latency vs AlphaDev | Throughput vs AlphaDev |
|---|---:|---:|---|---|---|
| Sort6 | 57 | **56** | all 4,683 weak orderings, 3 checkers, native hardware incl. 20M random tests | about 8-9% lower | tie to slightly lower |
| Sort7 (fewest instructions) | 76 | **73** | all 47,293 weak orderings, 3 checkers, native hardware | **about 18% higher (slower)** | within about 3% either way, varies between runs |
| Sort7 (near-AlphaDev latency) | 76 | **74** | all 47,293 weak orderings, 3 checkers, native hardware | within about 1%; one rdtsc mode +7.2% | about 0.5 to 1.5% slower |
| Sort8 | 91 | **90** | all 545,835 weak orderings, 3 checkers, native hardware | about equal to 2% lower | about 2% lower (faster) |

"Lower" means less time. Length is the number of assembly instructions, loads and stores included, which is the metric AlphaDev optimized for the fixed-length sorts.

**Sort7 has two options.** Use the 73-instruction kernel (`kernels/sort7_73.s`) for the fewest instructions; it has about 17% higher latency than AlphaDev's. Use the 74-instruction kernel (`kernels/sort7_74.s`) for about the same speed.

- **73 instructions:** this kernel has a longer chain of dependent instructions than AlphaDev's 76 (see "Critical-path depth" below), and on our benchmark it takes about 17 to 18% longer per call when calls depend on each other. When many independent arrays are sorted, it is within about 3% of AlphaDev, faster in some runs and slower in others. An earlier 73-instruction version had about 31% higher latency; the 73-instruction version in this repository is a rescheduled version of it.
- **74 instructions:** this kernel uses 74 instructions against AlphaDev's 76. On the benchmark in this repository, its dependent-call latency is within about 1% of AlphaDev's (-0.9% as a separate function, +0.3% inline). One mode of a separate rdtsc cross-check shows +7.2% latency. Its throughput is about 0.5 to 1.5% slower.

See [SORT7_TRADEOFF.md](SORT7_TRADEOFF.md) for the comparison of the Sort7 candidates.

## The model

The kernels follow AlphaDev's fixed-sort setting (Mankowitz et al., Nature 2023):

- Instructions: `mov`, `cmp`, `cmovl`, `cmovle`, `cmovg`, `cmovge`, in AT&T syntax.
- `cmp` and conditional moves take register operands only.
- `mov` can load from or store to the buffer (`off(%0)`), or copy between registers.
- Registers: Sort6 uses 8 registers (`eax`, `ebx`, `ecx`, `edx`, `r8d`-`r11d`). Sort7 and Sort8 use 11 (`eax`, `ebx`, `ecx`, `edx`, `r8d`-`r14d`). Our kernels use the same registers as AlphaDev's.
- Length counts every instruction once.
- The kernel must sort correctly for every input, including ties, and whatever garbage the registers and flags held before the call.

AlphaDev reported these kernels in the Nature paper: "We managed to save three instructions on sort 6, two instructions on sort 7 and one instruction on sort 8". The instruction counts 57, 76 and 91 are those of `Sort6AlphaDev`, `Sort7AlphaDev` and `Sort8AlphaDev` in the DeepMind repository. Table 1 of the paper lists only Sort 3 to 5.

## How the savings work

A sorting network compares two values and swaps them if they are out of order. Written out with conditional moves, one comparator takes 4 instructions: copy one value to a spare register, compare, then two conditional moves. An n-element kernel also needs n loads and n stores. So the textbook networks give 60, 78 and 92 instructions for 6, 7 and 8 elements.

AlphaDev found two shortcuts, the "swap move" and the "copy move". Both use an ordering that an earlier comparison already guarantees. If you already know B <= C, then computing min(A, B) is enough where the network computes min(A, B, C), and that saves one instruction. AlphaDev used these shortcuts to get to 57, 76 and 91.

Our kernels go one step further in the same direction:

- **Fewer reloads.** AlphaDev's Sort6 loads 9 times, so three inputs are read from memory twice. Ours loads each of the 6 inputs once and keeps copies in registers instead (8 register copies instead of 6). On current Intel cores a register copy is usually handled by renaming and costs almost nothing, while a reload uses a load port.
- **Comparators that need no copy.** In our Sort6 merge step, two of the comparators write their result straight into a register that already holds the value that would otherwise have to be copied first. This works because earlier comparisons guarantee which of the two values can be overwritten. Each such comparator costs 3 instructions instead of 4.
- **Same idea for Sort7 and Sort8.** Both load each input once (7 and 8 loads, against 9 and 10 for AlphaDev). The 73-instruction Sort7 saves 2 reloads and 1 register copy. The 74-instruction Sort7 saves 2 reloads. Sort8 saves 2 reloads and 1 conditional move, and uses 2 more register copies.

Instruction mix:

| Kernel | loads | stores | reg mov | cmp | cmov | total |
|---|---:|---:|---:|---:|---:|---:|
| AlphaDev Sort6 | 9 | 6 | 6 | 12 | 24 | 57 |
| Our Sort6 | 6 | 6 | 8 | 12 | 24 | 56 |
| AlphaDev Sort7 | 9 | 7 | 12 | 16 | 32 | 76 |
| Our Sort7 (73) | 7 | 7 | 11 | 16 | 32 | 73 |
| Our Sort7 (74) | 7 | 7 | 12 | 16 | 32 | 74 |
| AlphaDev Sort8 | 10 | 8 | 15 | 19 | 39 | 91 |
| Our Sort8 | 8 | 8 | 17 | 19 | 38 | 90 |

## Verification

Each kernel is checked three ways, all built from the `.s` files:

1. `verify/verify_sim.c`: a C simulator. It checks the instruction set and register budget, then runs every weak ordering (every pattern of ties) from 9 adversarial starting states: 3 garbage presets for the registers times 3 starting flag states.
2. `verify/verify.py`: a separate Python implementation of the same check, plus a run where registers and flags start unwritten.
3. A native hardware test generated by `verify/s2c.py`. The kernel runs as real x86-64 code on every weak ordering from the same 9 adversarial starting states, plus 2,000,000 random inputs that include `INT_MIN` and `INT_MAX`.

Weak orderings: 4,683 for Sort6, 47,293 for Sort7, 545,835 for Sort8. All three AlphaDev baselines pass the same checks. As a negative control, our Sort6 with its last store deleted fails all three checkers.

Sort6 was also tested earlier with 20 million random inputs on real hardware, and the 73-instruction Sort7 with 20 million random and extreme-value inputs.

```
cd verify
make
```

## Benchmark

`bench/bench.c` pins itself to core 0 and runs 41 interleaved trials per kernel, reporting the median ns/call and the interquartile range.

- **Latency**: each call's first input is XORed with one bit from the previous call's output, so calls cannot overlap.
- **Throughput**: 4,096 independent buffers are sorted in place.

```
cd bench
make
```

Recorded Sort6 result (pinned core 0, 41 interleaved trials): latency about 8-9% lower than AlphaDev's Sort6, throughput a tie or slightly lower. Reruns on this shared machine were noisier. In one run latency was 4-8% lower and throughput 3-5% lower. In later runs latency was about 5-10% lower and throughput ranged from about 5% lower to about 1% higher.

Results from one run of the benchmark in this repository (pinned core 0, 41 interleaved trials, random inputs). The machine was shared with other jobs, and throughput in particular moved between runs. The logs are in `bench/results/`.

| Kernel | Latency, separate function | Latency, inline | Throughput, separate function | Throughput, inline |
|---|---|---|---|---|
| Sort6 | 8.11 vs 8.92 ns (-9.1%) | 8.13 vs 8.85 ns (-8.1%) | 4.18 vs 4.16 ns (+0.6%) | 3.86 vs 3.88 ns (-0.4%) |
| Sort7, 73 instructions | 10.82 vs 9.20 ns (+17.6%) | 10.79 vs 9.17 ns (+17.6%) | 8.75 vs 8.80 ns (-0.5%) | 8.07 vs 8.17 ns (-1.3%) |
| Sort7, 74 instructions (later run) | 9.16 vs 9.24 ns (-0.9%) | 9.24 vs 9.23 ns (+0.1%) | 5.42 vs 5.38 ns (+0.7%) | 5.26 vs 5.21 ns (+0.9%) |
| Sort8 | 9.87 vs 9.84 ns (+0.3%) | 9.87 vs 10.04 ns (-1.7%) | 6.40 vs 6.51 ns (-1.7%) | 6.19 vs 6.29 ns (-1.5%) |

Each cell is ours vs AlphaDev. Negative means ours took less time. The 74-instruction row is from `bench/results/bench_run_with_sort7_74.log`. Running `make` in `bench/` also builds and runs `bench7_74`, which compares the 74-instruction kernel with AlphaDev's Sort7.

### Critical-path depth

`bench/depth.py` computes the longest chain of dependent instructions. Costs: load 4 cycles, cmp 1, conditional move 1, store 1.

| Kernel | depth, register mov = 1 cycle | depth, register mov = 0 cycles |
|---|---:|---:|
| AlphaDev Sort6 | 17 | 15 |
| Our Sort6 | 16 | 15 |
| AlphaDev Sort7 | 19 | 17 |
| Our Sort7 (73) | 21 | 21 |
| Our Sort7 (74) | 17 | 17 |
| AlphaDev Sort8 | 22 | 19 |
| Our Sort8 | 17 | 17 |

For Sort6, "16 vs 17 cycles" holds when register moves cost 1 cycle. If register moves are free (move elimination), both Sort6 kernels have depth 15. The measured latency still favors our Sort6, which fits the fewer loads. For Sort7, our 73-instruction kernel's depth is larger than AlphaDev's under both cost models (21 against 19, or 21 against 17), which matches its slower latency. Our 74-instruction kernel has depth 17 under both cost models.

## Limitations

- Timings come from one machine, an Intel Xeon under KVM. Other microarchitectures can rank the kernels differently.
- The record claim is about instruction count, the metric AlphaDev used for fixed-length sorts. It is not a claim that every kernel is faster.
- The 73-instruction Sort7 is shorter but slower in dependent-call latency. The 74-instruction Sort7 has about the same latency on the main benchmark, but is slightly slower in throughput and was 7.2% slower in one rdtsc latency mode.
- We do not claim any of these lengths is optimal. Shorter kernels may exist.
- The prior-art check is in [PRIOR_ART.md](PRIOR_ART.md). We found no earlier public kernel shorter than AlphaDev's in this model, but unpublished work cannot be ruled out.

## Files

- `kernels/`: our kernels (`sort6_56.s`, `sort7_73.s`, `sort7_74.s`, `sort8_90.s`) and `sort_kernels.h`, a C header with the same kernels as inline assembly.
- `SORT7_TRADEOFF.md`: comparison of the Sort7 candidates by length, depth, latency and throughput.
- `baselines/`: AlphaDev's Sort6, Sort7 and Sort8 from google-deepmind/alphadev, with attribution.
- `verify/`: the C simulator, the Python verifier, the hardware-test generator and a Makefile.
- `bench/`: the benchmark, the depth tool and a Makefile.

## License

Apache-2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE). The baseline kernels are Copyright 2023 DeepMind Technologies Limited, Apache-2.0.

## Reference

Mankowitz, D. J. et al. Faster sorting algorithms discovered using deep reinforcement learning. Nature 618, 257-263 (2023). DOI [10.1038/s41586-023-06004-9](https://doi.org/10.1038/s41586-023-06004-9).
