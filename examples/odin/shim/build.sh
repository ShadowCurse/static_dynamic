#!/bin/sh
set -e

CC=${CC:-gcc}
# CC=clang
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../../"
BUILD_PATH="../../../build/examples/shim/odin"

mkdir -p $BUILD_PATH

# The app and the library are built like any other ones, against the system libc.
odin build app.odin -file -no-entry-point -build-mode:obj -use-single-module \
  -out:$BUILD_PATH/app.o
$CC -c lib.c -o $BUILD_PATH/lib.o

# Compile static_dynamic anyway to get symbols from it
$CC $CFLAGS -c static_dynamic.c -o $BUILD_PATH/static_dynamic.o

# Generate the shim for libc calls from app/lib
python3 ../../../gen_shim.py -o static_dynamic_shim.c $BUILD_PATH/app.o $BUILD_PATH/lib.o \
  -d $BUILD_PATH/static_dynamic.o

# Create the final binary. Odin reserves the `main` link name, so the app exports `odin_main`.
$CC $BUILD_PATH/app.o $BUILD_PATH/lib.o $BUILD_PATH/static_dynamic.o static_dynamic_shim.c $CFLAGS \
  -o $BUILD_PATH/app -Wl,--defsym=main=odin_main
