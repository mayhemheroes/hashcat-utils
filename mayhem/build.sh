#!/usr/bin/env bash
#
# mayhem/build.sh — build the hashcat-utils fuzz target(s).
#
# Target: combipow (`combipow.bin`) — reads an input file line-by-line and emits the "unique
# combinations" of those lines. The interesting attack surface is the file PARSING path (fgets /
# line counting / calloc / strncpy, incl. the `line[length-2]` look-back), so we fuzz the upstream
# `combipow.bin` binary directly over its file argument (@@) — the same code path the historical
# `combipow-bin` Mayhem target exercised.
#
# We build TWO flavors:
#   (a) /mayhem/combipow.bin       — the FUZZ target: project code compiled with $SANITIZER_FLAGS
#                                    (ASan+UBSan, halting) + $DEBUG_FLAGS (DWARF-3). combipow is an
#                                    allocate-and-exit batch tool (it never frees its line buffers),
#                                    so we bake detect_leaks=0 via a weak __asan_default_options
#                                    (mayhem/asan_default_options.c) — LSan-on-exit is not a defect
#                                    for this tool, and Mayhem's runtime ASAN_OPTIONS won't override
#                                    a baked-in weak default.
#   (b) /mayhem/combipow-test.bin  — the functional-oracle binary: project code built with the
#                                    project's NORMAL flags (no sanitizer), used only by mayhem/test.sh.
set -euo pipefail

# clang rejects SOURCE_DATE_EPOCH='' (empty) — it must be unset or a valid integer.
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${CC:=clang}"
: "${MAYHEM_JOBS:=$(nproc)}"
: "${COVERAGE_FLAGS=}"
export SANITIZER_FLAGS DEBUG_FLAGS CC MAYHEM_JOBS COVERAGE_FLAGS

cd "$SRC"

# (a) Fuzz target: instrumented project code + baked detect_leaks=0 default. $DEBUG_FLAGS AFTER
#     $SANITIZER_FLAGS so its -gdwarf-3 wins over any -g the base carries (DWARF must be < 4).
$CC $SANITIZER_FLAGS $DEBUG_FLAGS \
    "$SRC/src/combipow.c" "$SRC/mayhem/asan_default_options.c" \
    -o /mayhem/combipow.bin

# (b) Oracle binary: project's normal build (clean, un-sanitized) so test.sh is an honest functional
#     oracle. $COVERAGE_FLAGS is empty by default (no effect); set it to instrument the oracle build.
# shellcheck disable=SC2086
$CC -O2 $COVERAGE_FLAGS \
    "$SRC/src/combipow.c" \
    -o /mayhem/combipow-test.bin
