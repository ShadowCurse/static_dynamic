#include "static_dynamic.h"
#include "static_dynamic_shim.h"
#include "lib.h"
#include <stdio.h>
#include <unistd.h>

extern char** environ;

static int constructor_ran;
__attribute__((constructor)) static void constructor(void) { constructor_ran = getpid() != 0; }

static int check(void* libc, const char* object, const char* name, const void* address) {
  void* libc_address = sd_got.dlsym(libc, name);
  int   live         = address == libc_address;
  printf("%-6s %-7s %-4s at %p, libc's is at %p\n", object, name, live ? "live" : "STUB", address,
         libc_address);
  return live;
}

int main(int argc, char** argv) {
  if (!sd_got.success) {
    return 1;
  }
  if (sd_shim_init() != SD_SHIM_ERROR_NONE) {
    return 2;
  }
  sd_run_init(argc, argv);
  if (!constructor_ran) {
    return 4;
  }
  void* libc = sd_got.dlopen("libc.so.6", SD_RTLD_NOW);

  int live = 1;
  live &= check(libc, "main.o", "optind", &optind);
  live &= check(libc, "main.o", "environ", &environ);
  live &= check(libc, "main.o", "stdout", &stdout);
  live &= check(libc, "lib.o", "optind", lib_optind());

  // `getopt` advances libc's `optind`, placeholders stay 0.
  while (getopt(argc, argv, "a") != -1) {}
  printf("after getopt: main.o optind = %d, lib.o optind = %d, libc's optind = %d\n",
         optind, *lib_optind(), *(int*)sd_got.dlsym(libc, "optind"));

  if (!live) {
    return 3;
  }
  return 0;
}
