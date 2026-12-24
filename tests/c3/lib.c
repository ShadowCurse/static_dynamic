int order[3];
int order_count;
int constructor_argc;

static void record(int id) {
  order[order_count] = id;
  order_count += 1;
}

__attribute__((constructor)) static void lib_constructor(int argc, char** argv, char** envp) {
  (void)argv;
  (void)envp;
  constructor_argc = argc;
  record(1);
}

__attribute__((destructor)) static void lib_destructor(void) {
  record(3);
}
