#!/bin/sh
set -e

CC=${CC:-gcc}
# CC=clang
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../../"
BUILD_PATH="../../../build/examples/raylib/odin"

mkdir -p $BUILD_PATH

# The app is built like any other app using `vendor:raylib`, against the system libc.
odin build app.odin -file -no-entry-point -build-mode:obj -use-single-module \
  -out:$BUILD_PATH/app.o

# Compile static_dynamic anyway to get symbols from it
$CC $CFLAGS -c static_dynamic.c -o $BUILD_PATH/static_dynamic.o

# Generate the shim for libc, libm and raylib calls from the app
python3 ../../../gen_shim.py -o static_dynamic_shim.c $BUILD_PATH/app.o -d $BUILD_PATH/static_dynamic.o \
  -l libraylib.so

# Create the final binary. Odin reserves the `main` link name, so the app exports `odin_main`.
$CC $BUILD_PATH/app.o $BUILD_PATH/static_dynamic.o static_dynamic_shim.c $CFLAGS -o $BUILD_PATH/app \
  -Wl,--defsym=main=odin_main
