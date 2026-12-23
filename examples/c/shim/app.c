#include "static_dynamic.h"
#include "static_dynamic_shim.h"
#include <stdio.h>
#include "lib.h"

int main(int argc, char** argv) {
  if (!sd_got.success) {
    sd_c_tls_init((sd_u64*)(argv - 1));
    return 1;
  }
  if (sd_shim_init() != SD_SHIM_ERROR_NONE) {
    return 2;
  }
  sd_run_init(argc, argv);

  lib_greet("c");
  int* values = lib_range(5);
  if (!values) {
    return 3;
  }
  printf("sum: %d\n", lib_sum(values, 5));
  lib_free(values);

  sd_run_fini();
  return 0;
}
