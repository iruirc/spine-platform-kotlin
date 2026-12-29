<!-- include: verdict-rules
bad_invocation: a wrong JDK
cannot_run: no build-tool wrapper, an unresolvable module
cannot_perform: {{cannot_perform}}
see: {{see}}
-->
<!-- include: log-evidence
anchored:
matches: `--match 'JUnit XML: [0-9]+ tests?'` for the line `junit-summary.sh` prints, `--match 'Tests run: [0-9]+'` for Maven's result lines, `--match '> .* FAILED'` for a failed test or task line of Gradle, `--match '\be: '` for a Kotlin compiler error, and `--match 'error:'`, `--match 'BUILD FAIL(ED|URE)'`, `--match 'Execution failed for task'`, `--match '\[ERROR\]'`
device_log:
screenshots: {{screenshots}}
-->
<!-- include: quoting-rules -->

