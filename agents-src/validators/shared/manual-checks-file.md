### `ManualChecks.md` — the test cases a tester runs by hand

A **separate artifact** in the task folder, never a section of `Validation.md`, because a tester opens it after the run, may re-run it on the next build, and it has to survive as a standalone reference from `Done.md`. `Validation.md` is a log dump — nobody finds test steps inside a full Gradle transcript. Leave one pointer line to it under `Validation.md ## Verdict`.

When you write it:

