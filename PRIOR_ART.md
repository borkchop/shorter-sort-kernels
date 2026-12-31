# Prior-art check

Question: before this work, had anyone published a fixed-length sorting kernel shorter than AlphaDev's Sort6 (57 instructions), Sort7 (76) or Sort8 (91), in AlphaDev's model?

AlphaDev's model here means: x86-64 `mov`, `cmp`, `cmovl`, `cmovle`, `cmovg`, `cmovge`; `cmp` and conditional moves on registers only; inputs and outputs in a memory buffer; every instruction counted; correct for all inputs including ties.

Checked on December 31, 2026: web search, arXiv, Zenodo, GitHub repository search, Hacker News (Algolia search), and X (full-archive search).

## Verdict

We found no earlier public kernel with Sort6 under 57, Sort7 under 76, or Sort8 under 91 in this model. On that basis the three kernels appear to be new. Caveats are listed at the end.

## Sources checked

| Source | What it reports | Shorter Sort6/7/8 in AlphaDev's model? |
|---|---|---|
| Mankowitz et al., Nature 618, 257-263 (2023), [DOI 10.1038/s41586-023-06004-9](https://doi.org/10.1038/s41586-023-06004-9), and [google-deepmind/alphadev](https://github.com/google-deepmind/alphadev) | The baselines. The paper says AlphaDev saved "three instructions on sort 6, two instructions on sort 7 and one instruction on sort 8". The repository lists 57, 76 and 91. | Baseline |
| Ullrich and Hack, "Synthesis of Sorting Kernels", CGO 2025, [DOI 10.1145/3696443.3708954](https://doi.org/10.1145/3696443.3708954) ([artifact on Zenodo](https://zenodo.org/records/14549280)) | Enumerative synthesis. Optimal lengths 11 (n = 3) and 20 (n = 4) in a register-only model that leaves out loads and stores. For n = 6 its table gives "about 45" register instructions, which is about 57 once the 12 loads and stores are added. It reports results for n = 3 to 5 and does not give a shorter n = 6, 7 or 8 kernel. | No |
| Chen, "How Short Can a Branchless Sort Be?", Zenodo, October 2026, [DOI 10.5281/zenodo.23676958](https://doi.org/10.5281/zenodo.23676958) ([code](https://github.com/jeffchen006/alphadev-sort-optimality)) | Certified optimality of AlphaDev's Sort3 (17) and Sort4 (28) in AlphaDev's model, and a study of Sort5 (42). Does not treat Sort6 to Sort8. | No |
| Neri, "Shorter and faster than Sort3AlphaDev", [arXiv:2307.14503](https://arxiv.org/abs/2307.14503) (2023) | Sort3 with 14 instructions using a loop, and 15 branchless instructions using `sbb`/`adc`, table lookups and indexed stores. Outside the model, and only Sort3. | No |
| Mimicry, "Faster Sorting Beyond DeepMind's AlphaDev" (2023), [github.com/mimicry-ai/sort](https://github.com/mimicry-ai/sort) | Faster Sort3 and Sort4 using a wider set of instructions, including SIMD shuffles. Outside the model, and only Sort3 and Sort4. | No |
| [arXiv:2503.05934](https://arxiv.org/abs/2503.05934), merge sort and quick sort using AlphaDev kernels as base cases | Uses AlphaDev's kernels inside larger sorts. Does not shorten the fixed-length kernels. | No |
| LLVM libc++, [D118029](https://lists.llvm.org/pipermail/libcxx-commits/2022-January/032628.html) | Adopted AlphaDev's Sort3 to Sort5. No fixed Sort6 to Sort8 kernels. | No |
| GitHub: [NeuralCoder3/sort_comparison](https://github.com/NeuralCoder3/sort_comparison), [NeuralCoder3/stoke-sort](https://github.com/NeuralCoder3/stoke-sort), [merement/sorts-test](https://github.com/merement/sorts-test), [rob-pitkin/alphadev-sorting](https://github.com/rob-pitkin/alphadev-sorting), [eyepatchParrot/sort6](https://github.com/eyepatchParrot/sort6) | Comparisons, reproductions, sorting-network training, and a 2016-2017 AVX experiment on sorting 6 integers. No shorter kernel in the model. | No |
| Hacker News threads on AlphaDev (June 2023 onward) | Discussion of the Sort3 swap move and benchmarks. No shorter Sort6 to Sort8 kernel. | No |
| X full-archive search, June 2023 to December 2026 ("AlphaDev sort6", "AlphaDev sort", "AlphaDev 57 instructions", "sorting kernels synthesis", "branchless sort cmov shorter") | News and retrospectives about AlphaDev. No post claiming a shorter Sort6, Sort7 or Sort8. A second full-archive search on the same day ("AlphaDev sort7", "AlphaDev sort8", "AlphaDev 73 instructions", "AlphaDev 90 instructions", "AlphaDev sorting shorter") also found no such claim. | No |

## Variable-length sorts (added for v1.1.0)

Checked on December 31, 2026 with web searches, a GitHub repository search for "varsort", Hacker News, and X full-archive searches for "AlphaDev VarSort", "VarSort5" and "VarSort4 AlphaDev".

| Source | What it reports | Shorter variable-length kernel in AlphaDev's model? |
|---|---|---|
| Mankowitz et al., Nature 2023, [PMC10247365](https://pmc.ncbi.nlm.nih.gov/articles/PMC10247365/) | Table 1a: length-optimized VarSort3/4/5 at 21, 37 and 63 instructions. Table 1b reports the results of latency optimization. | Baseline |
| [google-deepmind/alphadev](https://github.com/google-deepmind/alphadev) | VarSort3AlphaDev, VarSort4AlphaDev and VarSort5AlphaDev, listed as 25, 57 and 80. These are 25, 56 and 78 real instructions. | Baseline |
| [AlphaDev GitHub issue 2](https://github.com/google-deepmind/alphadev/issues/2) | Discussion of benchmarking AlphaDev. No shorter VarSort kernel found. | No |
| Ullrich and Hack, CGO 2025; Chen, Zenodo 2026 | Synthesis and optimality results for fixed-length sorting kernels. No variable-length kernel shorter than AlphaDev's found. | No |
| [X post, October 2025](https://x.com/RMajdoddin/status/1975625883231691210) | Comment on the order of length checks in AlphaDev's VarSort4. No shorter kernel. | No |

We found no earlier public variable-length kernel shorter than our VarSort5, or shorter than our VarSort4 when counting real instructions, in this model. Our VarSort3 matches Table 1a in real instructions. The comparison with Table 1a depends on label counting for VarSort3 and VarSort4, as explained in the README. The same caveats as below apply.

## Caveats

- Unpublished or private work cannot be ruled out. A shorter kernel could exist without being posted anywhere we searched.
- Search engines do not index everything. A kernel posted without the words we searched for could be missed.
- Model differences matter. Some published "shorter" or "faster" sorts use branches, SIMD, or memory operands in `cmp`/`cmov`. Those are outside AlphaDev's model and are not comparable on instruction count.
- Ullrich and Hack's n = 6 entry is an estimate ("about 45") in their register-only model, not a kernel or a proof.
- The AlphaDev paper counts instructions for fixed sorts. Speed is a separate question, and our Sort7 is shorter but slower (see README).
