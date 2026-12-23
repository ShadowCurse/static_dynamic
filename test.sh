#!/bin/sh
# Usage:
# ./test.sh              build everything and run it
# ./test.sh --no-build   run what is already built
set -u

if [ "${1:-}" != "--no-build" ]; then
  bash build.sh tests
fi

out=$(mktemp)
trap 'rm -f "$out"' EXIT

# run <binary> <expected exit code> [pattern string the output must contain] [binary args...]
run() {
  name=$(basename "$1")
  bin=$1
  expected=$2
  pattern=${3:-}
  shift 2
  [ $# -eq 0 ] || shift

  if [ ! -x "$bin" ]; then
    echo "FAIL $name: not built"
    return
  fi

  # Some errors can result in infinitely hunging tests, so limit runtime
  timeout 30 "$bin" "$@" >"$out" 2>&1
  got=$?

  error_str=""
  if [ "$got" -eq 124 ]; then
    error_str="timed out"
  elif [ "$got" -ne "$expected" ]; then
    error_str="expected exit $expected, got $got"
  elif [ -n "$pattern" ] && ! grep -q "$pattern" "$out"; then
    error_str="output is missing \"$pattern\""
  fi

  if [ -z "$error_str" ]; then
    echo "ok   $name"
  else
    echo "FAIL $name: $error_str"
    sed 's/^/       | /' "$out"
  fi
  # echo "out:" $(cat $out)
}

echo "############# C tests #############"
# Linker is fine
run build/tests/c/default/linker              0
run build/tests/c/default/tls                 0
run build/tests/c/default/pthread             0
run build/tests/c/default/exit                3 "output must be flushed"
run build/tests/c/default/init                0
# No linker
run build/tests/c/fallback_tls                        0
run build/tests/c/fallback_crash                    139 # SIGSEGV
run build/tests/c/fallback_constructors_destructors   0

echo "############ Zig tests ############"
# Linker is fine
run build/tests/zig/linker                     0
run build/tests/zig/no_fallback_thread_crash 134 "reached unreachable code"
run build/tests/zig/pthread                    0
run build/tests/zig/stack_trace_crash        134 "panic on purpose"
run build/tests/zig/std                        0
run build/tests/zig/std_thread                 0
run build/tests/zig/std_thread_libc_crash    139 # SIGSEGV
run build/tests/zig/exit                       3 "output must be flushed"
run build/tests/zig/constructors_destructors   0
# No linker
run build/tests/zig/fallback                   0
