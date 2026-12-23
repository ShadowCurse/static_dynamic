#include "static_dynamic.h"
#include "static_dynamic_shim.h"
#include <math.h>
#include <stdio.h>
#include "raylib.h"

int main(int argc, char** argv) {
  if (!sd_got.success) {
    sd_c_tls_init((sd_u64*)(argv - 1));
    return 1;
  }
  if (sd_shim_init() != SD_SHIM_ERROR_NONE) {
    for (unsigned i = 0; i < sd_shim_targets_count; i += 1) {
      if (sd_shim_targets_names[i] && !sd_shim_targets[i]) {
        printf("missing %s symbol\n", sd_shim_targets_names[i]);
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
