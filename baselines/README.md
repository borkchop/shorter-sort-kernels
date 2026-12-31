# Baselines

These are DeepMind AlphaDev's fixed-length and variable-length sorting kernels, copied from
`sort_functions_test.cc` in https://github.com/google-deepmind/alphadev
(commit 709dfb1, Apache-2.0, Copyright 2023 DeepMind Technologies Limited).

| File | Function in the DeepMind source | Instructions |
|---|---|---:|
| alphadev_sort6.s | Sort6AlphaDev | 57 |
| alphadev_sort7.s | Sort7AlphaDev | 76 |
| alphadev_sort8.s | Sort8AlphaDev | 91 |
| alphadev_varsort3.s | VarSort3AlphaDev | 25 |
| alphadev_varsort4.s | VarSort4AlphaDev | 56 (57 with internal labels) |
| alphadev_varsort5.s | VarSort5AlphaDev | 78 (80 with internal labels) |

Only whitespace and the doubled percent signs (`%%` becomes `%`) were changed.
The instruction counts match the DeepMind source. The DeepMind README counts internal labels in its VarSort4 and VarSort5 lengths.
The variable-length files retain their labels and unreachable instructions.
The shorter length-optimized VarSort kernels reported in Nature Table 1a (21, 37 and 63) were not published as assembly, so they are not included here. See ../NOTICE.
