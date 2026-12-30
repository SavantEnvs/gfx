#!/usr/bin/env bash
#
# mayhem/build.sh — build this repo's fuzz harness(es). EDIT per repo.
#
# Runs inside the commit image (mayhem/Dockerfile) as `mayhem` in /mayhem. The base image
# (ghcr.io/savantenvs/base) already exports the build contract — use these, don't redefine:
#   CC, CXX             stock clang / clang++
#   LIB_FUZZING_ENGINE  -fsanitize=fuzzer   (link into each harness that has a LLVMFuzzer entry)
#   SANITIZER_FLAGS     -fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer
#                       (ASan + UBSan, both set to HALT — so Mayhem catches memory AND UB defects)
#   DEBUG_FLAGS         -g -gdwarf-3   (DWARF debug info — always on for fuzz/standalone builds,
#                       independent of the sanitizer off-switch; DWARF version must be < 4)
#   RUST_DEBUG_FLAGS    -C debuginfo=2 -C force-frame-pointers=yes -C llvm-args=-gdwarf-3
#                       (thread through RUSTFLAGS on every cargo-fuzz build)
#   GO_DEBUG_FLAGS      -gcflags=all=-N -l
#                       (thread through go build / go-fuzz-build so the linked ELF keeps symbols)
#   SRC                 /mayhem (the repo source)
#
# Contract: build EVERYTHING here — one runnable binary per fuzz harness, AND the project's test
# suite (so mayhem/test.sh only has to RUN it, never compile). Keep it ADDITIVE (build upstream as
# upstream documents; don't edit upstream files). IMPORTANT: build the PROJECT ITSELF with
# $SANITIZER_FLAGS and $DEBUG_FLAGS (not just the harness) so the fuzzed code is instrumented
# AND carries DWARF < 4 symbols — otherwise ASan/UBSan only see the harness, not the library
# you're trying to find bugs in, and backtraces won't resolve project source lines. Build the TEST
# suite with the project's NORMAL flags (a clean, independent build) so test.sh stays an honest
# functional oracle and won't false-fail on benign UB. Leave the test binary/runner where test.sh
# expects it.
set -euo pipefail

# clang rejects SOURCE_DATE_EPOCH='' (empty) — it must be unset or a valid integer.
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

# Build knobs come from the ENVIRONMENT (overridable), with sane defaults — no if-statements,
# just parameter-expansion fallbacks. Default sanitizers are the base's ASan+UBSan (halting); override
# per build via the Dockerfile's `--build-arg SANITIZER_FLAGS="..."`.
# NB: SANITIZER_FLAGS uses `=` (no colon) on purpose — `=` only fills when the var is UNSET, so an
# explicit EMPTY value (`--build-arg SANITIZER_FLAGS=`) is honored and builds with NO sanitizers
# (useful when you want the program's natural crash / full backtrace, not an ASan report). The other
# knobs use `:=` (default on empty too). MAYHEM_JOBS sets build parallelism (falls back to nproc).
: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
# DEBUG_FLAGS carries DWARF debug info INDEPENDENTLY of the sanitizer off-switch (so an empty
# SANITIZER_FLAGS still yields DWARF symbols). DWARF MUST be < 4 (Mayhem triage can't read >=4); clang-19's
# plain `-g` emits DWARF-5, so `-gdwarf-3` is explicit. Apply $DEBUG_FLAGS to the fuzz/harness/standalone
# builds (NOT the test/oracle build). Rust/Go carry the same intent via their language flags below.
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${RUST_DEBUG_FLAGS:=-C debuginfo=2 -C force-frame-pointers=yes -C llvm-args=-gdwarf-3}"
: "${GO_DEBUG_FLAGS:=-gcflags=all=-N -l}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${MAYHEM_JOBS:=$(nproc)}"
# COVERAGE_FLAGS: empty by default → no effect on the normal oracle build. Set it via the Dockerfile's
# `--build-arg COVERAGE_FLAGS="-fprofile-instr-generate -fcoverage-mapping"` to instrument the TEST
# build for source-coverage measurement (how much of the project the test suite actually exercises —
# a quality signal for the oracle; complements the anti-reward-hack sabotage check). APPEND it to the
# test build's compile+link flags in step 3 (NOT the fuzz build); after `test.sh` runs, merge with
# `llvm-profdata` and report with `llvm-cov`. Empty value is honored (`=`, not `:=`).
: "${COVERAGE_FLAGS=}"
export SANITIZER_FLAGS DEBUG_FLAGS RUST_DEBUG_FLAGS GO_DEBUG_FLAGS CC CXX LIB_FUZZING_ENGINE MAYHEM_JOBS COVERAGE_FLAGS

cd "$SRC"

# gfx is a Windows-only D3D12 helper library; its untrusted-input surface is the asset importer
# (gfx_scene.cpp: gfxSceneImport -> glTF/GLB via cgltf, OBJ via tinyobjloader, HDR/PNG/... via stb_image,
# EXR via tinyexr, DDS by gfx itself). That file only needs D3D12/Win32 *names*, so we compile it unmodified
# against the stand-in headers in mayhem/shim/ (d3d12.h, dxgi1_6.h, windows.h) next to a Linux logging core.
DEPS=/opt/toolchains/deps
OUT="$SRC/build/mayhem"
TOUT="$SRC/build/mayhem-test"
mkdir -p "$OUT" "$TOUT"

INCS=(-I"$SRC/mayhem/shim" -I"$SRC"
      -I"$DEPS/stb-5c20573/src" -I"$DEPS/cgltf-1.15/src" -I"$DEPS/glm-1.0.3/src"
      -I"$DEPS/tinyobjloader-2.0.0rc13/src" -I"$DEPS/tinyexr-1.0.12/src" -I"$DEPS/tinyexr-1.0.12/src/deps/miniz")
# "__pragma(x)=" : gfx_core.h wraps its macros in MSVC's __pragma(); clang on Linux has no such keyword.
DEFS=(-DGFX_ENABLE_SCENE -DGLM_FORCE_XYZW_ONLY "-D__pragma(x)=")
CXXSTD=(-std=c++20)

# $1 = object dir, $2 = flags (sanitizer+debug for fuzzing, none for the test build)
compile_all() {
  local dir=$1; shift
  local f=("$@")
  $CXX "${f[@]}" "${CXXSTD[@]}" "${DEFS[@]}" "${INCS[@]}" -c "$SRC/gfx_scene.cpp" -o "$dir/gfx_scene.o"
  # GfxHandles::grow() does memcpy(new, handles_ /*nullptr on first use*/, 0): benign in practice, but UBSan's
  # nonnull-attribute halts on the first object any import creates. Relaxed for this one file only.
  $CXX "${f[@]}" -fno-sanitize=nonnull-attribute "${CXXSTD[@]}" "${DEFS[@]}" "${INCS[@]}" -c "$SRC/gfx_internal_types.cpp" -o "$dir/gfx_internal_types.o"
  $CXX "${f[@]}" "${CXXSTD[@]}" "${DEFS[@]}" "${INCS[@]}" -c "$SRC/mayhem/shim/gfx_core_linux.cpp" -o "$dir/gfx_core_linux.o"
  # parsers under test, built from the cached dependency sources with the same flags
  $CXX "${f[@]}" -w -std=c++11 "${INCS[@]}" -c "$DEPS/tinyobjloader-2.0.0rc13/src/tiny_obj_loader.cc" -o "$dir/tiny_obj_loader.o"
  $CXX "${f[@]}" -w -std=c++17 -DTINYEXR_IMPLEMENTATION "${INCS[@]}" -c "$DEPS/tinyexr-1.0.12/src/tinyexr.cc" -o "$dir/tinyexr.o"
  $CC  "${f[@]}" -w -c "$DEPS/tinyexr-1.0.12/src/deps/miniz/miniz.c" -o "$dir/miniz.o"
}
LIBOBJS=(gfx_scene.o gfx_internal_types.o gfx_core_linux.o tiny_obj_loader.o tinyexr.o miniz.o)

# 1) the project, sanitized, DWARF 3
# fuzzer-no-link: SanCov on the project objects too ($LIB_FUZZING_ENGINE only instruments what it links; without this Mayhem sees 0 edges)
FUZZFLAGS=(-O1 $SANITIZER_FLAGS -fsanitize=fuzzer-no-link $DEBUG_FLAGS)
compile_all "$OUT" "${FUZZFLAGS[@]}"
$CXX "${FUZZFLAGS[@]}" -c "$SRC/mayhem/lsan_off.cc" -o "$OUT/lsan_off.o"
$CC  "${FUZZFLAGS[@]}" -c "$STANDALONE_FUZZ_MAIN" -o "$OUT/standalone_main.o"

# 2) one harness per input format (the importer dispatches on the file extension), each linked twice
build_target() {   # name extension
  local name=$1 ext=$2
  $CXX "${FUZZFLAGS[@]}" "${CXXSTD[@]}" "${DEFS[@]}" "${INCS[@]}" "-DGFX_FUZZ_EXT=\"$ext\"" \
       -c "$SRC/mayhem/fuzz_scene_import.cpp" -o "$OUT/$name.o"
  local libs=(); for o in "${LIBOBJS[@]}"; do libs+=("$OUT/$o"); done
  $CXX "${FUZZFLAGS[@]}" $LIB_FUZZING_ENGINE "$OUT/$name.o" "${libs[@]}" "$OUT/lsan_off.o" -o "$SRC/$name"
  $CXX "${FUZZFLAGS[@]}" "$OUT/$name.o" "${libs[@]}" "$OUT/lsan_off.o" "$OUT/standalone_main.o" -o "$SRC/$name-standalone"
}
build_target fuzz_glb  .glb
build_target fuzz_gltf .gltf
build_target fuzz_obj  .obj
build_target fuzz_hdr  .hdr
build_target fuzz_exr  .exr
build_target fuzz_dds  .dds
build_target fuzz_png  .png

# 3) the functional oracle, with NORMAL flags (no sanitizers) in its own object dir
compile_all "$TOUT" -O1 $COVERAGE_FLAGS
tlibs=(); for o in "${LIBOBJS[@]}"; do tlibs+=("$TOUT/$o"); done
$CXX -O1 $COVERAGE_FLAGS "${CXXSTD[@]}" "${DEFS[@]}" "${INCS[@]}" -c "$SRC/mayhem/scene_test.cpp" -o "$TOUT/scene_test.o"
$CXX -O1 $COVERAGE_FLAGS "$TOUT/scene_test.o" "${tlibs[@]}" -o "$TOUT/scene_test"
