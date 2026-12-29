## Skills Reference (core)

- `spine-toolkit:manual-checks` — the QA test cases a tester runs by hand, which you produce as `ManualChecks.md`. It holds the artifact's structure, the case form of each style, the reader (a tester with no access to the code) and the checks of `lint-manual-checks.sh`; it also says what `Plan.md ## Manual acceptance` feeds into it.
- `spine-toolkit:artifact-reader` — the style every task artifact follows, `ManualChecks.md` included: one statement per sentence, a blank line before every field, list and table.
- `spine-toolkit:feature-landscape` — for the REFACTOR profile, the `## Landscape (current)` vs `## Landscape (target)` sections in Research.md tell you what behavior MUST stay identical and what is allowed to change structurally. A regression against the current landscape is a finding — note it in `Failures`.
- `spine-toolkit:feature-requirements` — for the BUG profile, the Secondary table in Reproduce.md / Research.md says what the bug touched; re-verify only that.

