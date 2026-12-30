#!/usr/bin/env bash
#
# mayhem/test.sh — RUN this repo's OWN functional test suite (already built by mayhem/build.sh).
# exit 0 = pass. EDIT per repo. PATCH-grade oracle: after an agent patches the source, the grader
# rebuilds (build.sh) then runs this. DELETE this file if the repo has no meaningful tests.
#
# IMPORTANT:
#  * Must assert BEHAVIOR/OUTPUT, not just exit status. The oracle has to check asserted values /
#    golden-output diffs / known-answer results — so a PATCH that "fixes" a bug by making the program
#    exit(0) (or any no-op) FAILS here. Running inputs and checking only "exit 0 / didn't crash" is
#    NOT a functional test (it's trivially reward-hackable) — use the project's real assertion suite.
#  * Do NOT build here — mayhem/build.sh already compiled the test suite (with the project's normal
#    flags). This script only RUNS the pre-built tests and reports counts. If the test runner is
#    missing, that's a build.sh bug — fail loudly rather than silently rebuilding.
#  * REQUIRED OUTPUT — a CTRF (https://ctrf.io) summary so Mayhem/the PATCH grader reads the counts:
#      - writes a CTRF JSON report to ${CTRF_REPORT:-$SRC/ctrf-report.json}, and
#      - prints a one-line `CTRF {...}` marker to stdout (same JSON, compact).
#    Only `results.summary` (with tests/passed/failed/pending/skipped/other) is required.
#    Use the emit_ctrf helper below; it computes tests = passed+failed+skipped and sets the exit
#    code (0 iff failed==0). Map your framework's output to passed/failed/skipped.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${MAYHEM_JOBS:=$(nproc)}"   # build parallelism; env-overridable, falls back to nproc (use -j"$MAYHEM_JOBS")
cd "$SRC"

# emit_ctrf <tool> <passed> <failed> [skipped] [pending] [other]
# Writes a CTRF report (file + stdout `CTRF {...}` marker) and returns non-zero iff failed>0.
emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

# Runs the importer over the known files in mayhem/test-data/ (OBJ, GLB, glTF with a nameless material, HDR,
# a missing file and an unsupported extension) and diffs what it produced against the golden expected.txt.
runner="$SRC/build/mayhem-test/scene_test"
[ -x "$runner" ] || { echo "missing $runner: mayhem/build.sh did not build it" >&2; emit_ctrf "gfx-import" 0 1 0; exit 1; }
"$runner" "$SRC/mayhem/test-data" > /tmp/gfx_actual.txt 2>/tmp/gfx_stderr.txt
# One test per imported file: its block of lines must match the golden block.
passed=0; failed=0
for f in tri.obj tri.glb tri.gltf px.hdr missing.glb tri.xyz; do
  want=$(awk -v f="$f:" 'index($0,f)==1{p=1;print;next} /^[^ ]/{p=0} p' "$SRC/mayhem/test-data/expected.txt")
  got=$(awk -v f="$f:" 'index($0,f)==1{p=1;print;next} /^[^ ]/{p=0} p' /tmp/gfx_actual.txt)
  if [ -n "$want" ] && [ "$want" = "$got" ]; then passed=$((passed+1)); else failed=$((failed+1)); echo "MISMATCH for $f" >&2; diff <(echo "$want") <(echo "$got") >&2 || true; fi
done
emit_ctrf "gfx-import" "$passed" "$failed" 0
