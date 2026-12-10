#!/usr/bin/env bats
# A green `test-foundation.sh all` records the tree it verified in `spine-verified-trees` under the
# repository's common git directory. Each test builds a small repository with a copy of the script
# and a fake `bats` first on PATH: it saves its arguments without the report options, runs
# $FAKE_BATS_SIDE if set and exits
# with ${FAKE_BATS_RC:-0}. The repository path holds a space, so unquoted paths show.

bats_require_minimum_version 1.5.0

setup() {
  unset SPINE_TEST_JOBS SPINE_TOOLKIT_CORE
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
  R="$BATS_TEST_TMPDIR/my repo"
  S="$R/.git/spine-verified-trees"
  mkdir -p "$R/scripts/lib" "$R/tests/foundation/lib" "$BATS_TEST_TMPDIR/bin"
  cp "$ROOT/scripts/test-foundation.sh" "$R/scripts/test-foundation.sh"
  cp "$ROOT/scripts/lib/dev-conf.sh" "$R/scripts/lib/dev-conf.sh"
  printf '# names nothing\n' >"$R/tests/foundation/lib/a.test.bats"
  mkdir -p "$R/tests/fixtures/fixture-driver/.claude-plugin"
  echo '{}' >"$R/tests/fixtures/fixture-driver/.claude-plugin/plugin.json"
  printf '# tests/fixtures/fixture-driver/.claude-plugin/plugin.json\n' >"$R/tests/foundation/lib/driver.test.bats"
  printf '# .claude-plugin/plugin.json\n' >"$R/tests/foundation/lib/manifest.test.bats"
  printf '# names no path\n' >"$R/tests/foundation/lib/other.test.bats"
  printf '# reads SPINE_TOOLKIT_CORE\n' >"$R/tests/foundation/lib/toolkit.test.bats"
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
  PATH="$BATS_TEST_TMPDIR/bin:$PATH"
  git -C "$R" init -q -b main
  git -C "$R" add -A
  git -C "$R" -c user.name=t -c user.email=t@t commit -qm base
}

# The test files of lib/ as the runner passes them to bats: a whole directory is expanded, in C order.
lib_files() { printf '%s\n' "$R"/tests/foundation/lib/*.bats | LC_ALL=C sort; }

@test "a green all records the tree it ran on" {
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ "$(tail -1 "$S")" = "$(git -C "$R" rev-parse 'HEAD^{tree}')" ]
}

@test "a red all records nothing and keeps the bats exit code" {
  FAKE_BATS_RC=3 run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 3 ]
  [ ! -e "$S" ]
}

@test "a dirty tree is recorded as the tree its commit will have" {
  echo more >>"$R/tests/foundation/lib/a.test.bats"
  echo new >"$R/untracked.txt"
  run "$R/scripts/test-foundation.sh" all
  git -C "$R" add -A
  git -C "$R" -c user.name=t -c user.email=t@t commit -qm c
  [ "$(tail -1 "$S")" = "$(git -C "$R" rev-parse 'HEAD^{tree}')" ]
}

@test "the real index is left as it was" {
  echo new >"$R/untracked.txt"
  before="$(git -C "$R" status --porcelain)"
  run "$R/scripts/test-foundation.sh" all
  [ "$(git -C "$R" status --porcelain)" = "$before" ]
}

@test "a run in a worktree records in the main repository's .git" {
  git -C "$R" worktree add -q "$BATS_TEST_TMPDIR/wt" -b side
  run "$BATS_TEST_TMPDIR/wt/scripts/test-foundation.sh" all
  [ "$(tail -1 "$S")" = "$(git -C "$BATS_TEST_TMPDIR/wt" rev-parse 'HEAD^{tree}')" ]
}

@test "a tree that changed during the run is not recorded" {
  FAKE_BATS_SIDE="echo x >'$R/late.txt'" run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ ! -e "$S" ]
}

@test "unit and changed record nothing" {
  run "$R/scripts/test-foundation.sh" unit
  TEST_BASE=main run "$R/scripts/test-foundation.sh" changed
  [ ! -e "$S" ]
}

@test "snippets records nothing" {
  run "$R/scripts/test-foundation.sh" snippets
  [ "$status" -eq 0 ]
  [ ! -e "$S" ]
}

@test "the stamp keeps the last 20 trees" {
  for i in $(seq 1 22); do
    echo "$i" >"$R/n.txt"
    "$R/scripts/test-foundation.sh" all
  done
  [ "$(wc -l <"$S" | tr -d ' ')" -eq 20 ]
  [ "$(sort -u "$S" | wc -l | tr -d ' ')" -eq 20 ]
}

@test "a script outside the repository root records nothing" {
  O="$BATS_TEST_TMPDIR/outer"
  git init -q "$O"
  cp -R "$R" "$O/plugin"
  rm -rf "$O/plugin/.git"
  run "$O/plugin/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ ! -e "$O/.git/spine-verified-trees" ]
}

@test "a stamp that cannot be written leaves the exit code and says so" {
  mkdir "$S"
  run --separate-stderr "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [[ "$stderr" == *"test-foundation: could not record the verified tree"* ]] || false
}

@test "touched runs the tests that name the files, not the whole lib for a fixture" {
  run --separate-stderr "$R/scripts/test-foundation.sh" touched tests/fixtures/fixture-driver/.claude-plugin/plugin.json
  [ "$status" -eq 0 ]
  # the manifest test holds the shorter path only, so it is not chosen; other and lib/ are not either;
  # the test that reads the toolkit checkout is always there
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$R/tests/foundation/lib/driver.test.bats"$'\n'"$R/tests/foundation/lib/toolkit.test.bats" ]
  [[ "$stderr" == *"touched: tests/fixtures/fixture-driver/.claude-plugin/plugin.json -> "* ]] || false
}

@test "touched with a shorter path also runs the tests that hold the longer one" {
  run --separate-stderr "$R/scripts/test-foundation.sh" touched .claude-plugin/plugin.json
  [ "$status" -eq 0 ]
  [ "$(grep -c . "$BATS_TEST_TMPDIR/bats-args")" -eq 3 ]
  [ "$(grep -c 'driver.test.bats' "$BATS_TEST_TMPDIR/bats-args")" -eq 1 ]
  [ "$(grep -c 'manifest.test.bats' "$BATS_TEST_TMPDIR/bats-args")" -eq 1 ]
}

@test "touched with several files runs each test once" {
  run --separate-stderr "$R/scripts/test-foundation.sh" touched tests/fixtures/fixture-driver/.claude-plugin/plugin.json .claude-plugin/plugin.json
  [ "$status" -eq 0 ]
  [ "$(grep -c . "$BATS_TEST_TMPDIR/bats-args")" -eq 3 ]
  [ "$(grep -c 'driver.test.bats' "$BATS_TEST_TMPDIR/bats-args")" -eq 1 ]
  [ "$(grep -c 'manifest.test.bats' "$BATS_TEST_TMPDIR/bats-args")" -eq 1 ]
  [ "$(grep -c 'toolkit.test.bats' "$BATS_TEST_TMPDIR/bats-args")" -eq 1 ]
}

@test "touched on a file no test names still runs the tests that read the toolkit checkout" {
  run --separate-stderr "$R/scripts/test-foundation.sh" touched docs/nothing.md
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$R/tests/foundation/lib/toolkit.test.bats" ]
  grep -qF -- "touched: docs/nothing.md -> no test names it" <<<"$stderr"
  grep -qF -- "touched: tests that read the spine-toolkit checkout -> toolkit.test.bats" <<<"$stderr"
  [[ "$stderr" != *"touched: no test names these files"* ]] || false
}

@test "touched on files no test names, with no test reading the toolkit, runs nothing and passes" {
  rm "$R/tests/foundation/lib/toolkit.test.bats"
  run --separate-stderr "$R/scripts/test-foundation.sh" touched docs/nothing.md
  [ "$status" -eq 0 ]
  [ ! -e "$BATS_TEST_TMPDIR/bats-args" ]
  grep -qF -- "touched: docs/nothing.md -> no test names it" <<<"$stderr"
  grep -qF -- "touched: no test names these files" <<<"$stderr"
  [[ "$stderr" != *"tests that read the spine-toolkit checkout"* ]] || false
}

@test "touched without files on a clean tree runs nothing and passes" {
  run --separate-stderr "$R/scripts/test-foundation.sh" touched
  [ "$status" -eq 0 ]
  grep -qF -- "touched: nothing differs from HEAD" <<<"$stderr"
  [ ! -e "$BATS_TEST_TMPDIR/bats-args" ]
}

@test "touched keeps the bats exit code and records nothing" {
  FAKE_BATS_RC=1 run "$R/scripts/test-foundation.sh" touched .claude-plugin/plugin.json
  [ "$status" -eq 1 ]
  [ ! -e "$S" ]
  run "$R/scripts/test-foundation.sh" touched .claude-plugin/plugin.json
  [ "$status" -eq 0 ]
  [ ! -e "$S" ]
}

commit() { git -C "$R" add -A; git -C "$R" -c user.name=t -c user.email=t@t commit -qm "${1:-c}"; }
tree() { git -C "$R" rev-parse 'HEAD^{tree}'; }

# docs/guide.md and the one test that names it, committed: a change no rule widens to all of lib/.
guide_pair() {
  mkdir -p "$R/docs"
  echo guide >"$R/docs/guide.md"
  printf '# docs/guide.md\n' >"$R/tests/foundation/lib/guide.test.bats"
  commit pair
}

# A green all on the committed tree, with the fake bats' record of it cleared.
verified_all() {
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  rm -f "$BATS_TEST_TMPDIR/bats-args"
}

@test "verified checks the change since the verified tree and records it via that tree" {
  guide_pair
  verified_all
  a="$(tree)"
  echo more >>"$R/docs/guide.md"
  commit
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$(printf '%s\n' "$R/tests/foundation/lib/guide.test.bats" "$R/tests/foundation/lib/toolkit.test.bats")" ]
  [ "$(tail -1 "$S")" = "$(tree) via $a" ]
}

@test "the difference is taken from the verified tree, not from HEAD" {
  guide_pair
  verified_all
  echo more >>"$R/docs/guide.md"
  commit
  mkdir -p "$R/docs" && echo x >"$R/docs/nothing.md"
  commit
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$(printf '%s\n' "$R/tests/foundation/lib/guide.test.bats" "$R/tests/foundation/lib/toolkit.test.bats")" ]
}

@test "a chain step takes the newest verified tree, a via line included" {
  guide_pair
  verified_all
  echo more >>"$R/docs/guide.md"
  commit
  run "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  b="$(tree)"
  rm -f "$BATS_TEST_TMPDIR/bats-args"
  echo x >"$R/docs/nothing.md"
  commit
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$R/tests/foundation/lib/toolkit.test.bats" ]
  [ "$(tail -1 "$S")" = "$(tree) via $b" ]
}

@test "verified without a verified ancestor refuses and runs nothing" {
  echo more >>"$R/tests/foundation/lib/a.test.bats"
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 2 ]
  grep -qF -- "verified: no tree in the history of HEAD passed a full run; run all" <<<"$stderr"
  [ ! -e "$BATS_TEST_TMPDIR/bats-args" ]
  [ ! -e "$S" ]
}

@test "verified on the verified tree itself runs nothing" {
  verified_all
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  grep -qF -- "verified: nothing differs from the verified tree $(tree)" <<<"$stderr"
  [ ! -e "$BATS_TEST_TMPDIR/bats-args" ]
  [ "$(wc -l <"$S" | tr -d ' ')" -eq 1 ]
}

@test "a red verified keeps the exit code and records nothing" {
  guide_pair
  verified_all
  echo more >>"$R/docs/guide.md"
  FAKE_BATS_RC=3 run "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 3 ]
  [ "$(wc -l <"$S" | tr -d ' ')" -eq 1 ]
}

@test "a tree that changed during verified is not recorded" {
  guide_pair
  verified_all
  echo more >>"$R/docs/guide.md"
  FAKE_BATS_SIDE="echo x >'$R/late.txt'" run "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  [ "$(wc -l <"$S" | tr -d ' ')" -eq 1 ]
}

@test "verified adds the sweeps whose mark names a changed directory" {
  printf '# changed: sweep skills\n' >"$R/tests/foundation/lib/sweep.test.bats"
  commit
  verified_all
  mkdir -p "$R/skills/x" && echo x >"$R/skills/x/SKILL.md"
  commit
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  grep -qxF "$R/tests/foundation/lib/sweep.test.bats" "$BATS_TEST_TMPDIR/bats-args"
}

@test "a file deleted since the verified tree selects the tests that name it" {
  mkdir -p "$R/.claude-plugin" && echo '{}' >"$R/.claude-plugin/plugin.json"
  commit
  verified_all
  git -C "$R" rm -q .claude-plugin/plugin.json
  commit
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  grep -qxF "$R/tests/foundation/lib/manifest.test.bats" "$BATS_TEST_TMPDIR/bats-args"
}

@test "verified outside the repository root refuses" {
  O="$BATS_TEST_TMPDIR/outer"
  git init -q "$O"
  cp -R "$R" "$O/plugin"
  rm -rf "$O/plugin/.git"
  run --separate-stderr "$O/plugin/scripts/test-foundation.sh" verified
  [ "$status" -eq 2 ]
  grep -qF -- "verified: the script is not at the repository top level" <<<"$stderr"
  [ ! -e "$O/.git/spine-verified-trees" ]
  [ ! -e "$BATS_TEST_TMPDIR/bats-args" ]
}

@test "verified runs the tests that read the toolkit checkout with nothing changed beside" {
  verified_all
  mkdir -p "$R/docs" && echo x >"$R/docs/nothing.md"
  commit
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$R/tests/foundation/lib/toolkit.test.bats" ]
  grep -qF -- "verified: tests that read the spine-toolkit checkout -> toolkit.test.bats" <<<"$stderr"
}

@test "verified finds the verified tree in a long history" {
  # 2000 commits: more log than a pipe holds, so git log is still writing when the base is found
  # near the top, and a reader that stops there must not fail the run.
  { printf 'commit refs/heads/main\ncommitter t <t@t> 0 +0000\ndata 0\nfrom %s\n\n' "$(git -C "$R" rev-parse HEAD)"
    for i in $(seq 2 2000); do printf 'commit refs/heads/main\ncommitter t <t@t> 0 +0000\ndata 0\n\n'; done
  } | git -C "$R" fast-import --quiet
  guide_pair
  verified_all
  echo more >>"$R/docs/guide.md"
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$(printf '%s\n' "$R/tests/foundation/lib/guide.test.bats" "$R/tests/foundation/lib/toolkit.test.bats")" ]
}

@test "verified adds the always tests beside the named ones" {
  guide_pair
  printf '#!/usr/bin/env bats\n# changed: always\n' >"$R/tests/foundation/lib/always.test.bats"
  commit always
  verified_all
  a="$(tree)"
  echo more >>"$R/docs/guide.md"
  commit
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$(printf '%s\n' "$R/tests/foundation/lib/always.test.bats" "$R/tests/foundation/lib/guide.test.bats" "$R/tests/foundation/lib/toolkit.test.bats")" ]
  [[ "$stderr" == *"verified: always -> always.test.bats"* ]] || false
  [ "$(tail -1 "$S")" = "$(tree) via $a" ]
}

@test "verified: always adds to the SPINE_TOOLKIT_CORE tests when the change selects nothing" {
  printf '#!/usr/bin/env bats\n# changed: always\n' >"$R/tests/foundation/lib/always.test.bats"
  commit always
  verified_all
  a="$(tree)"
  mkdir -p "$R/docs" && echo x >"$R/docs/nothing.md"
  commit
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$(printf '%s\n' "$R/tests/foundation/lib/always.test.bats" "$R/tests/foundation/lib/toolkit.test.bats")" ]
  [[ "$stderr" == *"verified: tests that read the spine-toolkit checkout -> toolkit.test.bats"* ]] || false
  [[ "$stderr" == *"verified: always -> always.test.bats"* ]] || false
  [ "$(tail -1 "$S")" = "$(tree) via $a" ]
}

@test "verified runs no always test when a change selects the whole lib" {
  guide_pair
  printf '#!/usr/bin/env bats\n# changed: always\n' >"$R/tests/foundation/lib/always.test.bats"
  commit always
  verified_all
  mkdir -p "$R/tests/foundation/fixtures" && echo f >"$R/tests/foundation/fixtures/f.txt"
  commit
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$(lib_files)" ]
  [[ "$stderr" != *"always ->"* ]] || false
}

@test "verified on the verified tree runs no always test" {
  printf '#!/usr/bin/env bats\n# changed: always\n' >"$R/tests/foundation/lib/always.test.bats"
  commit always
  verified_all
  run --separate-stderr "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  [ ! -e "$BATS_TEST_TMPDIR/bats-args" ]
}

# A `parallel` first on PATH, so SPINE_TEST_JOBS finds one.
fake_parallel() {
  printf '#!/bin/sh\nexit 0\n' >"$BATS_TEST_TMPDIR/bin/parallel"
  chmod +x "$BATS_TEST_TMPDIR/bin/parallel"
}

# Hides a real `parallel` without hiding bash, git or bats that live beside it: each PATH directory
# holding one is replaced by a shadow directory with a symlink to everything in it but `parallel`.
hide_parallel() {
  local i=0 d e new="" IFS=:
  for d in $PATH; do
    if [ -x "$d/parallel" ] && [ ! -d "$d/parallel" ]; then
      i=$((i + 1))
      mkdir -p "$BATS_TEST_TMPDIR/shadow-$i"
      for e in "$d"/*; do
        [ "${e##*/}" = parallel ] || ln -s "$e" "$BATS_TEST_TMPDIR/shadow-$i/${e##*/}"
      done
      d="$BATS_TEST_TMPDIR/shadow-$i"
    fi
    new="${new:+$new:}$d"
  done
  PATH="$new"
}

@test "without SPINE_TEST_JOBS no --jobs is passed" {
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ "$(grep -c -- '--jobs' "$BATS_TEST_TMPDIR/bats-args" || true)" -eq 0 ]
}

@test "SPINE_TEST_JOBS=1 passes no --jobs even with parallel on PATH" {
  fake_parallel
  SPINE_TEST_JOBS=1 run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ "$(grep -c -- '--jobs' "$BATS_TEST_TMPDIR/bats-args" || true)" -eq 0 ]
}

@test "an empty SPINE_TEST_JOBS counts as unset" {
  fake_parallel
  SPINE_TEST_JOBS= run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ "$(grep -c -- '--jobs' "$BATS_TEST_TMPDIR/bats-args" || true)" -eq 0 ]
}

# The args hold --jobs, 4, --no-parallelize-within-files in that order, first of all.
jobs_first() {
  [ "$(sed -n 1,3p "$BATS_TEST_TMPDIR/bats-args")" = "$(printf '%s\n' --jobs 4 --no-parallelize-within-files)" ]
  [ "$(sed -n 4p "$BATS_TEST_TMPDIR/bats-args")" != "" ]
}

@test "SPINE_TEST_JOBS=4 with parallel passes --jobs 4 --no-parallelize-within-files to every mode" {
  fake_parallel
  export SPINE_TEST_JOBS=4
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  jobs_first
  run "$R/scripts/test-foundation.sh" unit
  [ "$status" -eq 0 ]
  jobs_first
  run "$R/scripts/test-foundation.sh" touched tests/foundation/lib/a.test.bats
  [ "$status" -eq 0 ]
  jobs_first
  git -C "$R" checkout -q -b work
  echo more >>"$R/tests/foundation/lib/a.test.bats"
  commit
  TEST_BASE=main run "$R/scripts/test-foundation.sh" changed
  [ "$status" -eq 0 ]
  jobs_first
  verified_all
  echo more >>"$R/tests/foundation/lib/a.test.bats"
  commit
  run "$R/scripts/test-foundation.sh" verified
  [ "$status" -eq 0 ]
  jobs_first
}

@test "snippets passes no --jobs: Gradle stays sequential" {
  fake_parallel
  SPINE_TEST_JOBS=4 run "$R/scripts/test-foundation.sh" snippets
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-args")" = "$R/tests/foundation/snippets" ]
}

@test "SPINE_TEST_JOBS=4 without parallel warns and runs files one at a time" {
  hide_parallel
  [ -z "$(command -v parallel || true)" ]
  SPINE_TEST_JOBS=4 run --separate-stderr "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ "$stderr" = "test-foundation: jobs=4 (from SPINE_TEST_JOBS), but GNU parallel is not on PATH; running files one at a time" ]
  [ "$(grep -c -- '--jobs' "$BATS_TEST_TMPDIR/bats-args" || true)" -eq 0 ]
}

@test "a bad SPINE_TEST_JOBS exits 2 and runs nothing" {
  local v
  for v in 0 abc -3 4x ' 4'; do
    SPINE_TEST_JOBS="$v" run --separate-stderr "$R/scripts/test-foundation.sh" all
    [ "$status" -eq 2 ]
    [ "$stderr" = "test-foundation: jobs must be a whole number of 1 or more, got '$v' (from SPINE_TEST_JOBS)" ]
    [ ! -e "$BATS_TEST_TMPDIR/bats-args" ]
    SPINE_TEST_JOBS="$v" run --separate-stderr "$R/scripts/test-foundation.sh" changed --list
    [ "$status" -eq 2 ]
    [ "$stderr" = "test-foundation: jobs must be a whole number of 1 or more, got '$v' (from SPINE_TEST_JOBS)" ]
    [ ! -e "$BATS_TEST_TMPDIR/bats-args" ]
  done
}

# The settings files sit in the test repository's root, never in the real one.
conf() {
  printf '%s\n' "${@:2}" >"$R/$1"
}

jobs_args_of() {
  [ "$(sed -n 1,3p "$BATS_TEST_TMPDIR/bats-args")" = "$(printf '%s\n' --jobs "$1" --no-parallelize-within-files)" ]
}

@test "no dev conf files and no env pass no --jobs" {
  fake_parallel
  [ ! -e "$R/dev.conf" ]
  [ ! -e "$R/dev.local.conf" ]
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ "$(grep -c -- '--jobs' "$BATS_TEST_TMPDIR/bats-args" || true)" -eq 0 ]
}

@test "dev.conf with jobs=4 passes --jobs 4" {
  fake_parallel
  conf dev.conf 'jobs=4'
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  jobs_args_of 4
}

@test "dev.local.conf wins over dev.conf" {
  fake_parallel
  conf dev.conf 'jobs=4'
  conf dev.local.conf 'jobs=6'
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  jobs_args_of 6
}

@test "a local file without a jobs line falls through to dev.conf" {
  fake_parallel
  conf dev.conf 'jobs=4'
  conf dev.local.conf '# nothing here' 'other=2'
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  jobs_args_of 4
}

@test "SPINE_TEST_JOBS wins over both files" {
  fake_parallel
  conf dev.conf 'jobs=4'
  conf dev.local.conf 'jobs=6'
  SPINE_TEST_JOBS=3 run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  jobs_args_of 3
}

@test "an empty jobs= in dev.local.conf falls through to dev.conf" {
  fake_parallel
  conf dev.conf 'jobs=4'
  conf dev.local.conf 'jobs='
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  jobs_args_of 4
}

@test "an empty SPINE_TEST_JOBS falls through to the local file" {
  fake_parallel
  conf dev.conf 'jobs=4'
  conf dev.local.conf 'jobs=6'
  SPINE_TEST_JOBS= run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  jobs_args_of 6
}

@test "a settings file takes comments, blank lines, blanks around = and the last jobs line" {
  fake_parallel
  conf dev.conf '# jobs=9' '' '   # jobs=8' 'jobsx=9' '  jobs = 2  ' '	jobs	=	5	' 'Jobs=7' 'unknown=1'
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  jobs_args_of 5
}

@test "a jobsx line alone does not set jobs" {
  fake_parallel
  conf dev.conf 'jobsx=9' 'xjobs=9'
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ "$(grep -c -- '--jobs' "$BATS_TEST_TMPDIR/bats-args" || true)" -eq 0 ]
}

@test "a settings file is read, not executed" {
  fake_parallel
  conf dev.conf 'jobs=4' "touch '$BATS_TEST_TMPDIR/executed'" '$(touch '"'$BATS_TEST_TMPDIR/executed2'"')'
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  jobs_args_of 4
  [ ! -e "$BATS_TEST_TMPDIR/executed" ]
  [ ! -e "$BATS_TEST_TMPDIR/executed2" ]
}

@test "a bad value in the local file exits 2 and names its source" {
  local v
  conf dev.conf 'jobs=4'
  for v in 0 abc -3 4x; do
    conf dev.local.conf "jobs=$v"
    run --separate-stderr "$R/scripts/test-foundation.sh" all
    [ "$status" -eq 2 ]
    [ "$stderr" = "test-foundation: jobs must be a whole number of 1 or more, got '$v' (from local)" ]
    [ ! -e "$BATS_TEST_TMPDIR/bats-args" ]
    run --separate-stderr "$R/scripts/test-foundation.sh" changed --list
    [ "$status" -eq 2 ]
    [ ! -e "$BATS_TEST_TMPDIR/bats-args" ]
  done
}

@test "a bad value in dev.conf exits 2 and names its source" {
  conf dev.conf 'jobs=many'
  run --separate-stderr "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 2 ]
  [ "$stderr" = "test-foundation: jobs must be a whole number of 1 or more, got 'many' (from default)" ]
  [ ! -e "$BATS_TEST_TMPDIR/bats-args" ]
}

@test "jobs=4 from dev.conf without parallel warns and names its source" {
  hide_parallel
  [ -z "$(command -v parallel || true)" ]
  conf dev.conf 'jobs=4'
  run --separate-stderr "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ "$stderr" = "test-foundation: jobs=4 (from default), but GNU parallel is not on PATH; running files one at a time" ]
  [ "$(grep -c -- '--jobs' "$BATS_TEST_TMPDIR/bats-args" || true)" -eq 0 ]
}

@test "a local settings file does not change the tree a green all records" {
  printf '/dev.local.conf\n' >"$R/.gitignore"
  git -C "$R" add -A
  git -C "$R" -c user.name=t -c user.email=t@t commit -qm ignore
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  local without
  without="$(tail -1 "$S")"
  conf dev.local.conf 'jobs=1'
  run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ "$(tail -1 "$S")" = "$without" ]
  [ "$(tail -1 "$S")" = "$(git -C "$R" rev-parse 'HEAD^{tree}')" ]
}

@test "toolkit_core from dev.local.conf reaches bats as SPINE_TOOLKIT_CORE" {
  mkdir -p "$BATS_TEST_TMPDIR/tmp core"
  conf dev.local.conf "toolkit_core=$BATS_TEST_TMPDIR/tmp core"
  FAKE_BATS_SIDE='printf "%s\n" "$SPINE_TOOLKIT_CORE" >"$BATS_TEST_TMPDIR/bats-core"' \
    run "$R/scripts/test-foundation.sh" all
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-core")" = "$BATS_TEST_TMPDIR/tmp core" ]
}

@test "with no toolkit_core bats gets the checkout beside the plugin root" {
  FAKE_BATS_SIDE='printf "%s\n" "$SPINE_TOOLKIT_CORE" >"$BATS_TEST_TMPDIR/bats-core"' \
    run "$R/scripts/test-foundation.sh" unit
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-core")" = "$R/../spine-toolkit" ]
}

@test "SPINE_TOOLKIT_CORE wins over toolkit_core in dev.local.conf" {
  conf dev.local.conf "toolkit_core=/from/file"
  FAKE_BATS_SIDE='printf "%s\n" "$SPINE_TOOLKIT_CORE" >"$BATS_TEST_TMPDIR/bats-core"' \
    SPINE_TOOLKIT_CORE=/from/env run "$R/scripts/test-foundation.sh" unit
  [ "$status" -eq 0 ]
  [ "$(cat "$BATS_TEST_TMPDIR/bats-core")" = "/from/env" ]
}
