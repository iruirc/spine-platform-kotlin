### TEST

- **The test step** — mandatory, for each module of the regression set. Every test the Write stage added, which lives in the changed modules, (named per phase in `Plan.md`, landed in that phase's commit) must pass on the first run.
<!-- include: flaky-rule -->
- **The build step** — implicit (the test step builds first).
