#!/bin/bash
# Usage:
# ./build.sh          => builds examples and tests
# ./build.sh examples => builds examples
# ./build.sh tests    => builds tests
set -e

build_examples() {
  echo "building C examples"
  pushd ./examples/c
  bash build.sh
  popd

  echo "building Zig examples"
  pushd ./examples/zig
  bash build.sh
  popd

  echo "building Odin examples"
  pushd ./examples/odin
  bash build.sh
  popd

  echo "building C3 examples"
  pushd ./examples/c3
  bash build.sh
  popd

  if [ "$(uname -m)" = x86_64 ]; then
    echo "building Jai examples"
    pushd ./examples/jai
    bash build.sh
    popd
  fi
}

build_tests() {
  echo "building C tests"
  pushd ./tests/c/default
  bash build.sh
  popd

  echo "building C shim tests"
  pushd ./tests/c/shim
  bash build.sh
  popd

  echo "building Zig tests"
  pushd ./tests/zig
  zig build -p ../../build/tests/zig --prefix-exe-dir .
  popd

  echo "building Odin tests"
  pushd ./tests/odin
  bash build.sh
  popd

  echo "building C3 tests"
  pushd ./tests/c3
  bash build.sh
  popd

  if [ "$(uname -m)" = x86_64 ]; then
    echo "building Jai tests"
    pushd ./tests/jai
    bash build.sh
    popd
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
