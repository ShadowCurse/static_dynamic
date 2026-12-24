#!/bin/sh
set -e

CC=${CC:-gcc}
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../../"
BUILD_PATH="../../../build/examples/shim/c3"

mkdir -p $BUILD_PATH

# The library is built like any other one, against the system libc.
$CC -c lib.c -o $BUILD_PATH/lib.o

# The app defines the C `main` itself (`--no-entry`), see `app.c3`.
c3c compile-only app.c3 ../../../static_dynamic.c3 --no-entry --single-module=yes \
  --obj-out $BUILD_PATH/obj -o $BUILD_PATH/app.o >/dev/null

# Compile static_dynamic anyway to get symbols from it
$CC $CFLAGS -c static_dynamic.c -o $BUILD_PATH/static_dynamic.o

# Generate the shim for libc calls from app/lib
python3 ../../../gen_shim.py -o static_dynamic_shim.c $BUILD_PATH/app.o $BUILD_PATH/lib.o \
  -d $BUILD_PATH/static_dynamic.o

# Create the final binary. The C3 stdlib reads `stdout`, `stderr` and `environ` from libc and these
# data imports need `--no-relax` to stay in the GOT.
$CC $BUILD_PATH/app.o $BUILD_PATH/lib.o $BUILD_PATH/static_dynamic.o static_dynamic_shim.c \
  $CFLAGS -Wl,--no-relax -o $BUILD_PATH/app
