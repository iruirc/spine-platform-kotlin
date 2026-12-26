## Return Contract (single message back to the caller)

Return exactly this structure (text, not JSON — orchestrator parses by line prefix):

```
[VALIDATION_STATUS] = PASSED | PASSED_WITH_FLAKES | FAILED | FLAKY
artifact: <relative path to Validation.md>
failed_count: <integer>
errors:
  - <type>: <file:line> — <message truncated to ~200 chars>
  - ...
reproduction_status: fixed | still-reproduces | not-replayed | deferred-manual
flaky_tests:
  - <TestSuite.testName>: <fail_rate, e.g. 2/3>
outside_failures:
  - {repository, module, test, outcome, entry}
known_failures_cleared:
  - <KF-N>
known_inside:
  - {repository, module, test, entry, outcome, message}
rerun_with: {repository, module, how, why}   # only with FAILED; omitted when there is no other way
repeatable: true | false   # only with FAILED
manual_checks_path: <relative path to ManualChecks.md, omitted when none was written>
manual_checks:
  - <one line per case in ManualChecks.md: its title>
