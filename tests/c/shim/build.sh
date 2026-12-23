#!/bin/sh
#
# Shim provides function trampolines and data imports for the binaries that link with it.
# Function calls go straight to the trampolines and don't need any special compile/link flags.
# Data imports on the other hand need special flags to remain accessible through the GOT.
# This test compiles the same binary with different compile/link arguments to see what happens if
# anything is configured wrong.
# `LDFLAGS=-fuse-ld=mold` can be used to change the linker since different linkers (lld, mold, wild
# etc) behave differently.
#
set -e

CC=${CC:-gcc}
LDFLAGS=${LDFLAGS:-}
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../../"
BUILD_PATH="../../../build/tests/c/shim"

# The x86_64 assembler marks GOT loads as relaxable (`R_X86_64_REX_GOTPCRELX`) and mold relaxes
# those even with `--no-relax`. `-mrelax-relocations=no` emits plain `R_X86_64_GOTPCREL` instead.
case $(uname -m) in
  x86_64) PIC="-fPIC -Wa,-mrelax-relocations=no" ;;
  *)      PIC="-fPIC" ;;
esac

mkdir -p $BUILD_PATH/obj
$CC $CFLAGS -c static_dynamic.c -o $BUILD_PATH/obj/static_dynamic.o

# build <name> <main.c flags> <lib.c flags> <link flags>
build() {
  obj=$BUILD_PATH/obj/$1
  mkdir -p $obj
  $CC $2 -O2 -c main.c -o $obj/main.o -I../../../
  $CC $3 -O2 -c lib.c -o $obj/lib.o
  python3 ../../../gen_shim.py -o $obj/shim.c $obj/main.o $obj/lib.o -d $BUILD_PATH/obj/static_dynamic.o >/dev/null
  $CC $obj/main.o $obj/lib.o $BUILD_PATH/obj/static_dynamic.o $obj/shim.c $CFLAGS $4 $LDFLAGS -o $BUILD_PATH/$1
  echo "built $1"
}

# Correct: everything live.
build correct          "$PIC" "$PIC" "-Wl,--no-relax"

# Missing `--no-relax`: the linker may turn GOT loads into direct references to the placeholders.
# x86_64: GNU ld and wild do, mold and lld keep plain `R_X86_64_GOTPCREL` loads.
# aarch64: mold and lld do, GNU ld and wild (0.8) never relax GOT loads.
build no_no_relax      "$PIC" "$PIC" ""

# Missing `-fPIC`: the code references the placeholders directly, link flags can't change that.
build no_pic           "-fno-pic" "-fno-pic" "-Wl,--no-relax"

# A static library built without `-fPIC`: main.o is live, lib.o reads the placeholder.
build no_pic_library   "$PIC" "-fno-pic" "-Wl,--no-relax"

if [ "$(uname -m)" = x86_64 ]; then
  # Missing `-Wa,-mrelax-relocations=no`: live with GNU ld, lld and wild, STUB with mold.
  build no_relax_relocations_no "-fPIC" "-fPIC" "-Wl,--no-relax"
fi

# An import which is in no library: `sd_shim_init` reports it and the test replaces it.
$CC $PIC -O2 -c missing.c -o $BUILD_PATH/obj/missing.o -I../../../

python3 ../../../gen_shim.py -o $BUILD_PATH/obj/missing_shim.c $BUILD_PATH/obj/missing.o \
  -d $BUILD_PATH/obj/static_dynamic.o >/dev/null

$CC $BUILD_PATH/obj/missing.o $BUILD_PATH/obj/static_dynamic.o $BUILD_PATH/obj/missing_shim.c $CFLAGS \
  -Wl,--no-relax $LDFLAGS -o $BUILD_PATH/missing
echo "built missing"
