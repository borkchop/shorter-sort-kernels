# Baselines

These are DeepMind AlphaDev's fixed-length sorting kernels, copied from
`sort_functions_test.cc` in https://github.com/google-deepmind/alphadev
(commit 709dfb1, Apache-2.0, Copyright 2023 DeepMind Technologies Limited).

| File | Function in the DeepMind source | Instructions |
|---|---|---:|
| alphadev_sort6.s | Sort6AlphaDev | 57 |
| alphadev_sort7.s | Sort7AlphaDev | 76 |
| alphadev_sort8.s | Sort8AlphaDev | 91 |

Only whitespace and the doubled percent signs (`%%` becomes `%`) were changed.
The instruction counts match the DeepMind source. See ../NOTICE.
