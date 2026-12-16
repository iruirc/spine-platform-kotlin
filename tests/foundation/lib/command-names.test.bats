#!/usr/bin/env bats
# changed: always
# changed: sweep commands skills
# A skill is already the slash command /spine-platform-kotlin:<name>. A commands/<name>.md beside
# skills/<name>/ takes that name: the Skill tool then loads the command, a one-line pointer, and the
# skill's instructions never reach the agent. The installed plugin hides it, because the agent finds
# skills/<name>/SKILL.md in the plugin cache on its own; under --plugin-dir it does not.

setup() {
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
}

@test "no command carries the name of a skill" {
  [ -d "$ROOT/skills" ] || { echo "no skills/; the scan went vacuous"; return 1; }
  [ -d "$ROOT/commands" ] || return 0
  clashes=""
  for f in "$ROOT"/commands/*.md; do
    [ -e "$f" ] || continue
    n="$(basename "$f" .md)"
    [ ! -d "$ROOT/skills/$n" ] || clashes="$clashes $n"
  done
  [ -z "$clashes" ] || { echo "commands that hide the skill of the same name:$clashes"; return 1; }
}
