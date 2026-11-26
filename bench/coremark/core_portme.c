/* CoreMark port for the simulation testbenches (memory-mapped console and cycle counter).
 * Structure and seed values follow the CoreMark barebones port template,
 * Copyright 2018 EEMBC, Apache License 2.0. */
#include "coremark.h"
#define MMIO_PUTC  (*(volatile unsigned int*)0x10000000)
#define MMIO_CYCLE (*(volatile unsigned int*)0x10000004)
#if VALIDATION_RUN
volatile ee_s32 seed1_volatile = 0x3415;
volatile ee_s32 seed2_volatile = 0x3415;
volatile ee_s32 seed3_volatile = 0x66;
#endif
#if PERFORMANCE_RUN
volatile ee_s32 seed1_volatile = 0x0;
volatile ee_s32 seed2_volatile = 0x0;
volatile ee_s32 seed3_volatile = 0x66;
#endif
#if PROFILE_RUN
volatile ee_s32 seed1_volatile = 0x8;
volatile ee_s32 seed2_volatile = 0x8;
volatile ee_s32 seed3_volatile = 0x8;
#endif
volatile ee_s32 seed4_volatile = ITERATIONS;
volatile ee_s32 seed5_volatile = 0;
ee_u32 default_num_contexts = 1;
void uart_send_char(char c){ MMIO_PUTC = (unsigned char)c; }
static CORETIMETYPE t0, t1;
void start_time(void){ t0 = MMIO_CYCLE; }
void stop_time(void){ t1 = MMIO_CYCLE; }
CORE_TICKS get_time(void){ return t1 - t0; }
secs_ret time_in_secs(CORE_TICKS ticks){ return (secs_ret)(ticks / EE_TICKS_PER_SEC); }
void portable_init(core_portable *p, int *argc, char *argv[]){ (void)argc;(void)argv; p->portable_id = 1; }
void portable_fini(core_portable *p){ p->portable_id = 0; }
