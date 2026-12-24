#!/bin/sh
set -e

JAI=${JAI:-jai}
CC=${CC:-gcc}
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../../"
BUILD_PATH="../../../build/examples/simple/jai"

mkdir -p $BUILD_PATH

# The app defines the C `main` itself, see `app.jai`.
$JAI -quiet ../build.jai - $PWD/app.jai $(realpath $BUILD_PATH)

# Compile static_dynamic anyway to get symbols from it
$CC $CFLAGS -c static_dynamic.c -o $BUILD_PATH/static_dynamic.o

# Generate the shim for `memset`/`memmove`/`memcmp`/`write`, which Jai code calls itself
python3 ../../../gen_shim.py -o static_dynamic_shim.c $BUILD_PATH/app.o -d $BUILD_PATH/static_dynamic.o

# Create the final binary
$CC $BUILD_PATH/app.o $BUILD_PATH/static_dynamic.o static_dynamic_shim.c $CFLAGS -o $BUILD_PATH/app
