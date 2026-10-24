#include "util.h"

int main(int argc, char** argv) {
  (void)argc;
  (void)argv;

  ASSERT(sd_got.success != 0);

  void* libc = sd_got.dlopen("libc.so.6", SD_RTLD_NOW);
  ASSERT(libc != 0);
  int (*puts)(const char*) = (int (*)(const char*))sd_got.dlsym(libc, "puts");
  ASSERT(puts != 0);

  puts("output must be flushed");
  return 3;
}
