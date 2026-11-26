/* Embench board support for the five-core study: cycle counter and console via memory-mapped I/O. */
#include "support.h"
#define MMIO_PUTC  (*(volatile unsigned int*)0x10000000)
#define MMIO_CYCLE (*(volatile unsigned int*)0x10000004)
static unsigned int t0, t1;
static void puts_(const char *s) { while (*s) MMIO_PUTC = (unsigned char)*s++; }
static void putu(unsigned int v) { char b[12]; int i = 0; if (!v) b[i++] = '0'; while (v) { b[i++] = '0' + v % 10; v /= 10; } while (i) MMIO_PUTC = b[--i]; }
void initialise_board (void) {}
void __attribute__ ((noinline)) start_trigger (void) { t0 = MMIO_CYCLE; }
void __attribute__ ((noinline)) stop_trigger (void) { t1 = MMIO_CYCLE; puts_("EMBENCH_CYCLES "); putu(t1 - t0); puts_("\n"); }
