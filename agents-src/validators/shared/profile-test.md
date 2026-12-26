### TEST

- **The test step** — mandatory, for each module of the regression set. Every test the Write stage added, which lives in the changed modules, (named per phase in `Plan.md`, landed in that phase's commit) must pass on the first run.
- **Flaky detection** — a test the task added: if it fails on the first run but the scope says it should pass, re-run the failing test **up to 3 times**. Record fail rate (e.g. `2/3 runs`). A test that flaps is FLAKY, not FAILED. This is for the tests the task added only: a failing test the task did not add goes by `### Failures outside the task` or `### Known failures inside the task`.
- **The build step** — implicit (the test step builds first).
