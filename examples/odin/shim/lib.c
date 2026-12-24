// A regular static library which depends on libc. Nothing in here knows about static_dynamic.
#include <stdio.h>
#include <stdlib.h>
#include "lib.h"

void lib_greet(const char* name) {
  printf("lib: hello, %s!\n", name);
}

int* lib_range(int n) {
  int* values = malloc((size_t)n * sizeof(int));
  if (!values) return NULL;
  for (int i = 0; i < n; i += 1) values[i] = i + 1;
  printf("lib: allocated %d ints at %p\n", n, (void*)values);
  return values;
}

int lib_sum(const int* values, int n) {
  int sum = 0;
  for (int i = 0; i < n; i += 1) sum += values[i];
  return sum;
}

void lib_free(int* values) {
  printf("lib: freeing %p\n", (void*)values);
  free(values);
}
