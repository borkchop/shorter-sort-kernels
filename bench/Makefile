# Benchmark. Run: make
# Needs gcc and python3. Pins the benchmark to core 0.
# Timings are noisy when other jobs share the machine; run on an idle machine.

CC ?= gcc
PY ?= python3
K = ../kernels
B = ../baselines

.PHONY: all depth clean var

all: depth bench6 bench7 bench7_74 bench8 benchvar3 benchvar4 benchvar5
	@echo "BENCHMARK DONE"

../kernels/bench_kernels.h: $(B)/alphadev_sort6.s $(K)/sort6_56.s $(K)/sort7_73.s $(K)/sort7_74.s $(K)/sort8_90.s $(B)/alphadev_varsort3.s $(K)/varsort3_21.s $(B)/alphadev_varsort4.s $(K)/varsort4_35.s $(B)/alphadev_varsort5.s $(K)/varsort5_52.s
	$(PY) ../verify/s2c.py header ../kernels/bench_kernels.h AD6=$(B)/alphadev_sort6.s S6=$(K)/sort6_56.s AD7=$(B)/alphadev_sort7.s S7=$(K)/sort7_73.s S7_74=$(K)/sort7_74.s AD8=$(B)/alphadev_sort8.s S8=$(K)/sort8_90.s ADV3=$(B)/alphadev_varsort3.s V3=$(K)/varsort3_21.s ADV4=$(B)/alphadev_varsort4.s V4=$(K)/varsort4_35.s ADV5=$(B)/alphadev_varsort5.s V5=$(K)/varsort5_52.s

bench6: bench.c ../kernels/bench_kernels.h
	$(CC) -O3 -Wall -DN=6 -o bench6 bench.c
	./bench6

bench7: bench.c ../kernels/bench_kernels.h
	$(CC) -O3 -Wall -DN=7 -o bench7 bench.c
	./bench7

bench7_74: bench.c ../kernels/bench_kernels.h
	$(CC) -O3 -Wall -DN=7 -DSORT7_74 -o bench7_74 bench.c
	./bench7_74

bench8: bench.c ../kernels/bench_kernels.h
	$(CC) -O3 -Wall -DN=8 -o bench8 bench.c
	./bench8

benchvar3: bench_varsort.c ../kernels/bench_kernels.h
	$(CC) -O3 -Wall -DN=3 -o benchvar3 bench_varsort.c
	./benchvar3

benchvar4: bench_varsort.c ../kernels/bench_kernels.h
	$(CC) -O3 -Wall -DN=4 -o benchvar4 bench_varsort.c
	./benchvar4

benchvar5: bench_varsort.c ../kernels/bench_kernels.h
	$(CC) -O3 -Wall -DN=5 -o benchvar5 bench_varsort.c
	./benchvar5

var: benchvar3 benchvar4 benchvar5

depth:
	@echo "=== Critical-path depth ==="
	$(PY) depth.py $(B)/alphadev_sort6.s $(K)/sort6_56.s $(B)/alphadev_sort7.s $(K)/sort7_73.s $(K)/sort7_74.s $(B)/alphadev_sort8.s $(K)/sort8_90.s

clean:
	rm -f bench6 bench7 bench7_74 bench8 benchvar3 benchvar4 benchvar5
