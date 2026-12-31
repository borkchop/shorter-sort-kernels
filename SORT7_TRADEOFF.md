# Sort7 length and latency tradeoff

Nine Sort7 candidates were compared with AlphaDev's 76-instruction Sort7 before two of them were included here: the 73-instruction kernel for the fewest instructions, and the 74-instruction kernel for about the same speed.

The names in these tables are the original candidate names. The candidate named sort7_74.s here is a different kernel from the included kernels/sort7_74.s, which came from sort7_74_fast.s.

All deltas are changes in time per call relative to AlphaDev 76. Negative means less time.

| Kernel | Instructions | Registers | Depth, mov=1 | Depth, mov=0 | Latency noinline | Latency inline | Throughput time noinline | Throughput time inline | C sim | Hardware |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---|---|
| AlphaDev Sort7 | 76 | 11 | 19 | 17 | baseline | baseline | baseline | baseline | PASS | PASS |
| `sort7_73.s` | 73 | 11 | 25 | 25 | +31.6% | +31.5% | +0.5% | +1.9% | PASS | PASS |
| `sort7_73_d8.s` | 73 | 11 | 21 | 21 | +16.7% | +18.5% | +0.4% | +0.5% | PASS | PASS |
| `sort7_73_d8a.s` | 73 | 11 | 21 | 21 | +17.1% | +18.9% | +0.1% | +0.5% | PASS | PASS |
| `sort7_73_d8b.s` | 73 | 11 | 21 | 21 | +18.4% | +19.1% | +0.5% | +0.4% | PASS | PASS |
| `sort7_73_d8c.s` (included as `kernels/sort7_73.s`) | 73 | 11 | 21 | 21 | +17.4% | +17.8% | +0.6% | +1.1% | PASS | PASS |
| `sort7_74.s` | 74 | 11 | 17 | 17 | +3.1% | +4.0% | +0.6% | +2.0% | PASS | PASS |
| `sort7_74_fast.s` (included as `kernels/sort7_74.s`) | 74 | 11 | 17 | 17 | -0.9% | +0.3% | +0.5% | +1.5% | PASS | PASS |
| `sort7_75.s` | 75 | 11 | 17 | 17 | +1.0% | +0.5% | +0.2% | +0.8% | PASS | PASS |
| `sort7_75_il.s` | 75 | 11 | 17 | 17 | +4.3% | +4.5% | +0.7% | +1.1% | PASS | PASS |

Depth uses `bench/depth.py`: load 4 cycles, cmp 1, conditional move 1, store 1, and register moves at either 1 or 0 cycles. The timings are medians over four passes on random, sorted and reverse inputs, excluding measurements where the AlphaDev baseline was unusually slow or variable. Every candidate passed the C simulator and the native hardware test on all 47,293 weak orderings from 9 adversarial initial states.

## rdtsc cross-check

Median of three runs. Both modes are dependent chains; they differ only in how the input is copied into the buffer.

| Kernel | rdtsc dependent, XOR before copy (mode 0) | rdtsc dependent, copy then XOR (mode 1) | rdtsc independent (mode 2) | All-output dependent, mode 0 | All-output dependent, mode 1 |
|---|---:|---:|---:|---:|---:|
| `sort7_73.s` | +32.4% | +45.0% | +1.9% | +29.1% | +51.8% |
| `sort7_73_d8.s` | +17.5% | +20.4% | +0.8% | +10.3% | +25.5% |
| `sort7_73_d8a.s` | +17.4% | +20.6% | +0.3% | +10.7% | +26.2% |
| `sort7_73_d8b.s` | +19.1% | +27.0% | +0.8% | +13.1% | +31.8% |
| `sort7_73_d8c.s` | +18.2% | +11.9% | +0.8% | +14.3% | +22.0% |
| `sort7_74.s` | +3.6% | +14.1% | +0.9% | +0.4% | +22.2% |
| `sort7_74_fast.s` | -1.1% | +7.2% | +1.3% | -1.6% | +17.9% |
| `sort7_75.s` | +1.4% | +9.0% | +0.1% | -1.2% | +18.6% |
| `sort7_75_il.s` | +5.1% | +14.7% | +1.2% | +1.8% | +24.1% |

Mode 0 agrees with the main benchmark. In mode 1, every candidate showed higher latency, including the 74-instruction kernel at +7.2%. In mode 1, AlphaDev took an unusually short time, close to independent calls; the cause was not determined. The release timings are in `bench/results/bench_run_with_sort7_74.log`.
