#!/usr/bin/env bash
# Adapted from spine-toolkit scripts/test-foundation.sh sha256:dab056a40e0cbc78f439de103e66cf250d9b598d226b7c19ad32c62c45352897
# Adapted from spine-toolkit's test runner. Plugins share no code; update both or neither.
# Run Foundation bats tests.
# Usage: scripts/test-foundation.sh [unit|all|snippets|changed [--list]|verified|touched [<file>...]]
#   changed  runs the test files that name what the branch touched since its merge base with
#            $TEST_BASE (default main), or on main what is not pushed; uncommitted and untracked
#            files count. A change under a directory also runs the sweeps whose mark names it, the
#            tests with '# changed: sweep <dir>...' in their first 10 lines. A change to a
#            helper or a fixture, or in the spine-toolkit checkout beside this one, runs the whole
#            lib/ directory. A file no test names is reported on stderr and runs nothing. It never
#            selects tests/foundation/snippets: that is Gradle, run with `snippets`. --list prints
#            the selection, one path per line, instead of running it.
#   touched  runs the test files that name any of the given repo-relative files, and nothing else:
#            no sweep or toolkit-beside rule, no diff against a base. A file under skills/ is
#            named by a test that names its skill, as in changed. With no files it takes what the
#            next commit would hold, the files that differ from HEAD, staged, unstaged or
#            untracked; none, and it says so and runs nothing. In both forms a changed
#            tests/foundation/lib/*.bats runs itself, a foundation fixture runs the whole lib/
#            directory, and a helper runs the tests that load it, directly or through another
#            helper; a helper no test loads is reported and runs nothing. It has no --list.
#            Never records the tree.
#            Every lib/ test that mentions SPINE_TOOLKIT_CORE, one that reads the spine-toolkit
#            checkout beside this repository, is added to the selection whatever was touched,
#            because the verified tree does not cover that checkout.
#   verified runs the changed selection for what differs from the verified tree: the newest tree
#            in the history of HEAD that the stamp holds, from all or from verified, to the
#            worktree, untracked files included. The tests that read the spine-toolkit checkout
#            are added whatever changed, as in touched, and a change in that checkout is not
#            looked at. When green and the tree did not change during the run, records
#            '<tree> via <verified tree>' in the stamp, so a tree checked after a full run counts
#            as verified too. With no such tree in the history it says so, runs nothing and exits
#            2; with nothing differing it says so and runs nothing.
#   all      when green and the tree did not change during the run, records the tree it verified
#            in .git/spine-verified-trees (the git common dir), the last 20 trees, newest last.
#            `snippets` and `unit` record nothing.
# A test file with '# changed: always' in its first 10 lines joins the selection of touched (with and
#   without files), changed (--list included) and verified whenever at least one file changed, even
#   when the change selected nothing; with nothing changed nothing runs. A selection that is a whole
#   directory gets nothing added. all and unit are as they were. It adds to the tests that read the
#   spine-toolkit checkout, never replaces them, and sits beside a '# changed: sweep' mark in the
#   same file.
# jobs: how many test files unit, all, changed, touched and verified run at once. It is read
#   through scripts/lib/dev-conf.sh, first source that sets it wins: the env SPINE_TEST_JOBS (a
#   one-run override; empty counts as unset), then dev.local.conf at the plugin root (git ignores
#   it), then dev.conf (committed, jobs=1); with none, 1. A file holds key=value lines; blank lines
#   and lines starting with # are ignored, the last jobs= line counts, an empty jobs= counts as
#   unset, other keys are ignored, and the file is read, never run. 1 runs the files one at a time.
#   N above 1 gives bats --jobs N --no-parallelize-within-files and needs GNU parallel on PATH; with
#   none it says so on stderr and runs one at a time. The script never counts cores. 0, or anything
#   that is not a whole number, is an error: the script exits 2 and runs nothing, changed --list
#   included. `snippets` is Gradle and stays sequential whatever the value.
# toolkit_core: the spine-toolkit checkout the tests read, from dev_toolkit_core in the same reader:
#   the env SPINE_TOOLKIT_CORE, then toolkit_core in dev.local.conf, then dev.conf, a relative path
#   taken from the plugin root; with none, ../spine-toolkit beside it. It is exported to bats as
#   SPINE_TOOLKIT_CORE.
# order and times: every run starts the longest test files first and records how long each took, except
#   `snippets`, which is outside it: it runs plain bats and records nothing. Each
#   bats call gets --report-formatter junit -o <temporary directory>; after the run, green or red, the
#   time of each file it ran goes to spine-test-times in the git common dir, beside spine-verified-trees,
#   one '<seconds> <path from the repository root>' line per file. The time is the sum of the times of
#   the file's tests, as bats reports it: setup_file and teardown_file are not in it. A recorded time
#   replaces the old one, the line of a file that is gone drops, and two passed files with one name
#   record neither (the report names a file by its name only). A file whose name holds characters XML
#   escapes (& < > " ') never gets a time, because the report spells the name differently, and runs
#   among the unmeasured files. Files with no time run first, alphabetically, then the rest from
#   the longest, ties alphabetically. A missing or garbled file, or a line of it, counts as no time and
#   never fails the run; delete the file to reset the order. A directory is run as its *.bats files.
set -euo pipefail

target="${1:-all}"
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
lib="$root/tests/foundation/lib"
. "$root/scripts/lib/dev-conf.sh"
core="$(dev_toolkit_core)"
export SPINE_TOOLKIT_CORE="$core"

if ! command -v bats >/dev/null 2>&1; then
  echo "error: bats-core not on PATH. install: brew install bats-core" >&2
  exit 3
fi

# Prints the extra bats arguments the jobs setting asks for, one per line: nothing, or --jobs, N and
# --no-parallelize-within-files. Returns 2 on a value that is not a whole number of 1 or more.
bats_jobs_args() {
  local v src
  if dev_setting jobs SPINE_TEST_JOBS; then
    v="$DEV_SETTING_VALUE" src="$DEV_SETTING_SOURCE"
  else
    return 0
  fi
  local raw="$v"
  case "$v" in
    ''|*[!0-9]*) v="" ;;
  esac
  if [ -z "$v" ] || [ "$((10#$v))" -lt 1 ]; then
    echo "test-foundation: jobs must be a whole number of 1 or more, got '$raw' (from $src)" >&2
    return 2
  fi
  v="$((10#$v))"
  [ "$v" -gt 1 ] || return 0
  if ! command -v parallel >/dev/null 2>&1; then
    echo "test-foundation: jobs=$v (from $src), but GNU parallel is not on PATH; running files one at a time" >&2
    return 0
  fi
  printf '%s\n' --jobs "$v" --no-parallelize-within-files
}

jobs_args=()
jobs_out="$(bats_jobs_args)" || exit 2
while IFS= read -r a; do [ -z "$a" ] || jobs_args+=("$a"); done <<< "$jobs_out"

# `all` differs from `unit` only when an integration suite exists; core has none
# today, and an `all` hard-coded to lib/ would silently not run one that appears.
suites=("$lib")
[ -d "$root/tests/foundation/integration" ] && suites+=("$root/tests/foundation/integration")

# Prints the files of <repo> that differ from <base> - committed since the merge base, uncommitted
# and untracked. On <base> itself the merge base is HEAD and would hide every local commit, so the
# comparison is with origin/<base>: what has not been pushed. A fresh clone of a branch has
# origin/<base> and no local <base>. Renames are listed as a delete and an add, so the old path of
# a renamed file still selects the tests that name it. quotePath is off so that a path with a
# non-ASCII name comes out as it is, not as an escaped string no test names.
diff_files() {   # <repo> <base>
  local repo="$1" base_ref="$2" base
  if [ "$(git -C "$repo" symbolic-ref --short -q HEAD || true)" = "$base_ref" ] ||
     ! git -C "$repo" rev-parse -q --verify "$base_ref^{commit}" >/dev/null; then
    base_ref="origin/$base_ref"
  fi
  base="$(git -C "$repo" merge-base HEAD "$base_ref")" || {
    echo "error: $repo has no merge base with '$base_ref'; set TEST_BASE" >&2; return 2; }
  { git -C "$repo" -c core.quotePath=false diff --name-only --no-renames "$base"
    git -C "$repo" -c core.quotePath=false ls-files --others --exclude-standard; } | sort -u
}

# The tests that name the skill a file under skills/ belongs to: skills/<name> followed by
# anything but [a-z0-9-], so that task-report does not pick the tests of task-report-x. A test that
# reads "$ROOT/skills/<s>/locales/$l.md" through a variable names the skill, not the file. It looks
# in the given test files, or in lib/ without them.
skill_tests() {   # <file under skills/> [<test file>...]
  local name
  name="${1#skills/}"; name="${name%%/*}"; shift
  name="$(printf '%s' "$name" | sed 's/[][\\.*^$+?(){}|]/\\&/g')"
  [ "$#" -gt 0 ] || set -- "$lib"/*.bats
  grep -lE -- "skills/$name([^a-z0-9-]|\$)" "$@" 2>/dev/null || true
}

# Prints the bats arguments for the changed files, one per line, and why to stderr.
changed_suites() {   # <label> <toolkit>
  local label="$1" toolkit="$2" files core core_files core_tests f picked all=0 selected="" sweeps="" where="here" line top tests
  files="$(cat)"
  # Every suite `all` runs is searched, so an integration suite is not left out once one exists.
  tests=("$lib"/*.bats)
  [ -d "$root/tests/foundation/integration" ] && tests+=("$root/tests/foundation/integration"/*.bats)
  # Tests under lib/ read the spine-toolkit checkout beside this one, so a change there can turn
  # them red with nothing changed here. A directory that is not a git checkout is ignored. With
  # <toolkit> core-tests those tests run whatever changed, as in touched: a verified tree does not
  # cover that checkout.
  core="$(dev_toolkit_core)"
  if [ "$toolkit" = core-tests ]; then
    core_tests="$(grep -lF -- 'SPINE_TOOLKIT_CORE' "$lib"/*.bats 2>/dev/null || true)"
    if [ -n "$core_tests" ]; then
      echo "$label: tests that read the spine-toolkit checkout -> $(printf '%s\n' "$core_tests" | sed 's|.*/||' | tr '\n' ' ' | sed 's/ $//')" >&2
      selected="$selected"$'\n'"$core_tests"
    fi
  elif git -C "$core" rev-parse -q --git-dir >/dev/null 2>&1; then
    where="here or in the toolkit beside"
    core_files="$(diff_files "$core" main)" || exit 2
    if [ -n "$core_files" ]; then
      echo "changed: $(printf '%s\n' "$core_files" | wc -l | tr -d ' ') file(s) in the toolkit beside -> all of tests/foundation/lib" >&2
      all=1
    fi
  fi
  if [ -z "$files" ] && [ "$all" -eq 0 ] && [ -z "$selected" ]; then
    echo "$label: nothing differs from ${TEST_BASE:-main} $where" >&2
    return 0
  fi
  # Each mark is read once, into one "<file><TAB><dirs>" line per sweep.
  for f in "${tests[@]}"; do
    line="$(head -10 "$f" | grep -E '^# changed: sweep([[:blank:]]|$)' | head -1 || true)"
    [ -n "$line" ] || continue
    line="${line//$'\t'/ }"   # a tab would split the record below into three fields
    sweeps="$sweeps"$'\n'"$f"$'\t'"${line#\# changed: sweep}"
  done
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    picked=""
    case "$f" in
      tests/foundation/helpers/*|tests/foundation/fixtures/*)
        echo "$label: $f -> all of tests/foundation/lib" >&2; all=1; continue ;;
      tests/foundation/lib/*.bats|tests/foundation/integration/*.bats)
        if [ -f "$root/$f" ]; then
          echo "$label: $f -> itself" >&2
          selected="$selected"$'\n'"$root/$f"
        else
          echo "$label: $f -> removed, nothing to run" >&2
        fi
        continue ;;
      skills/*) picked="$(skill_tests "$f" "${tests[@]}")" ;;
      *)
        picked="$(grep -lF -- "$f" "${tests[@]}" 2>/dev/null || true)" ;;
    esac
    top="${f%%/*}"
    if [ "$top" != "$f" ]; then
      picked="$picked"$'\n'"$(printf '%s\n' "$sweeps" | awk -F'\t' -v top="$top" \
        'NF == 2 { n = split($2, d, " "); for (i = 1; i <= n; i++) if (d[i] == top) { print $1; break } }')"
    fi
    picked="$(printf '%s\n' "$picked" | sed '/^$/d' | sort -u)"
    if [ -z "$picked" ]; then
      echo "$label: $f -> no test names it" >&2
    else
      echo "$label: $f -> $(printf '%s\n' "$picked" | sed 's|.*/||' | tr '\n' ' ' | sed 's/ $//')" >&2
      selected="$selected"$'\n'"$picked"
    fi
  done <<< "$files"
  if [ "$all" -eq 1 ]; then
    printf '%s\n' "${suites[@]}"
    return 0
  fi
  printf '%s\n' "$selected" | sed '/^$/d' | sort -u
}

# Prints the test files of every suite `all` runs that carry '# changed: always' in their first 10
# lines, one absolute path per line, sorted. The mark is for cheap checks that walk directories, the
# ones no single change selects by name because most edits in what they walk are named in no test,
# the tests themselves included. A file with the mark runs on every change, so an expensive one makes
# every `touched` expensive.
always_tests() {
  local f tests line
  tests=("$lib"/*.bats)
  [ -d "$root/tests/foundation/integration" ] && tests+=("$root/tests/foundation/integration"/*.bats)
  for f in "${tests[@]}"; do
    [ -f "$f" ] || continue
    line="$(head -10 "$f" | grep -E '^# changed: always([[:blank:]]|$)' | head -1 || true)"
    if [ -n "$line" ]; then printf '%s\n' "$f"; fi
  done | sort -u
}

# Reads a selection, bats arguments one per line, from stdin and prints it with the always tests
# added, sorted and without repeats, and says so on stderr as '<label>: always -> <names>'. A
# selection with a directory in it is a whole suite and is printed as it came. The callers pipe
# through it only when some file changed.
with_always() {   # <label>
  local label="$1" sel line extra
  sel="$(cat)"
  while IFS= read -r line; do
    if [ -n "$line" ] && [ -d "$line" ]; then printf '%s\n' "$sel"; return 0; fi
  done <<< "$sel"
  extra="$(always_tests)"
  if [ -z "$extra" ]; then printf '%s\n' "$sel" | sed '/^$/d'; return 0; fi
  echo "$label: always -> $(printf '%s\n' "$extra" | sed 's|.*/||' | tr '\n' ' ' | sed 's/ $//')" >&2
  { printf '%s\n' "$sel"; printf '%s\n' "$extra"; } | sed '/^$/d' | sort -u
}

# Prints the files of the repo that differ from HEAD - what the next commit would hold: staged,
# unstaged and untracked. A file staged and modified again comes out once. A deleted file stays in
# the list, so the tests that name it are selected. quotePath is off, as in diff_files.
head_files() {
  { git -C "$root" -c core.quotePath=false diff --name-only --no-renames HEAD
    git -C "$root" -c core.quotePath=false ls-files --others --exclude-standard; } | sort -u
}

# Prints the lib/*.bats files that load the helper tests/foundation/helpers/<name>.<ext>: the ones
# holding the text helpers/<name> (that is how load and source spell it), and those holding the
# text of a helper that itself holds it, down the chain. Each helper is read once, so a cycle ends.
helper_loaders() {   # <repo-relative helper path>
  local name todo seen h hn
  name="${1##*/}"; name="${name%.*}"
  seen=" $name "; todo="$name"
  while [ -n "$todo" ]; do
    todo="${todo# }"
    name="${todo%% *}"; todo="${todo#"$name"}"; todo="${todo# }"
    [ -n "$name" ] || continue
    grep -lF -- "helpers/$name" "$lib"/*.bats 2>/dev/null || true
    for h in "$root"/tests/foundation/helpers/*; do
      [ -f "$h" ] && grep -qF -- "helpers/$name" "$h" || continue
      hn="${h##*/}"; hn="${hn%.*}"
      case "$seen" in *" $hn "*) continue ;; esac
      seen="$seen$hn "; todo="$todo $hn"
    done
  done | sort -u
}

# Prints the bats arguments for the given files, one per line, and why to stderr. A file is named
# by a test that holds its path as text, a file under skills/ by a test that names its skill
# (skill_tests); a changed lib/*.bats is its own pick, a foundation
# fixture picks the whole lib/ directory, and a helper picks the tests that load it
# (helper_loaders). The selection is sorted and has no repeats.
# Tests that read the spine-toolkit checkout are always in it.
touched_suites() {   # <file>...
  local f picked core_tests selected="" all=0
  for f in "$@"; do
    case "$f" in
      tests/foundation/fixtures/*)
        echo "touched: $f -> all of tests/foundation/lib" >&2; all=1; continue ;;
      tests/foundation/helpers/*)
        picked="$(helper_loaders "$f")"
        if [ -z "$picked" ]; then
          echo "touched: $f -> no test loads it" >&2
        else
          echo "touched: $f -> $(printf '%s\n' "$picked" | sed 's|.*/||' | tr '\n' ' ' | sed 's/ $//')" >&2
          selected="$selected"$'\n'"$picked"
        fi
        continue ;;
      tests/foundation/lib/*.bats)
        if [ -f "$root/$f" ]; then
          echo "touched: $f -> itself" >&2
          selected="$selected"$'\n'"$root/$f"
        else
          echo "touched: $f -> removed, nothing to run" >&2
        fi
        continue ;;
    esac
    case "$f" in
      skills/*) picked="$(skill_tests "$f")" ;;
      *) picked="$(grep -lF -- "$f" "$lib"/*.bats 2>/dev/null || true)" ;;
    esac
    if [ -z "$picked" ]; then
      echo "touched: $f -> no test names it" >&2
    else
      echo "touched: $f -> $(printf '%s\n' "$picked" | sed 's|.*/||' | tr '\n' ' ' | sed 's/ $//')" >&2
      selected="$selected"$'\n'"$picked"
    fi
  done
  if [ "$all" -eq 1 ]; then
    printf '%s\n' "$lib"
    return 0
  fi
  # Tests that read the spine-toolkit checkout beside this one run whatever was touched: the stamp
  # hashes this tree only, and no file of a release names them.
  core_tests="$(grep -lF -- 'SPINE_TOOLKIT_CORE' "$lib"/*.bats 2>/dev/null || true)"
  if [ -n "$core_tests" ]; then
    echo "touched: tests that read the spine-toolkit checkout -> $(printf '%s\n' "$core_tests" | sed 's|.*/||' | tr '\n' ' ' | sed 's/ $//')" >&2
    selected="$selected"$'\n'"$core_tests"
  fi
  printf '%s\n' "$selected" | sed '/^$/d' | sort -u
}

# Prints the tree hash the worktree would commit - tracked, modified and untracked files, as
# `git add -A` sees them - built in a scratch copy of the index so the real one is not touched.
# Exits 1 outside git or when $root is not the repository top level.
worktree_tree() {
  local top idx tmp tree="" rc=0
  top="$(git -C "$root" rev-parse --show-toplevel 2>/dev/null)" || return 1
  [ "$top" = "$(cd -- "$root" && pwd -P)" ] || return 1
  idx="$(git -C "$root" rev-parse --path-format=absolute --git-path index 2>/dev/null)" || return 1
  tmp="$(mktemp)" || return 1
  # An empty file is not an index to git; with no index to copy, let git start a fresh one.
  if [ -f "$idx" ]; then cp "$idx" "$tmp" || rc=1; else rm -f "$tmp"; fi
  if [ "$rc" -eq 0 ]; then
    GIT_INDEX_FILE="$tmp" git -C "$root" add -A >/dev/null 2>&1 &&
      tree="$(GIT_INDEX_FILE="$tmp" git -C "$root" write-tree 2>/dev/null)" || rc=1
  fi
  rm -f "$tmp"
  [ "$rc" -eq 0 ] || return 1
  printf '%s\n' "$tree"
}

# Prints the path of the stamp in the git common dir.
stamp_path() {
  local common
  common="$(git -C "$root" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 1
  printf '%s\n' "$common/spine-verified-trees"
}

# Appends <line> - a tree, or `<tree> via <base>` - to the stamp and keeps the last 20 lines. The
# new content is written beside the stamp and moved over it, so a reader never sees a half-written
# file.
record_green_tree() {   # <line>
  local entry="$1" stamp tmp
  stamp="$(stamp_path)" || return 1
  [ ! -d "$stamp" ] || return 1   # mv would put the new file inside it
  tmp="$(mktemp "$stamp.XXXXXX" 2>/dev/null)" || return 1
  { { [ ! -e "$stamp" ] || tail -n 19 "$stamp"; printf '%s\n' "$entry"; } >"$tmp" 2>/dev/null &&
      mv "$tmp" "$stamp" 2>/dev/null; } || { rm -f "$tmp"; return 1; }
}

# Prints the newest tree in the history of HEAD that is the first field of a stamp line: the tree
# a verified run takes its difference from. Exits 1 when there is none. awk reads the log to its
# end: stopping at the match would leave git log writing to a closed pipe, and its SIGPIPE would
# fail the pipeline under pipefail.
verified_base() {
  local stamp t
  stamp="$(stamp_path)" || return 1
  [ -f "$stamp" ] || return 1
  t="$(git -C "$root" log --format=%T HEAD 2>/dev/null |
    awk 'NR == FNR { seen[$1] = 1; next } !found && ($1 in seen) { print; found = 1 }' "$stamp" -)" || return 1
  [ -n "$t" ] || return 1
  printf '%s\n' "$t"
}

# Prints the files of the worktree that differ from <tree>, untracked ones included, in the form of
# diff_files.
verified_files() {   # <tree>
  { git -C "$root" -c core.quotePath=false diff --name-only --no-renames "$1"
    git -C "$root" -c core.quotePath=false ls-files --others --exclude-standard; } | sort -u
}

# Prints the path of the times file in the git common dir.
times_path() {
  local common
  common="$(git -C "$root" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)" || return 1
  printf '%s\n' "$common/spine-test-times"
}

# Prints the absolute paths of the test files the arguments name: a file as it is, a directory as its
# *.bats files without its subdirectories, as bats takes them. Sorted with LC_ALL=C, without repeats.
expand_files() {   # <path>...
  local p f
  for p in "$@"; do
    if [ -d "$p" ]; then
      for f in "$p"/*.bats; do if [ -f "$f" ]; then printf '%s\n' "$f"; fi; done
    else
      printf '%s\n' "$p"
    fi
  done | LC_ALL=C sort -u
}

# Prints the given files in the order to run them: the ones with no recorded time first, alphabetically,
# then the ones with a time, the longest first and alphabetically among equal times. The times come from
# the times file; a line that is not '<number> <path>' is skipped, and no file means no times.
order_files() {   # <file>...
  [ "$#" -gt 0 ] || return 0
  local T
  { if T="$(times_path)" && [ -f "$T" ]; then awk '{ print "T\t" $0 }' "$T"; fi
    printf 'F\t%s\n' "$@"; } |
    SPINE_ROOT="$root" awk '
      BEGIN { root = ENVIRON["SPINE_ROOT"] }
      index($0, "T\t") == 1 {
        line = substr($0, 3); i = index(line, " ")
        if (i < 2) next
        t = substr(line, 1, i - 1); p = substr(line, i + 1)
        if (t !~ /^[0-9]+(\.[0-9]+)?$/ || p == "") next
        time[root "/" p] = t
        next
      }
      index($0, "F\t") == 1 {
        f = substr($0, 3)
        if (f in time) printf "1\t%s\t%s\n", time[f], f; else printf "0\t0\t%s\n", f
      }' |
    LC_ALL=C sort -t "$(printf '\t')" -k1,1n -k2,2nr -k3 | cut -f3-
}

# Merges the times of a report into the times file. <report.xml> is the JUnit file bats wrote for a run
# of the given files; it names a file by its name only, so a name two given files share is left out.
# The new time replaces the old; the lines of files that are gone, and lines that are not
# '<number> <path>', drop. The new content is written beside the times file and moved over it. Returns 1
# when the file cannot be written; a missing report or one with no usable suite records nothing.
record_times() {   # <report.xml> <file>...
  local report="$1" T new old merged tmp rel line
  shift
  if [ ! -f "$report" ] || [ "$#" -eq 0 ]; then return 0; fi
  new="$({ printf 'F\t%s\n' "$@"; cat "$report"; } | SPINE_ROOT="$root" awk '
    BEGIN { root = ENVIRON["SPINE_ROOT"] "/" }
    index($0, "F\t") == 1 {
      f = substr($0, 3); b = f; sub(/.*\//, "", b); n[b]++; full[b] = f; next
    }
    /^[ \t]*<testsuite[ \t]/ {
      if (!match($0, /[ \t]name="[^"]*"/)) next
      nm = substr($0, RSTART, RLENGTH); sub(/^[ \t]name="/, "", nm); sub(/"$/, "", nm)
      if (!match($0, /[ \t]time="[^"]*"/)) next
      t = substr($0, RSTART, RLENGTH); sub(/^[ \t]time="/, "", t); sub(/"$/, "", t)
      if (t !~ /^[0-9]+(\.[0-9]+)?$/ || n[nm] != 1) next
      if (index(full[nm], root) != 1) next
      printf "%s\t%s\n", t, substr(full[nm], length(root) + 1)
    }')"
  [ -n "$new" ] || return 0
  T="$(times_path)" || return 1
  [ ! -d "$T" ] || return 1   # mv would put the new file inside it
  old=""
  if [ -f "$T" ]; then
    old="$(awk '{
      i = index($0, " ")
      if (i < 2) next
      t = substr($0, 1, i - 1); p = substr($0, i + 1)
      if (t ~ /^[0-9]+(\.[0-9]+)?$/ && p != "") printf "%s\t%s\n", t, p
    }' "$T")"
  fi
  merged="$(printf '%s\n%s\n' "$old" "$new" | awk -F'\t' 'NF == 2 { t[$2] = $1 } END { for (p in t) print t[p] " " p }' |
    LC_ALL=C sort -t ' ' -k2)"
  tmp="$(mktemp "$T.XXXXXX" 2>/dev/null)" || return 1
  {
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      rel="${line#* }"
      if [ -f "$root/$rel" ]; then printf '%s\n' "$line"; fi
    done <<< "$merged"
  } >"$tmp" 2>/dev/null && mv "$tmp" "$T" 2>/dev/null || { rm -f "$tmp"; return 1; }
}

# The report directory of the run in progress, removed on exit. An interrupt or a termination removes it
# too and then raises the same signal again with its handler reset, so the script dies by the signal as
# it would have without the trap, and the shell that started it sees that and not an exit status.
report_dir=""
trap 'rm -rf "$report_dir"' EXIT
trap 'trap - INT; rm -rf "$report_dir"; kill -INT $$' INT
trap 'trap - TERM; rm -rf "$report_dir"; kill -TERM $$' TERM

# Runs bats on the given paths with the jobs arguments, the longest files first (order_files), and
# records the times of the run (record_times) whether it passed or not. Returns the bats exit code; a
# time that could not be recorded is a warning on stderr and changes nothing else.
run_bats() {   # <path>...
  local f rc=0 report="" files=() ordered=() opts=()
  while IFS= read -r f; do [ -z "$f" ] || files+=("$f"); done < <(expand_files "$@")
  while IFS= read -r f; do [ -z "$f" ] || ordered+=("$f"); done < <(order_files ${files[@]+"${files[@]}"})
  report="$(mktemp -d 2>/dev/null)" || report=""
  report_dir="$report"
  [ -z "$report" ] || opts=(--report-formatter junit -o "$report")
  bats ${jobs_args[@]+"${jobs_args[@]}"} ${opts[@]+"${opts[@]}"} ${ordered[@]+"${ordered[@]}"} || rc=$?
  if [ -n "$report" ]; then
    record_times "$report/report.xml" ${ordered[@]+"${ordered[@]}"} ||
      echo "test-foundation: could not record test times" >&2
    rm -rf "$report"
    report_dir=""
  fi
  return "$rc"
}

case "$target" in
  unit) run_bats "$lib" ;;
  all)
    before="$(worktree_tree || true)"
    rc=0
    run_bats "${suites[@]}" || rc=$?
    after="$(worktree_tree || true)"
    if [ "$rc" -eq 0 ] && [ -n "$before" ] && [ "$before" = "$after" ]; then
      record_green_tree "$before" || echo "test-foundation: could not record the verified tree" >&2
    fi
    exit "$rc" ;;
  # Minutes of Gradle, so `all` leaves it out; `snippets` is run on its own and in CI.
  snippets) bats "$root/tests/foundation/snippets" ;;
  changed)
    files="$(diff_files "$root" "${TEST_BASE:-main}")" || exit 2
    list="$(printf '%s\n' "$files" | sed '/^$/d' | changed_suites changed beside)"
    # A change in the spine-toolkit checkout alone selects the whole lib, which has the always
    # tests already; only a change here adds them.
    if [ -n "$files" ]; then list="$(printf '%s\n' "$list" | with_always changed)"; fi
    if [ "${2:-}" = "--list" ]; then
      [ -z "$list" ] || printf '%s\n' "$list"
      exit 0
    fi
    [ -n "$list" ] || exit 0
    chosen=()
    while IFS= read -r s; do chosen+=("$s"); done <<< "$list"
    run_bats "${chosen[@]}" ;;
  touched)
    shift
    if [ "$#" -eq 0 ]; then
      files=()
      while IFS= read -r f; do [ -z "$f" ] || files+=("$f"); done < <(head_files)
      if [ "${#files[@]}" -eq 0 ]; then
        echo "touched: nothing differs from HEAD" >&2
        exit 0
      fi
      set -- "${files[@]}"
    fi
    list="$(touched_suites "$@" | with_always touched)"
    if [ -z "$list" ]; then
      echo "touched: no test names these files" >&2
      exit 0
    fi
    chosen=()
    while IFS= read -r s; do chosen+=("$s"); done <<< "$list"
    run_bats "${chosen[@]}" ;;
  verified)
    before="$(worktree_tree)" || {
      echo "verified: the script is not at the repository top level" >&2; exit 2; }
    base="$(verified_base)" || {
      echo "verified: no tree in the history of HEAD passed a full run; run all" >&2; exit 2; }
    files="$(verified_files "$base")"
    if [ -z "$files" ]; then
      echo "verified: nothing differs from the verified tree $base" >&2
      exit 0
    fi
    list="$(printf '%s\n' "$files" | changed_suites verified core-tests | with_always verified)"
    rc=0
    if [ -n "$list" ]; then
      chosen=()
      while IFS= read -r s; do chosen+=("$s"); done <<< "$list"
      run_bats "${chosen[@]}" || rc=$?
    fi
    after="$(worktree_tree || true)"
    if [ "$rc" -eq 0 ] && [ "$before" = "$after" ]; then
      record_green_tree "$before via $base" || echo "test-foundation: could not record the verified tree" >&2
    fi
    exit "$rc" ;;
  *)    echo "usage: $0 [unit|all|snippets|changed [--list]|verified|touched [<file>...]]" >&2; exit 2 ;;
esac
