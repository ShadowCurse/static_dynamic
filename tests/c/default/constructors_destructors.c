#include "util.h"

static sd_u32 order[8];
static sd_u32 order_count;
static int    preinit_argc;
static char** preinit_argv;
static char** preinit_envp;

static void record(sd_u32 id) {
  ASSERT(order_count < 8);
  order[order_count] = id;
  order_count += 1;
}

static void preinit(int argc, char** argv, char** envp) {
  record(1);
  preinit_argc = argc;
  preinit_argv = argv;
  preinit_envp = envp;
}
__attribute__((used, section(".preinit_array"))) static sd_init_fn preinit_entry = preinit;

// Lower priorities run first for constructors and last for destructors.
__attribute__((constructor(200))) static void constructor_a(void) { record(2); }
__attribute__((constructor(300))) static void constructor_b(void) { record(3); }
__attribute__((destructor(200))) static void destructor_a(void) { record(5); }
__attribute__((destructor(300))) static void destructor_b(void) { record(4); }

int main(int argc, char** argv) {
  if (!sd_got.success) {
    ASSERT_EQ(sd_c_tls_init((sd_u64*)(argv - 1)), SD_ERROR_NONE);
  }
  // Nothing else runs them.
  ASSERT_EQ(order_count, 0);

  sd_run_init(argc, argv);
  ASSERT_EQ(order_count, 3);
  ASSERT_EQ(order[0], 1);
  ASSERT_EQ(order[1], 2);
  ASSERT_EQ(order[2], 3);
  ASSERT_EQ(preinit_argc, argc);
  ASSERT_EQ(preinit_argv, argv);
  ASSERT_EQ(preinit_envp, argv + argc + 1);

  sd_run_fini();
  ASSERT_EQ(order_count, 5);
  ASSERT_EQ(order[3], 4);
  ASSERT_EQ(order[4], 5);
  return 0;
}
