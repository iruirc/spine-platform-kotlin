#!/usr/bin/env bats
# changed: always
# The validators are built: scripts/build-agents.sh runs core's builder, which puts the shared
# fragments, core's and this repository's, into the sources under agents-src/validators/ and writes
# the files under agents/. The builder's own tests are core's.
# reads SPINE_TOOLKIT_CORE (through dev_toolkit_core)

setup() {
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
  # shellcheck source=/dev/null
  . "$ROOT/scripts/lib/dev-conf.sh"
  CORE="$(dev_toolkit_core)"
}

@test "the built agents match their sources" {
  [ -d "$CORE/scripts" ] || skip "no spine-toolkit checkout beside this one"
  run "$ROOT/scripts/build-agents.sh" --check
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
}

@test "the wrapper builds its own platform, wherever it is run from" {
  [ -d "$CORE/scripts" ] || skip "no spine-toolkit checkout beside this one"
  cd /
  run "$ROOT/scripts/build-agents.sh" --check
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
}

@test "without a core checkout the wrapper names where it looked" {
  SPINE_TOOLKIT_CORE=/nonexistent run "$ROOT/scripts/build-agents.sh" --check
  [ "$status" -eq 2 ] || { echo "status $status: $output"; return 1; }
  [[ "$output" == *"no builder in /nonexistent"* ]] || { echo "$output"; return 1; }
}

# No test runs scripts/lint-i18n.sh on the repository; this one runs a copy of it in the small one.
@test "lint-i18n takes Russian in a source's description and nowhere else in agents-src" {
  R="$BATS_TEST_TMPDIR/repo"; S="$R/agents-src/validators"
  mkdir -p "$R/scripts" "$S/shared"
  cp "$ROOT/scripts/lint-i18n.sh" "$R/scripts/"
  printf 'same\n\n' >"$S/shared/plain.md"
  ru="$(printf '\320\226')"
  printf -- '---\nname: one\ndescription: |\n  %s\n---\nbody\n' "$ru" >"$S/one.md"
  run "$R/scripts/lint-i18n.sh"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  echo "$ru" >>"$S/one.md"
  run "$R/scripts/lint-i18n.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"agents-src/validators/one.md:7: cyrillic outside frontmatter"* ]] || { echo "$output"; return 1; }
  printf -- '---\nname: one\n---\nbody\n' >"$S/one.md"
  echo "$ru" >>"$S/shared/plain.md"
  run "$R/scripts/lint-i18n.sh"
  [ "$status" -ne 0 ]
  [[ "$output" == *"shared/plain.md:3: cyrillic in non-localized file"* ]] || { echo "$output"; return 1; }
}
