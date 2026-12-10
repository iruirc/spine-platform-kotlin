#!/usr/bin/env bats
# `test-foundation.sh` runs the longest test files first, by the times past runs recorded in
# `spine-test-times` under the repository's common git directory, and records the times of the run
# it did. Each test builds a small repository with a copy of the script and a fake `bats` first on
# PATH: it saves its arguments without the report options, runs $FAKE_BATS_SIDE with $REPORT_DIR
# set to the directory it was given for the report, and exits with ${FAKE_BATS_RC:-0}. The
# repository path holds a space, so unquoted paths show. This file names scripts/test-foundation.sh,
# so `touched` selects the files of the test repository below.

bats_require_minimum_version 1.5.0

setup() {
  unset SPINE_TEST_JOBS SPINE_TOOLKIT_CORE
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
  R="$BATS_TEST_TMPDIR/my repo"
  T="$R/.git/spine-test-times"
  L=tests/foundation/lib
  mkdir -p "$R/scripts/lib" "$R/$L" "$BATS_TEST_TMPDIR/bin"
  cp "$ROOT/scripts/test-foundation.sh" "$R/scripts/test-foundation.sh"
  cp "$ROOT/scripts/lib/dev-conf.sh" "$R/scripts/lib/dev-conf.sh"
  printf '# scripts/test-foundation.sh\n' >"$R/$L/a.test.bats"
  printf '# scripts/test-foundation.sh\n' >"$R/$L/b.test.bats"
  printf '# scripts/test-foundation.sh\n' >"$R/$L/c.test.bats"
  cat >"$BATS_TEST_TMPDIR/bin/bats" <<'FAKE'
#!/usr/bin/env bash
# The report options the runner adds are not part of what the tests compare: -o is saved apart.
args=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --report-formatter) shift 2 ;;
    -o) printf '%s\n' "$2" >"$BATS_TEST_TMPDIR/report-dir"; export REPORT_DIR="$2"; shift 2 ;;
    *) args+=("$1"); shift ;;
  esac
done
printf '%s\n' ${args[@]+"${args[@]}"} >"$BATS_TEST_TMPDIR/bats-args"
if [ -n "${FAKE_BATS_SIDE:-}" ]; then eval "$FAKE_BATS_SIDE"; fi
exit "${FAKE_BATS_RC:-0}"
FAKE
  chmod +x "$BATS_TEST_TMPDIR/bin/bats"
  # `report name=time...` is the side command of the fake bats: it writes a JUnit report into
  # $REPORT_DIR. The names are the short ones: a=1.5 is the suite a.test.bats.
  cat >"$BATS_TEST_TMPDIR/bin/report" <<'REPORT'
#!/usr/bin/env bash
{ echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo '<testsuites time="0">'
  for pair in "$@"; do
    printf '<testsuite name="%s.test.bats" tests="1" failures="0" errors="0" skipped="0" time="%s" timestamp="2026-12-10T00:00:00" hostname="h">\n' "${pair%%=*}" "${pair#*=}"
    printf '    <testcase classname="%s.test.bats" name="t" time="%s">\n    </testcase>\n</testsuite>\n' "${pair%%=*}" "${pair#*=}"
  done
  echo '</testsuites>'; } >"$REPORT_DIR/report.xml"
REPORT
  chmod +x "$BATS_TEST_TMPDIR/bin/report"
  REAL_PATH="$PATH"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  git -C "$R" init -q -b main
  git -C "$R" add -A
  git -C "$R" -c user.name=t -c user.email=t@t commit -qm base
}

# The test files the fake bats got, as short names, in order.
order() { sed -n 's|.*/\(.*\)\.test\.bats$|\1|p' "$BATS_TEST_TMPDIR/bats-args" | tr '\n' ' ' | sed 's/ $//'; }

run_unit() { run --separate-stderr "$R/scripts/test-foundation.sh" "$@"; }

@test "with no times file the files run in alphabetical order" {
  run_unit unit
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$(printf '%s\n' "$R/$L/a.test.bats" "$R/$L/b.test.bats" "$R/$L/c.test.bats")" ]
}

@test "unit passes the files of the directory, not the directory" {
  mkdir "$R/$L/sub"
  printf '# x\n' >"$R/$L/sub/x.test.bats"
  run_unit unit
  [ "$status" -eq 0 ]
  [ "$(order)" = "a b c" ]
  ! grep -qF "sub" "$BATS_TEST_TMPDIR/bats-args"
  ! grep -qxF "$R/$L" "$BATS_TEST_TMPDIR/bats-args"
}

@test "measured files run longest first after the unmeasured ones" {
  printf '1 %s/a.test.bats\n9 %s/c.test.bats\n' "$L" "$L" >"$T"
  run_unit unit
  [ "$status" -eq 0 ]
  [ "$(order)" = "b c a" ]
}

@test "equal times keep alphabetical order" {
  printf '5 %s/c.test.bats\n5 %s/a.test.bats\n' "$L" "$L" >"$T"
  run_unit unit
  [ "$(order)" = "b a c" ]
}

@test "a run records the time of each file it ran" {
  FAKE_BATS_SIDE='report a=1.5 b=2 c=3' run_unit unit
  [ "$status" -eq 0 ]
  [ "$(cat "$T")" = "$(printf '%s\n' "1.5 $L/a.test.bats" "2 $L/b.test.bats" "3 $L/c.test.bats")" ]
}

@test "a new time replaces the old one and other times stay" {
  printf '1 %s/a.test.bats\n9 %s/c.test.bats\n' "$L" "$L" >"$T"
  FAKE_BATS_SIDE='report a=4' run_unit touched "$L/a.test.bats"
  [ "$status" -eq 0 ]
  [ "$(cat "$T")" = "$(printf '%s\n' "4 $L/a.test.bats" "9 $L/c.test.bats")" ]
}

@test "a red run records its times too" {
  FAKE_BATS_RC=1 FAKE_BATS_SIDE='report a=2' run_unit unit
  [ "$status" -eq 1 ]
  [ "$(cat "$T")" = "2 $L/a.test.bats" ]
}

@test "the line of a file that no longer exists is dropped" {
  printf '4 %s/gone.test.bats\n' "$L" >"$T"
  FAKE_BATS_SIDE='report a=1' run_unit unit
  [ "$status" -eq 0 ]
  [ "$(cat "$T")" = "1 $L/a.test.bats" ]
}

@test "a garbled times file is skipped line by line and never fails the run" {
  printf '\nx %s/a.test.bats\n7\n9 %s/c.test.bats\n' "$L" "$L" >"$T"
  FAKE_BATS_SIDE='report a=1' run_unit unit
  [ "$status" -eq 0 ]
  [ "$(order)" = "a b c" ]
  # the run measured only a; the garbled lines are gone, the good line of c stays
  [ "$(cat "$T")" = "$(printf '%s\n' "1 $L/a.test.bats" "9 $L/c.test.bats")" ]
}

@test "no report records nothing and says nothing" {
  run_unit unit
  [ "$status" -eq 0 ]
  [ ! -e "$T" ]
  [[ "$stderr" != *"could not record"* ]] || false
}

@test "a suite name two passed files share records neither" {
  mkdir "$R/tests/foundation/integration"
  printf '# x\n' >"$R/tests/foundation/integration/a.test.bats"
  FAKE_BATS_SIDE='report a=3 b=2' run_unit all
  [ "$status" -eq 0 ]
  [ "$(cat "$T")" = "2 $L/b.test.bats" ]
}

@test "an unwritable times file warns and keeps the exit code" {
  mkdir "$T"
  FAKE_BATS_SIDE='report a=1' run_unit unit
  [ "$status" -eq 0 ]
  [[ "$stderr" == *"test-foundation: could not record test times"* ]] || false
}

@test "jobs=1 still orders and records" {
  printf '1 %s/a.test.bats\n9 %s/c.test.bats\n' "$L" "$L" >"$T"
  SPINE_TEST_JOBS=1 FAKE_BATS_SIDE='report a=4 b=2 c=9' run_unit unit
  [ "$status" -eq 0 ]
  [ "$(order)" = "b c a" ]
  [ "$(cat "$T")" = "$(printf '%s\n' "4 $L/a.test.bats" "2 $L/b.test.bats" "9 $L/c.test.bats")" ]
}

@test "a jobs run orders and records too" {
  printf '#!/bin/sh\nexit 0\n' >"$BATS_TEST_TMPDIR/bin/parallel"
  chmod +x "$BATS_TEST_TMPDIR/bin/parallel"
  printf '1 %s/a.test.bats\n9 %s/c.test.bats\n' "$L" "$L" >"$T"
  SPINE_TEST_JOBS=4 FAKE_BATS_SIDE='report a=4' run_unit unit
  [ "$status" -eq 0 ]
  [ "$(sed -n 1,3p "$BATS_TEST_TMPDIR/bats-args")" = "$(printf '%s\n' --jobs 4 --no-parallelize-within-files)" ]
  [ "$(order)" = "b c a" ]
  [ "$(grep -c "a.test.bats" "$T")" -eq 1 ]
  grep -qx "4 $L/a.test.bats" "$T"
}

@test "the report directory is removed after a run" {
  FAKE_BATS_SIDE='report a=1' run_unit unit
  [ "$status" -eq 0 ]
  [ -n "$(cat "$BATS_TEST_TMPDIR/report-dir")" ]
  [ ! -e "$(cat "$BATS_TEST_TMPDIR/report-dir")" ]
}

@test "the report directory is removed when the run is terminated, and the run dies by the signal" {
  FAKE_BATS_SIDE='kill -TERM "$PPID"; sleep 1' run_unit unit
  # bats reports death by a signal as 128 plus its number
  [ "$status" -eq 143 ]
  [ -n "$(cat "$BATS_TEST_TMPDIR/report-dir")" ]
  [ ! -e "$(cat "$BATS_TEST_TMPDIR/report-dir")" ]
}

@test "the report directory is removed when the run is interrupted, and the run dies by the signal" {
  FAKE_BATS_SIDE='kill -INT "$PPID"; sleep 1' run_unit unit
  [ "$status" -eq 130 ]
  [ -n "$(cat "$BATS_TEST_TMPDIR/report-dir")" ]
  [ ! -e "$(cat "$BATS_TEST_TMPDIR/report-dir")" ]
}

@test "the real bats leaves a report the runner can read: the times file gains a line for a one-test file" {
  printf '@test "t" { true; }\n' >"$R/$L/real.test.bats"
  PATH="$REAL_PATH" run --separate-stderr "$R/scripts/test-foundation.sh" touched "$L/real.test.bats"
  [ "$status" -eq 0 ]
  [[ "$stderr" != *"could not record"* ]] || false
  grep -Eq "^[0-9]+(\.[0-9]+)? $L/real\.test\.bats\$" "$T"
}
