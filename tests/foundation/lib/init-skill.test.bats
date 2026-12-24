#!/usr/bin/env bats
# kotlin-init is a skill in both hosts: Claude Code runs the agent of the same name, Codex follows the
# agent's file in the main context, because only the root thread there may ask the user.

setup() {
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
  S="$ROOT/skills/kotlin-init/SKILL.md"
}

section() { awk -v h="## $1" '$0 == h {f = 1; next} /^## / {f = 0} f' "$S"; }

@test "kotlin-init names its agent for each host, and the agent exists" {
  [ -f "$ROOT/agents/kotlin-init.md" ]
  section "In Claude Code" | grep -qF 'subagent_type=spine-platform-kotlin:kotlin-init'
  section "In Codex" | grep -qF '<platform-root>/agents/kotlin-init.md'
}

@test "in Codex kotlin-init stays in the main context and reads the runtime map first" {
  section "In Codex" | grep -qF 'Never hand it to a subagent'
  section "In Codex" | grep -E '^1\. ' | grep -qF 'runtimes/codex-cli.md'
}

@test "Codex may pick kotlin-init for a plain request" {
  y="$ROOT/skills/kotlin-init/agents/openai.yaml"
  [ -f "$y" ]
  ! grep -q 'allow_implicit_invocation: false' "$y"
}

@test "the kotlin-init description is one bilingual line with no trigger phrases" {
  grep -qE '^description: ".* / .*"$' "$S"
  ! grep -q 'Use when' "$S"
}
