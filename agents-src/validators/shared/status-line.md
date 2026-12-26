## Output Structure

### Status line (mandatory, first line)

The **very first line** of `Validation.md` MUST be exactly one of:

```
[VALIDATION_STATUS] = PASSED
[VALIDATION_STATUS] = PASSED_WITH_FLAKES
[VALIDATION_STATUS] = FAILED
[VALIDATION_STATUS] = FLAKY
```

This is a hard contract with the `workflow-*` profiles and the orchestrator. Same rules as for `[REVIEW_STATUS]` on the first line of `Review.md`:

- No content (preface, blank line, code fence, heading) before the status line — byte position 0.
- Exactly one of the four values — no shades like "PASSED with warnings". If a warning is significant enough to mention, it stays in the body; the status is still PASSED.
- The verdict in the body MUST match the status line.

Semantics:

- **PASSED** — every mandatory step {{steps_ran}}, build is clean (warnings tolerated), all tests passed bar the failures outside the task that `### Failures outside the task` gives PASSED and the failures inside it that `### Known failures inside the task` gives `known` or `accepted`, and for BUG profile the reproduction scenario {{bug_outcome}}.
- **PASSED_WITH_FLAKES** — what PASSED says, and at least one failure outside the task, with no registry entry, failed and then passed on its retry (`outcome` `flaky`); every other failure is `known`, or is inside the task and `known` or `accepted`. The failures are named in `## Outside the task` and in `outside_failures`; nothing is hidden. Failures that are all `known` leave PASSED, as core's table gives it.
- **FAILED** — at least one mandatory step did not run, or {{failed_steps}} failed, or a test failed inside the task and `### Known failures inside the task` gives it neither `known` nor `accepted`, or a failure outside the task stayed red on its retry.
- **FLAKY** — TEST-profile only; a test the task added showed non-deterministic results across re-runs. A failure outside the task is never FLAKY.

The status is the worst of the rows, as core orders them: FAILED > FLAKY > PASSED_WITH_FLAKES > PASSED.

