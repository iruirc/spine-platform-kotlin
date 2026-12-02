#!/usr/bin/env bats
# changed: sweep skills agents
# The task root is written as the placeholder <Tasks>, which spine-toolkit defines once in its
# task-settings convention. A bare Tasks/ path in a text sends an agent to <project>/Tasks even
# when the project configures another root, so the texts are held to the placeholder.

setup() {
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
}

@test "bare Tasks/ paths are gone from the texts" {
  cd "$ROOT"
  files="$(find agents skills -type f)"
  files="$files"$'\n'"README.md"$'\n'"AGENTS.md"
  run python3 -c '
import re, sys
sys.dont_write_bytecode = True
pat = re.compile(r"(?<![<\w-])Tasks/")
hits = []
for path in sys.stdin.read().split("\n"):
    if not path:
        continue
    try:
        text = open(path, encoding="utf-8").read()
    except (UnicodeDecodeError, OSError):
        continue
    for n, line in enumerate(text.splitlines(), 1):
        if pat.search(line):
            hits.append("%s:%d" % (path, n))
print("\n".join(hits))
sys.exit(1 if hits else 0)
' <<<"$files"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
}
