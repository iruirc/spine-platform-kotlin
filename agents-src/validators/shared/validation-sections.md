## Regression set
One table row per module, `Not reached:` after it — the form of `spine-toolkit:task-documents` → "Validation.md": header `| Repository | Module | Why | Run | Tests | HEAD | Log |`, `Why` is `changed`, `depends on <module>`, `ships <module>` or `no module reached`, `Run` is `ran`, `carried <sha> (phase <N>)`, `carried <sha> (validation)` or `none`. A repository the task changed where no module is reached gets one row, `| <repo> | — | no module reached | none | 0 | <sha> | — |`. Before returning, run `lint-validation-scope.sh` of `spine-toolkit` on the task folder, repair each finding once, run it again and name what is left in `## Summary`. A line of class `reach` is not a finding: leave it for Review. On PASSED or PASSED_WITH_FLAKES, close the file with the lines `task-ranges.sh tips <task dir> --kind validated` prints, exactly as printed. On FAILED with `repeatable: true`, close it instead with the `[FAILED_COMMIT]` lines `task-ranges.sh tips <task dir> --kind failed` prints, exactly as printed; on any other FAILED and on FLAKY, none.

## Outside the task
Only when a failure outside the task was met or a `permanent` entry passed: the table of `spine-toolkit:task-documents` → "Validation.md", header `| Repository | Module | Test | Outcome | Entry | Why outside | Runs |`, one row per failed test, then a line `KF-<N> no longer fails` for each `permanent` entry whose test passed in an ordinary run. `Outcome` is `known`, `flaky` or `red`; `Entry` is `KF-<N>` or `—`.

## Known inside the task
Only when a failure inside the task has an outcome: the table of `spine-toolkit:task-documents` → "Validation.md", header `| Repository | Module | Test | Outcome | Entry | Message | Where it passed |`, one row per failed test. `Outcome` is `known`, `ask` or `accepted`; `Entry` is `KF-<N>`.

## Build Log
The command, the path of the log excerpt, the result line, the last 20 lines and every error line — never the whole log (or a clear "skipped: covered by the test step" line for REFACTOR).

## Test Log
The command, the path of the log excerpt and the result lines. Summary table of test tasks + individual failures from the JUnit XML, each in full.

