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
# No linker
run build/tests/c/default/fallback_tls                        0
run build/tests/c/default/fallback_crash                    139 # SIGSEGV
run build/tests/c/default/fallback_constructors_destructors   0

echo "########### C shim tests ###########"
# Exit 0: every object reads libc's data imports, 3: some read placeholders. Expectations are for GNU ld,
# run a test binary to see which objects read placeholders. Tests get `-a` so `getopt` moves `optind`.
run build/tests/c/shim/correct                0 "libc's optind = 2" -a
run build/tests/c/shim/no_pic                 3 "main.o optind  STUB" -a
run build/tests/c/shim/no_pic_library         3 "lib.o  optind  STUB" -a
case $(uname -m) in
  x86_64)
    run build/tests/c/shim/no_no_relax              3 "main.o optind  STUB" -a
    run build/tests/c/shim/no_relax_relocations_no  0 "libc's optind = 2" -a
    ;;
  aarch64)
    # GNU ld never relaxes GOT loads on aarch64.
    run build/tests/c/shim/no_no_relax              0 "libc's optind = 2" -a
    ;;
esac
# An import in no library is reported and can be replaced.
run build/tests/c/shim/missing                0 "replaced missing blah"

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

echo "############ Odin tests ############"
# Linker is fine
run build/tests/odin/linker                     0
run build/tests/odin/constructors_destructors   0
run build/tests/odin/exit                       3 "output must be flushed"
run build/tests/odin/std                        0 "fmt works"
run build/tests/odin/threads                    0
case $(uname -m) in
  x86_64)  run build/tests/odin/panic         132 "panic on purpose" ;; # SIGILL
  aarch64) run build/tests/odin/panic         133 "panic on purpose" ;; # SIGTRAP
esac
# No linker
run build/tests/odin/fallback                   0

echo "############# C3 tests #############"
# Linker is fine
run build/tests/c3/linker                     0
run build/tests/c3/constructors_destructors   0 "finalizer ran"
run build/tests/c3/exit                       3 "output must be flushed"
run build/tests/c3/std                        0 "std works"
run build/tests/c3/threads                    0
case $(uname -m) in
  x86_64)  run build/tests/c3/panic         132 "panic on purpose" ;; # SIGILL
  aarch64) run build/tests/c3/panic         133 "panic on purpose" ;; # SIGTRAP
esac
# No linker
run build/tests/c3/fallback                   0

# Jai does not have aarch64 linux version yet.
if [ "$(uname -m)" = x86_64 ]; then
  echo "############# Jai tests #############"
  # Linker is fine
  run build/tests/jai/linker                     0
  run build/tests/jai/constructors_destructors   0
  run build/tests/jai/exit                       3 "output must be flushed"
  run build/tests/jai/std                        0 "std works"
  run build/tests/jai/threads                    0
  run build/tests/jai/panic                    133 "panic on purpose" # SIGTRAP
  # No linker
  run build/tests/jai/fallback                   0
fi
