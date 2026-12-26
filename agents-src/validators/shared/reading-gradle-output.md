## Reading Gradle Output

- Always run with `--console=plain` so the log in `Validation.md` is readable, and `--no-daemon` only when the task asks for a cold build.
- The exit code decides whether a step ran green; the console is evidence. `BUILD SUCCESSFUL` with a `warning:` block is PASSED with the warnings quoted. A compile or build error is `BUILD FAILED` and FAILED, with the first `e: ` (Kotlin compiler) or `error:` lines in the digest. A test task exits non-zero on any test failure: each failure it reports, a TEST task's added tests aside, is classified by core's `### Failures outside the task` or `### Known failures inside the task`, and the task is not FAILED for the exit code alone.
- Test results are read from `build/test-results/<task>/TEST-*.xml` (JUnit XML): count `<testcase>`, list every `<failure>` and `<error>` with its `message` attribute and first stack frame. `build/reports/tests/<task>/index.html` is for humans; do not parse it.
- A test task that says `NO-SOURCE` ran nothing: on a TEST profile that is FAILED for the module that holds the added tests (they did not run), while a dependent of the set with no tests is reported under `## Scope`, as on other profiles.
- Maven (`- Build: Maven`): `mvn -B -pl <modules> -amd verify`; results in `target/surefire-reports/*.xml` and `target/failsafe-reports/*.xml`, same XML shape.
- Amper (`- Build: Amper`): `./amper build` and `./amper test`, over the modules of the set per `### Regression set` item 4; results under `build/tasks/**/test-results/`.

