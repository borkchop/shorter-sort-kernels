#define _GNU_SOURCE
/* bench_varsort.c - pinned-core benchmark of VarSort against AlphaDev's GitHub kernels.
 * Built with -DN=3, 4 or 5.
 * TP: 65536 independent buffers, refilling outside the timed region.
 * LAT: dependent chain; one bit of the previous sorted output is XORed into buffer[1].
 * Inputs: random k in 1..N, then each fixed k. All values are random signed integers.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>
#include <sched.h>
#include "../kernels/bench_kernels.h"

#ifndef N
#define N 5
#endif
#if N < 3 || N > 5
#error N must be 3, 4 or 5
#endif
#define CLOBBERS "rax","rcx","rdx","r8","r9","r10","memory","cc"
#define DEF(TAG, NAME) \
static void __attribute__((noinline)) TAG##_ni(int *buffer) { asm volatile(NAME##_ASM : "+r"(buffer) : : CLOBBERS); } \
static inline __attribute__((always_inline)) void TAG##_in(int *buffer) { asm volatile(NAME##_ASM : "+r"(buffer) : : CLOBBERS); }
#if N == 3
DEF(ad, ADV3)
DEF(ours, V3)
#elif N == 4
DEF(ad, ADV4)
DEF(ours, V4)
#else
DEF(ad, ADV5)
DEF(ours, V5)
#endif

#define M 65536
#define TRIALS 21
static int src[M][8], work[M][8];

static double now_ns(void) {
    struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1e9 + (double)ts.tv_nsec;
}
static int cmp_dbl(const void *a, const void *b) {
    double x=*(const double*)a, y=*(const double*)b; return (x>y)-(x<y);
}
static uint64_t rng=UINT64_C(0x123456789abcdef);
static uint64_t rnd(void) { rng^=rng<<13; rng^=rng>>7; rng^=rng<<17; return rng; }

#define RUN(TAG) \
static double tp_##TAG(int reps) { \
 double total=0; volatile int sink=0; \
 for(int r=0;r<reps;r++){ memcpy(work,src,sizeof work); double t=now_ns(); \
   for(int i=0;i<M;i++) { TAG(work[i]); } total+=now_ns()-t; sink^=work[M-1][1]; } \
 (void)sink; return total/((double)reps*M); } \
static double lat_##TAG(int reps) { \
 int b[8]={0}, dep=0; double t=now_ns(); \
 for(int r=0;r<reps;r++) for(int i=0;i<M;i++){ \
   for(int j=0;j<=N;j++) b[j]=src[i][j]; \
   b[1]^=dep; TAG(b); dep=(b[1]^b[b[0]])&1; } \
 volatile int sink=dep; (void)sink; return (now_ns()-t)/((double)reps*M); }
RUN(ad_ni) RUN(ad_in) RUN(ours_ni) RUN(ours_in)

typedef double (*runner)(int);
static void pair(const char *mode, int fk, runner fa, runner fb) {
 char label[64];
 if(fk) snprintf(label,sizeof label,"k=%d",fk); else snprintf(label,sizeof label,"random k");
 double a[TRIALS],b[TRIALS];
 fa(1); fb(1);
 for(int t=0;t<TRIALS;t++){
   if(t%2==0){a[t]=fa(2);b[t]=fb(2);} else {b[t]=fb(2);a[t]=fa(2);}
 }
 qsort(a,TRIALS,sizeof(double),cmp_dbl); qsort(b,TRIALS,sizeof(double),cmp_dbl);
 double x=a[TRIALS/2],y=b[TRIALS/2];
 printf("%-16s %-9s | AlphaDev: %6.2f (%.2f) | ours: %6.2f (%.2f) | ours vs AlphaDev: %+5.1f%%\n",
   mode,label,x,a[3*TRIALS/4]-a[TRIALS/4],y,b[3*TRIALS/4]-b[TRIALS/4],100.0*(y-x)/x);
}

int main(void) {
 cpu_set_t set; CPU_ZERO(&set); CPU_SET(0,&set); sched_setaffinity(0,sizeof set,&set);
 printf("=== VarSort%d: pinned core 0, %d interleaved trials x %d calls, median ns/call (IQR) ===\n",N,TRIALS,M*2);
 for(int fk=0;fk<=N;fk++){
   for(int i=0;i<M;i++){
     int k=fk?fk:1+(int)((rnd()>>32)%N);
     src[i][0]=k;
     for(int j=1;j<8;j++) src[i][j]=(int)(rnd()>>32 & 0xffff)-32768;
   }
   for(int i=0;i<M;i++){
     int x[8],y[8],e[8];
     memcpy(x,src[i],sizeof x);memcpy(y,src[i],sizeof y);memcpy(e,src[i],sizeof e);
     int k=e[0];
     for(int a=2;a<=k;a++){int v=e[a],b=a;while(b>1 && e[b-1]>v){e[b]=e[b-1];b--;}e[b]=v;}
     ad_ni(x);ours_ni(y);
     if(memcmp(x,e,sizeof x)||memcmp(y,e,sizeof y)){fprintf(stderr,"benchmark correctness check failed\n");return 1;}
   }
   pair("TP  (noinline)",fk,tp_ad_ni,tp_ours_ni);
   pair("TP  (inline)",fk,tp_ad_in,tp_ours_in);
   pair("LAT (noinline)",fk,lat_ad_ni,lat_ours_ni);
   pair("LAT (inline)",fk,lat_ad_in,lat_ours_in);
 }
 return 0;
}
