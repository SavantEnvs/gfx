// Leak detection is off for every target in this fleet (build-time, never at runtime).
extern "C" int __lsan_is_turned_off() { return 1; }
