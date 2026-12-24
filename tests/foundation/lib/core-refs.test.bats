#!/usr/bin/env bats
# The vendored copy of core's lint, run against this repository's own tree. `scripts/lint-core-refs.sh`
# reads the floor from plugin.json itself when no --ref is given, so the floor is never duplicated here.
# reads SPINE_TOOLKIT_CORE (through dev_toolkit_core)

setup() {
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
  LINT="$ROOT/scripts/lint-core-refs.sh"
  # shellcheck source=/dev/null
  . "$ROOT/scripts/lib/dev-conf.sh"
  CORE="$(dev_toolkit_core)"
  FLOOR="$(python3 -c 'import json,re,sys; d=json.load(open(sys.argv[1]))["dependencies"]; v=[x["version"] for x in d if x["name"]=="spine-toolkit"][0]; print(re.search(r">=\s*(\d+\.\d+\.\d+)", v).group(1))' "$ROOT/.claude-plugin/plugin.json")"
}

@test "this platform's core references resolve at the declared floor" {
  [ -d "$CORE/skills" ] || skip "no spine-toolkit checkout beside this one"
  run "$LINT" "$ROOT" --core "$CORE"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
}
