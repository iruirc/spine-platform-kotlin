#!/usr/bin/env bash
set -euo pipefail

# Builds agents/<name>.md from every agents-src/validators/<name>.md, with core's builder.
#
# The builder and the fragments every platform shares live in spine-toolkit; its
# scripts/build-agents.sh says how a source includes a fragment. The checkout is the one the tests
# read, which dev_toolkit_core in scripts/lib/dev-conf.sh finds.
#
# Usage: scripts/build-agents.sh [--check]
#   (no flag)  write every built file that differs from its source
#   --check    write nothing; list the files that differ or are missing
#
# Exit: 0 in sync (or written), 1 --check found a difference, 2 usage, an error in the sources, or no
# builder in the checkout.

root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=/dev/null
. "$root/scripts/lib/dev-conf.sh"
core="$(dev_toolkit_core)"
[ -x "$core/scripts/build-agents.sh" ] || {
  echo "build-agents: no builder in $core: set toolkit_core in dev.local.conf, or check out spine-toolkit beside this repository" >&2
  exit 2
}
exec "$core/scripts/build-agents.sh" "$root" "$@"
