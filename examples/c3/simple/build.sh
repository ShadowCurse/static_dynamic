#!/bin/sh
set -e

CC=${CC:-gcc}
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../../"
BUILD_PATH="../../../build/examples/simple/c3"

mkdir -p $BUILD_PATH

# The app defines the C `main` itself (`--no-entry`), see `app.c3`.
c3c compile-only app.c3 ../../../static_dynamic.c3 --no-entry --single-module=yes --link-libc=no \
  --obj-out $BUILD_PATH/obj -o $BUILD_PATH/app.o >/dev/null

# Compile static_dynamic anyway to get symbols from it
$CC $CFLAGS -c static_dynamic.c -o $BUILD_PATH/static_dynamic.o

# Generate the shim for `memmove`, which the C3 stdlib calls even without libc
python3 ../../../gen_shim.py -o static_dynamic_shim.c $BUILD_PATH/app.o -d $BUILD_PATH/static_dynamic.o

# Create the final binary
$CC $BUILD_PATH/app.o $BUILD_PATH/static_dynamic.o static_dynamic_shim.c $CFLAGS -o $BUILD_PATH/app
