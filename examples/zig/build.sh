#!/bin/bash
set -e

pushd shim
zig build -p ../../../build/examples/shim/zig --prefix-exe-dir .
popd

pushd simple
zig build -p ../../../build/examples/simple/zig --prefix-exe-dir .
popd

pushd raylib
zig build -p ../../../build/examples/raylib/zig --prefix-exe-dir .
popd
