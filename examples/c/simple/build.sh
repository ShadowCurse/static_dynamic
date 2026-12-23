#!/bin/sh
set -e

CC=${CC:-gcc}
# CC=clang
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../../"
BUILD_PATH="../../../build/examples/simple/c"

mkdir -p $BUILD_PATH

$CC app.c $CFLAGS -o $BUILD_PATH/app
