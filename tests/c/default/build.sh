#!/bin/sh
set -e

CC=${CC:-gcc}
# CC=clang
CFLAGS="-static -nostartfiles -nodefaultlibs -nostdlib -fno-stack-protector -g -I../../../"

mkdir -p ../../../build/tests/c/default

# Tests that run with the linker loaded normally.
for t in linker tls pthread exit constructors_destructors; do
  $CC "$t.c" $CFLAGS -O3 -o "../../../build/tests/c/default/$t"
  echo "built $t"
done

# Tests where dynamic linker loading fails because bounce binary does not exist
for t in fallback_tls fallback_crash; do
  $CC "$t.c" $CFLAGS -O3 -DSD_BOUNCE_BINARY='"/sd_no_such_bounce_binary"' -o "../../../build/tests/c/default/$t"
  echo "built $t"
done

$CC constructors_destructors.c $CFLAGS -O3 -DSD_BOUNCE_BINARY='"/sd_no_such_bounce_binary"' \
  -o ../../../build/tests/c/default/fallback_constructors_destructors
echo "built fallback_constructors_destructors"
