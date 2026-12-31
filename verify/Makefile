# Verification of the sorting kernels. Run: make
# Needs gcc and python3. Everything is built from the .s files.

CC ?= gcc
PY ?= python3
K = ../kernels
B = ../baselines

VAR3 = ADV3=$(B)/alphadev_varsort3.s V3=$(K)/varsort3_21.s
VAR4 = ADV4=$(B)/alphadev_varsort4.s V4=$(K)/varsort4_35.s
VAR5 = ADV5=$(B)/alphadev_varsort5.s V5=$(K)/varsort5_52.s
ALL_KERNELS = AD6=$(B)/alphadev_sort6.s S6=$(K)/sort6_56.s AD7=$(B)/alphadev_sort7.s S7=$(K)/sort7_73.s S7_74=$(K)/sort7_74.s AD8=$(B)/alphadev_sort8.s S8=$(K)/sort8_90.s $(VAR3) $(VAR4) $(VAR5)

.PHONY: all build sim py hw clean

all: build sim py hw
	@echo "ALL CHECKS DONE"

build: verify_sim
	$(PY) s2c.py header $(K)/kernels_asm.h $(ALL_KERNELS)
	$(PY) s2c.py header $(K)/sort_kernels.h $(ALL_KERNELS)
	$(PY) s2c.py hwtest hw6.c 6 AD6=$(B)/alphadev_sort6.s S6=$(K)/sort6_56.s
	$(PY) s2c.py hwtest hw7.c 7 AD7=$(B)/alphadev_sort7.s S7=$(K)/sort7_73.s S7_74=$(K)/sort7_74.s
	$(PY) s2c.py hwtest hw8.c 8 AD8=$(B)/alphadev_sort8.s S8=$(K)/sort8_90.s
	$(PY) s2c.py hwvar hwvar3.c 3 $(VAR3)
	$(PY) s2c.py hwvar hwvar4.c 4 $(VAR4)
	$(PY) s2c.py hwvar hwvar5.c 5 $(VAR5)
	$(CC) -O2 -Wall -o hw6 hw6.c
	$(CC) -O2 -Wall -o hw7 hw7.c
	$(CC) -O2 -Wall -o hw8 hw8.c
	$(CC) -O2 -Wall -o hwvar3 hwvar3.c
	$(CC) -O2 -Wall -o hwvar4 hwvar4.c
	$(CC) -O2 -Wall -o hwvar5 hwvar5.c

verify_sim: verify_sim.c varsort_sim.inc
	$(CC) -O2 -Wall -o verify_sim verify_sim.c

sim: verify_sim
	@echo "=== C simulator: all weak orderings x 9 adversarial initial states ==="
	./verify_sim 6 $(B)/alphadev_sort6.s $(K)/sort6_56.s
	./verify_sim 7 $(B)/alphadev_sort7.s $(K)/sort7_73.s $(K)/sort7_74.s
	./verify_sim 8 $(B)/alphadev_sort8.s $(K)/sort8_90.s
	./verify_sim --var 3 $(B)/alphadev_varsort3.s $(K)/varsort3_21.s
	./verify_sim --var 4 $(B)/alphadev_varsort4.s $(K)/varsort4_35.s
	./verify_sim --var 5 $(B)/alphadev_varsort5.s $(K)/varsort5_52.s

py:
	@echo "=== Python verifier (independent implementation) ==="
	$(PY) verify.py 6 $(B)/alphadev_sort6.s $(K)/sort6_56.s
	$(PY) verify.py 7 $(B)/alphadev_sort7.s $(K)/sort7_73.s $(K)/sort7_74.s
	$(PY) verify.py 8 $(B)/alphadev_sort8.s $(K)/sort8_90.s
	$(PY) verify.py --var 3 $(B)/alphadev_varsort3.s $(K)/varsort3_21.s
	$(PY) verify.py --var 4 $(B)/alphadev_varsort4.s $(K)/varsort4_35.s
	$(PY) verify.py --var 5 $(B)/alphadev_varsort5.s $(K)/varsort5_52.s

hw: build
	@echo "=== Hardware test: kernels run natively, 9 adversarial initial states ==="
	./hw6
	./hw7
	./hw8
	./hwvar3
	./hwvar4
	./hwvar5

clean:
	rm -f verify_sim hw6 hw7 hw8 hw6.c hw7.c hw8.c hwvar3 hwvar4 hwvar5 hwvar3.c hwvar4.c hwvar5.c
