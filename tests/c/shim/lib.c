#include <unistd.h>

int* lib_optind(void) {
  return &optind;
}
