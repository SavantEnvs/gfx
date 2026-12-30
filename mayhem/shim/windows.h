// Linux stand-in for <windows.h>: just the few Win32 names that gfx_core.cpp, gfx_scene.cpp and the
// gfx headers mention. gfx itself is Windows/D3D12-only; the fuzzed scene importer needs none of it at run time.
#pragma once
#include <cstdio>
#include <cstring>
#include <cstdint>
#include <strings.h>
typedef void *HWND;
typedef void *HANDLE;
typedef int32_t HRESULT;
typedef uint32_t DWORD;
typedef int BOOL;
static inline void OutputDebugStringA(char const *) {}
static inline int _stricmp(char const *a, char const *b) { return strcasecmp(a, b); }
// Win64 is LLP64: intptr_t is `long long`, and gfx_scene.cpp mixes it with `0ll` in std::max/std::min.
// Reproduce that on LP64 Linux (only this TU's view of the name; all system headers are already included).
#include <cstddef>
#include <algorithm>
#include <map>
#include <set>
#include <vector>
#include <functional>
#include <fstream>
#include <string>
#define intptr_t long long
