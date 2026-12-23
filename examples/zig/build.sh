#!/bin/bash
set -e

pushd simple
zig build -p ../../../build/examples/simple/zig --prefix-exe-dir .
popd
