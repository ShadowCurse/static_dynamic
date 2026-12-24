#!/bin/bash
set -e

CC=${CC:-gcc}
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../"
BUILD_PATH="../../build/tests/c3"
OBJ_PATH="$BUILD_PATH/obj"
# The C3 stdlib reads `stdout`, `stderr` and `environ` from libc. These data imports go through GOT loads,
# which `--no-relax` keeps.
LINK_FLAGS="$CFLAGS -Wl,--no-relax"
C3_FLAGS="--no-entry --single-module=yes"

mkdir -p $OBJ_PATH
$CC $CFLAGS -c static_dynamic.c -o $OBJ_PATH/static_dynamic.o
$CC $CFLAGS -DSD_BOUNCE_BINARY='"/sd_no_such_bounce_binary"' -c static_dynamic.c \
  -o $OBJ_PATH/fallback_static_dynamic.o
$CC -fno-stack-protector -c lib.c -o $OBJ_PATH/lib.o

# Even without libc the C3 stdlib calls `memmove`, so every test needs a shim.
# build <name> <static_dynamic object> <c3c flags> [extra objects...]
build() {
  c3c compile-only $1.c3 ../../static_dynamic.c3 $C3_FLAGS $3 --obj-out $OBJ_PATH/c3 \
    -o $OBJ_PATH/$1.o >/dev/null
  python3 ../../gen_shim.py -o $OBJ_PATH/$1_shim.c $OBJ_PATH/$1.o ${@:4} -d $2 >/dev/null
  $CC $OBJ_PATH/$1.o ${@:4} $2 $OBJ_PATH/$1_shim.c $LINK_FLAGS -o $BUILD_PATH/$1
  echo "built $1"
}

# Tests that run with the linker loaded normally.
build linker $OBJ_PATH/static_dynamic.o --link-libc=no
build constructors_destructors $OBJ_PATH/static_dynamic.o "" $OBJ_PATH/lib.o
for t in exit std threads panic; do
  build $t $OBJ_PATH/static_dynamic.o ""
done

# Tests where dynamic linker loading fails because bounce binary does not exist. The shim can't be
# initialized, so the test is built without libc to keep the stdlib from calling it.
build fallback $OBJ_PATH/fallback_static_dynamic.o --link-libc=no
