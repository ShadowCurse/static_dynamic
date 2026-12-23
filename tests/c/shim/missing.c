#include "static_dynamic.h"
#include "static_dynamic_shim.h"
#include <stdio.h>
#include <string.h>

extern int blah(int value);

static int replacement(int value) {
  return value + 1;
}

int main(int argc, char** argv) {
  (void)argc;
  (void)argv;
  if (!sd_got.success) {
    return 1;
  }
  if (sd_shim_init() != SD_SHIM_ERROR_MISSING_IMPORTS) {
    return 2;
  }

  unsigned missing_count = 0;
  unsigned missing       = 0;
  for (unsigned i = 0; i < sd_shim_targets_count; i += 1) {
    if (sd_shim_targets_names[i] && !sd_shim_targets[i]) {
      missing_count += 1;
      missing        = i;
    }
  }
  if (missing_count != 1) {
    return 3;
  }
  if (strcmp(sd_shim_targets_names[missing], "blah") != 0) {
    return 4;
  }

  sd_shim_targets[missing] = (void*)replacement;
  if (blah(41) != 42) {
    return 5;
  }
  printf("replaced missing %s\n", sd_shim_targets_names[missing]);
  return 0;
}
