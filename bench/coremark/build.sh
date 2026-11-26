#!/bin/sh
# Build bare-metal CoreMark for the testbenches.
#   bench/coremark/build.sh <iterations> <outdir>      -> <outdir>/coremark.{elf,hex,dis}
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
CM=$HERE/../../third_party/coremark
IT=${1:-10}; OUT=${2:-build/sw/coremark_it$IT}
mkdir -p "$OUT"
riscv64-unknown-elf-gcc -O3 -funroll-all-loops -finline-limit=200 -fno-common -fno-builtin-printf -ffreestanding \
    -march=rv32im -mabi=ilp32 -DITERATIONS=$IT -DPERFORMANCE_RUN=1 -DFLAGS_STR='"-O3 -funroll-all-loops -finline-limit=200"' \
    -I"$HERE" -I"$CM" \
    "$CM/core_list_join.c" "$CM/core_main.c" "$CM/core_matrix.c" "$CM/core_state.c" "$CM/core_util.c" \
    "$HERE/core_portme.c" "$HERE/eeprintf.c" "$HERE/strfn.c" "$HERE/start.S" \
    -nostartfiles -nostdlib -T "$HERE/link.ld" -Wl,--gc-sections -lgcc -o "$OUT/coremark.elf"
riscv64-unknown-elf-objcopy -O verilog --verilog-data-width=4 "$OUT/coremark.elf" "$OUT/coremark.hex"
riscv64-unknown-elf-objdump -d "$OUT/coremark.elf" > "$OUT/coremark.dis"
