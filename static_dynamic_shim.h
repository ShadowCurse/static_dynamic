#ifndef SD_SHIM_H
#define SD_SHIM_H

typedef enum {
  SD_SHIM_ERROR_NONE,
  SD_SHIM_ERROR_MISSING_IMPORTS,
} sd_shim_error;

// Configures shim trampolines. Should be called at the beginning of `main`.
// If it returns `SD_SHIM_ERROR_MISSING_IMPORTS` error you can check what symbols could not be found with:
// ```c
// for (unsigned i = 0; i < sd_shim_targets_count; i += 1) {
//   if (sd_shim_targets_names[i] && !sd_shim_targets[i]) {
//      // handle missing symbol
//   }
// }
// ```
// `sd_shim_targets` holds the function imports first and the data imports after them.
sd_shim_error sd_shim_init(void);
extern const char* const sd_shim_targets_names[];
extern void*             sd_shim_targets[];
extern const unsigned    sd_shim_targets_count;
#endif // SD_SHIM_H
