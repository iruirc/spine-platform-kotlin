#!/usr/bin/env bats
# changed: always
# The validators are built: scripts/build-agents.sh puts the shared fragments into the sources under
# agents-src/validators/ and writes the files under agents/. These tests run a copy of the script in
# a small repository of its own.

setup() {
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
  R="$BATS_TEST_TMPDIR/repo"; S="$R/agents-src/validators"
  mkdir -p "$R/scripts" "$R/agents" "$S/shared"
  cp "$ROOT/scripts/build-agents.sh" "$R/scripts/"
  printf 'top\n<!-- include: rule\napp: the server\nnote: \n-->\nend\n' >"$S/one.md"
  printf '<!-- include: rule\napp: a: `b`\nnote:  (ui)\n-->\n<!-- include: plain -->\n' >"$S/two.md"
  printf 'Run {{app}}{{note}}, then stop {{app}}.\n' >"$S/shared/rule.md"
  printf 'same\n\n' >"$S/shared/plain.md"
}

@test "the built agents match their sources" {
  run "$ROOT/scripts/build-agents.sh" --check
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
}

B() { run "$R/scripts/build-agents.sh" "$@"; }

# Exit 2 with the text in the output and nothing written, in both modes.
broken() {   # <text>
  B
  [ "$status" -eq 2 ] || { echo "status $status: $output"; return 1; }
  [[ "$output" == *"$1"* ]] || { echo "no '$1' in: $output"; return 1; }
  [ -z "$(ls "$R/agents")" ] || { echo "something was written"; return 1; }
  B --check
  [ "$status" -eq 2 ] || { echo "--check: status $status: $output"; return 1; }
}

@test "a source is built with its fragments, with and without slots" {
  B
  [ "$status" -eq 0 ]
  printf 'top\nRun the server, then stop the server.\nend\n' | cmp - "$R/agents/one.md"
  printf 'Run a: `b` (ui), then stop a: `b`.\nsame\n\n' | cmp - "$R/agents/two.md"
}

@test "only the files that differ are written" {
  B
  echo edit >>"$R/agents/one.md"
  B
  [ "$status" -eq 0 ]
  [ "$output" = $'built agents/one.md\nbuilt 1 of 2' ]
  B
  [ "$output" = "built 0 of 2" ]
}

@test "--check names an edited built file and leaves it alone" {
  B
  B --check
  [ "$status" -eq 0 ]
  [ -z "$output" ]
  echo edit >>"$R/agents/one.md"
  B --check
  [ "$status" -eq 1 ]
  [ "$output" = "agents/one.md: differs from its source — run scripts/build-agents.sh" ]
  [ "$(tail -1 "$R/agents/one.md")" = edit ]
}

@test "--check names a deleted built file and the build restores it" {
  B
  rm "$R/agents/two.md"
  B --check
  [ "$status" -eq 1 ]
  [ "$output" = "agents/two.md: is missing — run scripts/build-agents.sh" ]
  [ ! -e "$R/agents/two.md" ]
  B
  [ -f "$R/agents/two.md" ]
}

@test "a slot value is taken literally" {
  printf '%s\n' '<!-- include: rule' 'app: \1 \n & \\ \g<0>' 'note: ' '-->' >"$S/one.md"
  B
  [ "$status" -eq 0 ]
  [ "$(cat "$R/agents/one.md")" = 'Run \1 \n & \\ \g<0>, then stop \1 \n & \\ \g<0>.' ]
}

@test "an empty value needs no space after the colon, which an editor may strip" {
  printf '<!-- include: rule\napp: x\nnote:\n-->\n' >"$S/one.md"
  B
  [ "$status" -eq 0 ]
  [ "$(cat "$R/agents/one.md")" = "Run x, then stop x." ]
}

@test "the script works on its own repository, wherever it is run from" {
  cd /
  B
  [ "$status" -eq 0 ]
  [ -f "$R/agents/one.md" ]
}

@test "one run names the errors of every source" {
  echo '<!-- include: nope -->' >>"$S/one.md"
  echo '<!-- include: nope -->' >>"$S/two.md"
  broken "one.md: no fragment 'nope'"
  broken "two.md: no fragment 'nope'"
}

@test "no sources is an error" {
  rm "$S"/*.md
  broken "no sources"
}

@test "a slot with no value is an error" {
  printf '<!-- include: rule\nnote: \n-->\n' >"$S/one.md"
  broken "one.md: slot 'app' has no value"
}

@test "a value for no slot is an error" {
  printf '<!-- include: rule\napp: x\nnote: \nextra: x\n-->\n' >"$S/one.md"
  broken "one.md: 'extra' is not a slot of 'rule'"
}

@test "a slot given twice is an error" {
  printf '<!-- include: rule\napp: x\nnote: \napp: y\n-->\n' >"$S/one.md"
  broken "one.md: 'app' is given twice"
}

@test "an include that is not closed is an error" {
  printf '<!-- include: rule\napp: x\nnote: \n' >"$S/one.md"
  broken "one.md: include is not closed"
}

@test "an include not closed before the next one is named, not the lines after it" {
  printf '<!-- include: rule\napp: x\nnote: \n<!-- include: rule\napp: y\nnote: \n-->\n' >"$S/one.md"
  broken "one.md: include is not closed, line 1"
  [ "$(grep -c 'one.md' <<<"$output")" -eq 1 ] || { echo "$output"; return 1; }
}

@test "a misspelled or indented include does not reach the agent as text" {
  for line in '<!--include: plain -->' '  <!-- include: plain -->'; do
    printf '%s\n' "$line" >"$S/one.md"
    broken "one.md: an include is left in the text"
  done
  printf 'top\n' >"$S/one.md"
  echo '  <!-- include: plain -->' >>"$S/shared/rule.md"
  broken "two.md: an include is left in the text"
}

@test "an include that cannot be read is an error" {
  printf '<!-- include rule -->\n' >"$S/one.md"
  broken "one.md: unreadable include"
  printf '<!-- include: Rule -->\n' >"$S/one.md"
  broken "one.md: unreadable include"
  printf '<!-- include: rule\napp x\nnote: \n-->\n' >"$S/one.md"
  broken "one.md: unreadable include"
}

@test "an include inside a fragment is an error" {
  echo '<!-- include: plain -->' >>"$S/shared/rule.md"
  broken "shared/rule.md: include inside a fragment"
}

@test "a fragment no source includes is an error" {
  echo x >"$S/shared/lost.md"
  broken "shared/lost.md: is included nowhere"
}

@test "a slot left in the text is an error" {
  echo 'the {{app}}' >>"$S/one.md"
  broken "one.md: {{ left in the text"
  printf '<!-- include: rule\napp: {{x\nnote: \n-->\n' >"$S/one.md"
  broken "one.md: {{ left in the text"
}

@test "a fragment with no final newline is an error" {
  printf 'same' >"$S/shared/plain.md"
  broken "shared/plain.md: no newline at the end"
}

@test "an unknown argument prints the usage" {
  for args in "--nope" "--check --check"; do
    # shellcheck disable=SC2086
    B $args
    [ "$status" -eq 2 ]
    [ "$output" = "usage: scripts/build-agents.sh [--check]" ]
  done
}

# No test runs scripts/lint-i18n.sh on the repository; this one runs a copy of it in the small one.
@test "lint-i18n takes Russian in a source's description and nowhere else in agents-src" {
  cp "$ROOT/scripts/lint-i18n.sh" "$R/scripts/"
  rm "$S/two.md"   # it has no frontmatter, which the lint asks of every source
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
