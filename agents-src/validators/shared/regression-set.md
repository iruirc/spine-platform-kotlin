<!-- include: regression-ranges
unit: module
units: modules
named: regression set
checkout: sibling
-->

1. **Changed modules.** Every Gradle project listed in `settings.gradle(.kts)`, and, through each `includeBuild`, in the settings of the checkouts it names, under the roots of the brief's `Search roots:` line, that holds a changed file other than one no build reads (below), a test file alone included. Generated and fetched copies are not modules of the task (`build/`, `.gradle/`), nor is the task folder. A file several modules read, such as `gradle/libs.versions.toml`, `gradle.properties`, `buildSrc` or a convention plugin, changes each module that applies it. A file no build reads reaches no module, by core's rule in `spine-toolkit:phase-verification` → "Validation's regression": it lies under no source set's directory of any module (code or resources), no build script and no plugin it applies reads it (`*.gradle(.kts)`, `buildSrc`, a convention plugin, `pom.xml`, `module.yaml`, or a file a plugin reads by convention, such as `google-services.json` or a lint configuration), and no test opens it by path. A file at the root of the root project is no exception.
2. **Dependents.** The reverse transitive closure over project dependencies in the build script of every module under those roots, however it names them (`project(":x")`, its Groovy form `project(':x')`, a type-safe accessor `projects.x`, `testFixtures(project(...))`), the ones no commit touched included, and over composite-build substitutions: a module that depends on a coordinate an `includeBuild` substitutes depends on the module of the included build. A dependency on a published version that no `includeBuild` substitutes is not in the closure: that consumer cannot see the change.
3. **The app.** {{app}}: in the set when any module of it is among its project dependencies, in any form item 2 lists, or substituted ones.
4. **The run.** `./gradlew --console=plain --continue :a:<task> :b:<task> …` naming the modules of the set only: the build step with its build task, the test step with {{test_tasks}}. A module of an included build is addressed through that build's name, `:<included-build>:<module>:<task>`; a changed checkout the root does not include runs from its own root with its own `./gradlew`. Each invocation gets its own log, and rows of one command share it. A single-module project is its own set and runs everything, as the Tooling Procedure says, unless no build reads anything the task changed. A row's `Tests` count is read from the JUnit XML of its module, per `## Reading Gradle Output`.{{maven}} An Amper build: `./amper test -m <module>` per module of the set where the installed Amper takes `-m`, dependents over the `module.yaml` dependencies; where it does not, the build runs whole and `## Scope` says so.
<!-- include: regression-record
unit: module
units: modules
app_dependencies: dependencies
drive_rerun: {{drive_rerun}}
single: a single-module project
whole: build
-->

