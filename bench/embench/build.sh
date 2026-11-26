#!/bin/sh
# Build one Embench-IoT program for the testbenches (integer programs; needs picolibc for rv32im).
#   bench/embench/build.sh <program> <outdir>      -> <outdir>/<program>.{elf,hex}
set -e
HERE=$(cd "$(dirname "$0")" && pwd)
E=$HERE/../../third_party/embench-iot
CMK=$HERE/../coremark
PL=${PICOLIBC:-/usr/lib/picolibc/riscv64-unknown-elf}
b=$1; OUT=${2:-build/sw/embench}
mkdir -p "$OUT"
riscv64-unknown-elf-gcc -O2 -march=rv32im -mabi=ilp32 -ffunction-sections -fdata-sections \
    -DWARMUP_HEAT=0 -DGLOBAL_SCALE_FACTOR=1 -DCPU_MHZ=1 \
    -isystem "$PL/include" -I"$E/support" -I"$HERE" \
    "$E"/src/"$b"/*.c "$E/support/main.c" "$E/support/beebsc.c" "$HERE/boardsupport.c" "$CMK/start.S" \
    -nostdlib -T "$CMK/link.ld" -Wl,--gc-sections -Wl,--no-warn-rwx-segments \
    -L"$PL/lib/release/rv32im/ilp32" -lc -lm -lgcc -o "$OUT/$b.elf"
riscv64-unknown-elf-objcopy -O verilog --verilog-data-width=4 "$OUT/$b.elf" "$OUT/$b.hex"
