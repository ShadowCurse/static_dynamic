#!/bin/bash
# Usage:
# ./build.sh          => builds examples and tests
# ./build.sh examples => builds examples
# ./build.sh tests    => builds tests
set -e

LOG_DIR="$(pwd)/build/logs"
mkdir -p "$LOG_DIR"

names=()
pids=()

# run <name> <dir> <command...>
run() {
  local name=$1 dir=$2
  shift 2
  echo "building $name"
  (cd "$dir" && "$@") >"$LOG_DIR/$name.log" 2>&1 &
  names+=("$name")
  pids+=($!)
}

wait_all() {
  local failed=0
  for i in "${!pids[@]}"; do
    if wait "${pids[$i]}"; then
      echo "ok     ${names[$i]}"
    else
      echo "FAILED ${names[$i]}:"
      cat "$LOG_DIR/${names[$i]}.log"
      failed=1
    fi
  done
  return $failed
}

build_examples() {
  run examples_c ./examples/c bash build.sh
  run examples_zig ./examples/zig bash build.sh
  run examples_odin ./examples/odin bash build.sh
  run examples_c3 ./examples/c3 bash build.sh
  if [ "$(uname -m)" = x86_64 ]; then
    run examples_jai ./examples/jai bash build.sh
  fi
}

build_tests() {
  run tests_c ./tests/c/default bash build.sh
  run tests_c_shim ./tests/c/shim bash build.sh
  run tests_zig ./tests/zig zig build -p ../../build/tests/zig --prefix-exe-dir .
  run tests_odin ./tests/odin bash build.sh
  run tests_c3 ./tests/c3 bash build.sh
  if [ "$(uname -m)" = x86_64 ]; then
    run tests_jai ./tests/jai bash build.sh
  fi
}

if [ "$1" == "examples" ]; then
  build_examples
elif [ "$1" == "tests" ]; then
  build_tests
else
  build_examples
  build_tests
fi

wait_all
