#!/bin/sh
set -e

CC=${CC:-gcc}
# CC=clang
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../"

mkdir -p ../../build/examples/c

$CC static_dynamic_test.c $CFLAGS -O3 -o "../../build/examples/c/static_dynamic"
