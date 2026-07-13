#!/usr/bin/env bash
#
# mayhem/test.sh — functional oracle for hashcat-utils combipow.
#
# hashcat-utils ships NO upstream test suite (no `make check`/ctest/unit tests anywhere in the repo),
# so this is an AUTHORED known-answer (behavioral) oracle: it runs the pre-built combipow-test.bin
# (mayhem/build.sh, project's normal flags) on fixed inputs and diffs the FULL stdout against the
# hand-verified expected "unique combinations" output. It asserts OUTPUT, not exit status, so a PATCH
# that neuters combipow to exit(0) (the anti-reward-hack sabotage check) FAILS it. Emits a CTRF summary.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
cd "$SRC"

BIN=/mayhem/combipow-test.bin
[ -x "$BIN" ] || { echo "test.sh: $BIN missing — mayhem/build.sh should have produced it" >&2; exit 2; }

emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

PASS=0; FAIL=0
WORK="$(mktemp -d)"; trap 'rm -rf "$WORK"' EXIT

# check_case <name> <expected-output> <input-content> [combipow-args...]
check_case() {
  local name="$1" expected="$2" input="$3"; shift 3
  local inf="$WORK/in"
  printf '%s' "$input" > "$inf"
  local got
  got="$("$BIN" "$@" "$inf" 2>/dev/null)"
  if [ "$got" = "$expected" ]; then
    echo "  ok   $name"; PASS=$((PASS+1))
  else
    echo "  FAIL $name"; echo "    expected: $(printf '%q' "$expected")"; echo "    got:      $(printf '%q' "$got")"; FAIL=$((FAIL+1))
  fi
}

# Known answers, verified by hand against combipow's "unique combinations" semantics
# (each subset of the input lines, in the tool's bitmask order).
check_case "two-lines"       $'a\nb\nab'                  $'a\nb\n'
check_case "three-lines"     $'a\nb\nab\nc\nac\nbc\nabc'  $'a\nb\nc\n'
check_case "space-separator" $'a\nb\na b'                 $'a\nb\n'      -s
check_case "single-line"     $'x'                         $'x\n'

emit_ctrf "combipow-kat" "$PASS" "$FAIL"
