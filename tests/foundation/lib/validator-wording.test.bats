#!/usr/bin/env bats
# What every Kotlin validator says in the places where it once differed from swift-validator with no
# platform reason for it.

setup() {
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
  V="$ROOT/agents/kotlin-jvm-validator.md $ROOT/agents/kotlin-server-validator.md $ROOT/agents/kotlin-ui-validator.md"
}

has() {   # <text>
  local f
  for f in $V; do grep -qF -- "$1" "$f" || { echo "$(basename "$f") does not say: $1"; return 1; }; done
}

lacks() {   # <text>
  local f
  for f in $V; do ! grep -qF -- "$1" "$f" || { echo "$(basename "$f") still says: $1"; return 1; }; done
}

@test "ManualChecks.md is written in the style of artifact-reader, which the core skills list" {
  has 'decides which cases exist at all. Write in the style of `spine-toolkit:artifact-reader`. The skill' || return 1
  has '- `spine-toolkit:artifact-reader` — the style every task artifact follows, `ManualChecks.md` included:'
}

@test "no validator is sent to a stage file other than Validation.md" {
  lacks 'Your output must be appended/written' || return 1
  lacks 'Keep prose concise' || return 1
  has 'Your output is saved as `Validation.md`'
}

@test "the parameters the orchestrator passes are explained, in one list" {
  local f
  for f in $V; do
    [ "$(sed -n '/^The orchestrator passes:$/,/^$/p' "$f" | grep -oE '^- `[a-z_]+`' | tr -d '\n')" = '- `profile`- `task_path`- `stack`' ] \
      || { echo "$(basename "$f"): no list of profile, task_path and stack"; return 1; }
  done
  has 'absolute path to the task folder'
}

@test "the evidence dir is built from task_path, with the reason" {
  has 'The evidence dir is always built from `task_path`, an absolute path inside the task folder: your working directory is the project root, and `evidence.sh` exits 2 on a path with no `Task.md` above it.' || return 1
  lacks 'has no task folder above it'
}
