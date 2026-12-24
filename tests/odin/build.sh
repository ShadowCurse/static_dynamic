#!/bin/bash
set -e

CC=${CC:-gcc}
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../"
BUILD_PATH="../../build/tests/odin"
OBJ_PATH="$BUILD_PATH/obj"

# Odin reserves the `main` link name, so the tests export `odin_main`.
LINK_FLAGS="$CFLAGS -Wl,--defsym=main=odin_main"

# Without an entry point Odin does not set up its runtime, `sd.init` does it instead.
ODIN_FLAGS="-file -no-entry-point -build-mode:obj -use-single-module"

# Built without libc, so nothing needs to be forwarded and no shim is needed.
NO_CRT_FLAGS="-no-crt -default-to-nil-allocator -no-thread-local"

mkdir -p $OBJ_PATH

$CC $CFLAGS -c static_dynamic.c -o $OBJ_PATH/static_dynamic.o
$CC $CFLAGS -DSD_BOUNCE_BINARY='"/sd_no_such_bounce_binary"' -c static_dynamic.c \
  -o $OBJ_PATH/fallback_static_dynamic.o
$CC -fno-stack-protector -c lib.c -o $OBJ_PATH/lib.o

# build_no_crt <name> [extra objects...]
build_no_crt() {
  odin build $1.odin $ODIN_FLAGS $NO_CRT_FLAGS -out:$OBJ_PATH/$1.o
  $CC $OBJ_PATH/$1.o $OBJ_PATH/static_dynamic.o ${@:2} $LINK_FLAGS -o $BUILD_PATH/$1
  echo "built $1"
}

# build_shim <name> <static_dynamic object>
build_shim() {
  odin build $1.odin $ODIN_FLAGS -out:$OBJ_PATH/$1.o
  python3 ../../gen_shim.py -o $OBJ_PATH/$1_shim.c $OBJ_PATH/$1.o -d $2 >/dev/null
  $CC $OBJ_PATH/$1.o $2 $OBJ_PATH/$1_shim.c $LINK_FLAGS -o $BUILD_PATH/$1
  echo "built $1"
}

# Tests that run with the linker loaded normally.
build_no_crt linker
build_no_crt constructors_destructors $OBJ_PATH/lib.o
for t in exit std threads panic; do
  build_shim $t $OBJ_PATH/static_dynamic.o
done

# Tests where dynamic linker loading fails because bounce binary does not exist. libc is still
# linked through the shim, but can't be used.
build_shim fallback $OBJ_PATH/fallback_static_dynamic.o
