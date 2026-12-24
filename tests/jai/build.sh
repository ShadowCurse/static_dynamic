#!/bin/bash
set -e

JAI=${JAI:-jai}
CC=${CC:-gcc}
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../"
BUILD_PATH="../../build/tests/jai"
OBJ_PATH="$BUILD_PATH/obj"

mkdir -p $OBJ_PATH
$CC $CFLAGS -c static_dynamic.c -o $OBJ_PATH/static_dynamic.o
$CC $CFLAGS -DSD_BOUNCE_BINARY='"/sd_no_such_bounce_binary"' -c static_dynamic.c \
  -o $OBJ_PATH/fallback_static_dynamic.o
$CC -fno-stack-protector -c lib.c -o $OBJ_PATH/lib.o

# Even without libc calls Jai code uses `memset`/`memmove`/`memcmp`, so every test needs a shim.
# build <name> <static_dynamic object> [extra objects...]
build() {
  $JAI -quiet build.jai - $PWD/$1.jai $(realpath $OBJ_PATH)
  python3 ../../gen_shim.py -o $OBJ_PATH/$1_shim.c $OBJ_PATH/$1.o ${@:3} -d $2 >/dev/null
  $CC $OBJ_PATH/$1.o ${@:3} $2 $OBJ_PATH/$1_shim.c $CFLAGS -o $BUILD_PATH/$1
  echo "built $1"
}

# Tests that run with the linker loaded normally.
build linker $OBJ_PATH/static_dynamic.o
build constructors_destructors $OBJ_PATH/static_dynamic.o $OBJ_PATH/lib.o
for t in exit std threads panic; do
  build $t $OBJ_PATH/static_dynamic.o
done

# Tests where dynamic linker loading fails because bounce binary does not exist.
build fallback $OBJ_PATH/fallback_static_dynamic.o
