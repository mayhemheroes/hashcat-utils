/*
 * Weak ASan default options for the combipow fuzz target.
 *
 * combipow is an allocate-and-exit batch tool: it calloc()s its per-line buffers and never frees
 * them before returning, so LeakSanitizer would report a "leak" on every single input and abort the
 * run — noise, not a real defect for this tool. Disable leak detection via the weak
 * __asan_default_options hook baked into the binary (Mayhem's runtime ASAN_OPTIONS does not override
 * a baked-in weak default, per the porting spec). Memory-safety checks (heap/stack overflow,
 * use-after-free) and UBSan stay fully enabled.
 */
__attribute__((weak)) const char *__asan_default_options(void) {
  return "detect_leaks=0";
}
