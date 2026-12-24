#!/bin/sh
set -e

JAI=${JAI:-jai}
CC=${CC:-gcc}
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../../"
BUILD_PATH="../../../build/examples/shim/jai"

mkdir -p $BUILD_PATH

# The library is built like any other one, against the system libc.
$CC -c lib.c -o $BUILD_PATH/lib.o

# The app defines the C `main` itself, see `app.jai`.
$JAI -quiet ../build.jai - $PWD/app.jai $(realpath $BUILD_PATH)

# Compile static_dynamic anyway to get symbols from it
$CC $CFLAGS -c static_dynamic.c -o $BUILD_PATH/static_dynamic.o

# Generate the shim for libc calls from app/lib
python3 ../../../gen_shim.py -o static_dynamic_shim.c $BUILD_PATH/app.o $BUILD_PATH/lib.o \
  -d $BUILD_PATH/static_dynamic.o

# Create the final binary
$CC $BUILD_PATH/app.o $BUILD_PATH/lib.o $BUILD_PATH/static_dynamic.o static_dynamic_shim.c $CFLAGS \
  -o $BUILD_PATH/app
