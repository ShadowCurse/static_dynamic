#include "static_dynamic.h"
#include "static_dynamic_shim.h"
#include <math.h>
#include <stdio.h>
#include "raylib.h"

static long my_write(long fd, const char* buffer, unsigned long length) {
#if defined(__x86_64__)
  long result;
  asm volatile("syscall"
               : "=a"(result)
               : "a"(1), "D"(fd), "S"(buffer), "d"(length)
               : "rcx", "r11", "memory");
  return result;
#elif defined(__aarch64__)
  register long x8 asm("x8") = 64;
  register long x0 asm("x0") = fd;
  register long x1 asm("x1") = (long)buffer;
  register long x2 asm("x2") = (long)length;
  asm volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2) : "memory");
  return x0;
#endif
}

int main(int argc, char** argv) {
  if (!sd_got.success) {
    sd_c_tls_init((sd_u64*)(argv - 1));
    // No libc to call, so only raw syscalls work here.
    static const char message[] = "error during linker loading, aborting\n";
    my_write(2, message, sizeof(message) - 1);
    return 1;
  }
  if (sd_shim_init() != SD_SHIM_ERROR_NONE) {
    for (unsigned i = 0; i < sd_shim_targets_count; i += 1) {
      if (sd_shim_targets_names[i] && !sd_shim_targets[i]) {
        fprintf(stderr, "missing %s symbol\n", sd_shim_targets_names[i]);
      }
    }
    return 2;
  }
  sd_run_init(argc, argv);

  printf("dynamic libc argc %d\n", argc);
  for (int i = 0; i < argc; i += 1) {
    printf("argv[%d] %s\n", i, argv[i]);
  }

  InitWindow(1280, 720, "test");
  SetTargetFPS(60);

  float   t            = 0.0f;
  float   d            = 1.0f;
  float   left_border  = 10.0f;
  float   right_border = 1260.0f;
  Vector2 p            = {left_border, 200.0f};

  while (!WindowShouldClose()) {
    float dt = GetFrameTime();

    t += dt;
    p.x += d * 200.0f * dt;
    if (right_border < p.x) {
      d  *= -1.0f;
      p.x = right_border;
    }
    if (p.x < left_border) {
      d  *= -1.0f;
      p.x = left_border;
    }
    p.y = sinf(20.0f * t) + 700.0;

    BeginDrawing();
      ClearBackground(BLACK);
      DrawCircleV(p, 10.0f, RED);
      DrawText("static_dynamic demo", 120.0f, 250.0f, 100.0f, RED);
    EndDrawing();
  }
  CloseWindow();
  printf("End of the demo\n");
  sd_run_fini();
  return 0;
}
