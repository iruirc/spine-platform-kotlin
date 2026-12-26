- `flaky_tests:` empty list for non-TEST profiles or when no flake was observed. It holds the unstable tests a TEST task added, never a failure outside the task.
- `outside_failures:` one item per row of `## Outside the task`: `outcome` is `known`, `flaky` or `red`, `entry` is the registry's `KF-<N>` or `—`. Empty when there is none. `known_failures_cleared:` the `KF-<N>` of each `permanent` entry whose test passed in an ordinary run of this Validation, empty when there is none.
- `known_inside:` one item per row of `## Known inside the task`: `outcome` is `known`, `ask` or `accepted`, `message` is the text the registry entry quotes. Empty when there is none.
- `rerun_with:` and `repeatable:` come only with FAILED, on the terms of core's "Known failures inside the task"; omit both on any other status.
- `next_recommended_action`:
  - PASSED → `continue` (also when `manual_checks:` is non-empty — the open item travels to Review via `ManualChecks.md`)
  - PASSED_WITH_FLAKES → `continue`
  - FAILED → `ask_user`
  - FLAKY → `ask_user`

The caller (orchestrator) treats your return as authoritative — never embellish a partial run as PASSED.

