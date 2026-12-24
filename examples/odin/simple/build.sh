#!/bin/sh
set -e

CC=${CC:-gcc}
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../../"
BUILD_PATH="../../../build/examples/simple/odin"

mkdir -p $BUILD_PATH

# Nothing from libc is used directly, so the app is built without it. `-no-crt` makes the Odin
# runtime define `memcpy`/`memset`/`memmove` itself and requires the nil allocator and no thread
# locals.
odin build app.odin -file -no-entry-point -build-mode:obj -use-single-module \
  -no-crt -default-to-nil-allocator -no-thread-local -out:$BUILD_PATH/app.o

$CC $CFLAGS -c static_dynamic.c -o $BUILD_PATH/static_dynamic.o

# Odin reserves the `main` link name, so the app exports `odin_main`.
$CC $BUILD_PATH/app.o $BUILD_PATH/static_dynamic.o $CFLAGS -o $BUILD_PATH/app \
  -Wl,--defsym=main=odin_main
