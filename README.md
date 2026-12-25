# spine-platform-kotlin

[![release](https://img.shields.io/github/v/tag/iruirc/spine-platform-kotlin?sort=semver&label=release&color=0969da)](https://github.com/iruirc/spine-platform-kotlin)
[![license](https://img.shields.io/github/license/iruirc/spine-platform-kotlin?color=555)](LICENSE)
[![requires spine-toolkit](https://img.shields.io/badge/requires-spine--toolkit-0969da)](https://github.com/iruirc/spine-toolkit)

The Kotlin platform plugin for **spine-toolkit**, with native manifests for Claude Code and Codex.
One plugin for three surfaces — Android, Compose Desktop and JVM servers, with KMP as the way they
share code — carrying sixteen Claude Code agents, thirty architecture and infrastructure skills,
and the manifest that declares all of it to the orchestrator. One more internal skill,
`gradle-toolchain`, tells the agents which JDK, SDK tools and device calls to use before they build.

It is not a standalone toolkit: on its own it has skills you can invoke by hand, but nothing that
runs a task. spine-toolkit supplies the process; this plugin supplies who does the work and what
they know.

## Install

### Claude Code

```
/plugin marketplace add iruirc/spine-marketplace
/plugin install spine-platform-kotlin
```

`spine-toolkit` is declared as a dependency and installs with it. Then, in an existing project:

```
/setup
```

That is spine-toolkit's command: it writes `SPINE.md` (the project config; a project set up earlier still carries it as `CLAUDE-spine-toolkit.md`, read the same way), asks which platform serves
this project when more than one is installed, and hands this plugin its two blocks — `## Stack`
and `## Modules`. The stack questions start with the **target** (Android / Desktop / Server /
CLI / KMP) and ask only the axes that target needs; a Gradle build's modules land in
`## Modules` when their stack differs from the root's, which is how a monorepo holding a KMP
client and a Ktor server is configured once.

A project from scratch is this plugin's own skill: `/kotlin-init` creates one Gradle build for
the chosen target and writes the toolkit config from the answers it collected.

### Codex

Install it from the `spine` marketplace together with `spine-toolkit` — the commands are in
[spine-toolkit's README](https://github.com/iruirc/spine-toolkit#codex-cli). Codex gets the whole plugin: `spine-toolkit` dispatches its agents as
Codex subagents, its knowledge skills are available, and `runtimes/codex-cli/rules/` carries the
build and device rules `$spine-toolkit:setup` writes into the project. `$spine-platform-kotlin:kotlin-init` creates a project from scratch there too.

Codex caches a plugin by version. To pick up a change at an unchanged version, refresh the
marketplace and reinstall: `codex plugin marketplace upgrade`, then
`codex plugin remove spine-platform-kotlin@spine` and `codex plugin add spine-platform-kotlin@spine`.

## What it provides

**Sixteen agents** behind the orchestrator's nine roles. Three roles fan out on the target,
because what a developer, a tester and a validator *run* differs between a Compose screen, a
Ktor route and a shared module; the other six reason the same way on every surface.

| Role | Agent(s) |
|---|---|
| architect | `kotlin-architect` |
| developer | `kotlin-compose-developer` (Android, Desktop) · `kotlin-server-developer` (Server, CLI) · `kotlin-kmp-developer` (KMP, and the fallback) |
| tester | `kotlin-ui-tester` (Android, Desktop) · `kotlin-server-tester` (Server, CLI) · `kotlin-kmp-tester` (KMP) · `kotlin-jvm-tester` (fallback) |
| reviewer | `kotlin-reviewer` |
| refactorer | `kotlin-refactorer` |
| validator | `kotlin-ui-validator` (Android, Desktop, KMP) · `kotlin-server-validator` (Server, CLI) · `kotlin-jvm-validator` (fallback) |
| security | `kotlin-security` — OWASP Mobile Top-10 and OWASP Top-10 |
| diagnostics | `kotlin-diagnostics` |
| init | `kotlin-init` |

The fallback agents cover the tooling every project shares — build and test on the JVM — so a
project whose target could not be resolved gets fewer claims, never wrong ones.

**Knowledge skills**, grouped the way the manifest's `## Topics` table groups them:

- *Architecture* — `architecture-choice` (the compass, run once), then `arch-mvvm`, `arch-mvi`,
  `arch-clean` for a UI; `arch-layered`, `arch-hexagonal` for a server; `compose-state` for where
  state lives in Compose.
- *Navigation* — `nav-compose`, `nav-multiplatform`, `nav-deeplinks`.
- *Networking* — `net-architecture`, `net-http-clients`, `net-openapi`.
- *Persistence* — `persistence-architecture`, `persistence-room-sqldelight` (client),
  `persistence-jvm-orm` (server), `persistence-migrations` (both).
- *DI* — `di-composition-root` (where the graph is assembled), `di-hilt`, `di-koin`, `di-spring`.
- *Concurrency* — `concurrency-coroutines`, `reactive-flow`.
- *Cross-cutting* — `error-architecture`.
- *Packaging* — `pkg-gradle-modules`, `pkg-kmp-source-sets`.
- *Release* — `release-ops` (shared and desktop), `release-ops-android`, `release-ops-server`.
- *Testing* — `test-frameworks`: what a test looks like under each value of the `tests` axis,
  and the surfaces that force one whatever the axis says.

These are decision skills: which pattern at these inputs, where the boundary goes, what to inject
with. For API-level reference — Compose modifiers, AGP migrations, Retrofit recipes — install a
catalog beside this plugin: JetBrains' `Kotlin/kotlin-agent-skills` and the community
`rcosteira79/android-skills` are the two this plugin was designed next to, and neither overlaps
the eleven topics here.

## The manifest

`skills/manifest/SKILL.md` is the contract surface. Seven tables, read by invoking the skill:

| Table | Declares |
|---|---|
| `## Roles` | role → `spine-platform-kotlin:<agent>`, nine roles, three fanned out on `target`, none absent |
| `## Axes` | `ecosystem = kotlin` plus `target`, `ui`, `async`, `di`, `framework`, `architecture`, `build`, `baseline`, `tests` and their allowed values |
| `## Heuristics` | which repo signals (build plugins, imports, paths) pin which axis value — written so nested signals (a KMP build with an Android target) match exactly one row |
| `## Topics` | topic → the skills that cover it, for the orchestrator's methodology skills |
| `## Entrypoints` | `setup = kotlin-setup` — the platform half of installation |
| `## Driver` | the driver a project gets when it never chose one, and the surfaces its projects run on |
| `## Build traces` | the folders a build writes on every run — `.kotlin/` — which the leftovers check after each stage leaves out |

The manifest is the only thing spine-toolkit reads here. Everything else in this plugin is reached
through it, or invoked by name by an agent.

## Requirements

- `spine-toolkit` `>=2.82.0 <3`, declared as a dependency in `plugin.json`; 2.82.0 is the release that
  adds the subsection `### Known failures inside the task` of `phase-verification`, which the validators
  follow, and `task-ranges.sh tips --kind failed`, whose lines close a failed `Validation.md`.
  2.78.0 added `hold` to the driver vocabulary, which the UI validator plans a held finger with. 2.61.0 reads `## TestScopes` and checks a declared module by its parts, which `test-frameworks` → "Module parts"
  serves. 2.56.0 defined `<Tasks>`, the configurable task root the agents name.
  An installed core outside that range is not a warning: the host demotes this plugin and it does not load at all.
- The validators drive Android and desktop apps through the driver the project resolved — the
  manifest's `## Driver` default when it never chose one — and servers with `curl`; a project with
  none of those available sets `[DRIVE_APP] = [off]` in its config and the checks become test cases
  a tester runs by hand.
- Foundation tests need `bats-core` ≥ 1.10 (`brew install bats-core`).

## Internationalization

English is the source of truth. User-facing strings live in `skills/<name>/locales/en.md` with a
key-for-key `ru.md` beside it; `kotlin-setup` is the one skill that has them. The active language
comes from the project config's `[LANG]` field. Whatever it is, the agents and `kotlin-setup` list
their triggers in both languages; the knowledge skills list English ones.
Convention: `conventions/i18n.md`.

## Development

```
scripts/test-foundation.sh all
scripts/lint-i18n.sh
scripts/lint-locales.sh
scripts/lint-manifest.sh .
scripts/lint-core-refs.sh . --core "$(. scripts/lib/dev-conf.sh && dev_toolkit_core)"
```

The suite runs one test file at a time unless `jobs` asks for more (see Development settings
below). The snippets suite below stays one file at a time. The runner starts the longest files
first, by the times of past runs kept in `.git/spine-test-times`; files with no time go first, and
deleting that file resets the order.

The foundation suite also checks that the Claude Code and Codex manifests have the same plugin
identity and release version, that every skill has Codex UI metadata, and that toolkit-driven
skills cannot activate implicitly. `spine-ops: scripts/release.sh` moves the version in both
manifests. Codex no longer bundles a plugin validator; validate each changed skill as
`AGENTS.md` says.

The suite reads a checkout of core, the one `toolkit_core` names (see Development settings below).
A check that needs it skips when there is none.

`all` leaves out the suite that compiles the marked Kotlin blocks in the Gradle sandbox
(`tests/snippets`). Run it on its own, with an OpenJDK 17 or newer (not GraalVM) and an Android SDK
with platform 37. Where the script does not find them itself, set `java_home` and `android_home`
(see Development settings below):

```
bats tests/foundation/snippets/compile.test.bats
```

The first run downloads the sandbox's dependencies and takes a while.

The six scripts under `scripts/` and `conventions/i18n.md` are **adapted forks** of spine-toolkit's,
not copies: each records the core file it came from and that file's sha256, and CI goes red when the
original moves, so a human decides whether the change belongs here.

### Development settings

Settings of this machine for developing the plugin live in two files at the plugin root, read as
`key=value` lines and never run. `dev.conf` is committed and holds the defaults, with a comment on
each key. `dev.local.conf` is yours: git ignores it, and a key there wins over `dev.conf`. An
environment variable wins over both for one command. An empty value counts as unset. The plugin never
reads either file when it runs for a user.

| key | variable for one command | what it sets | unset |
|---|---|---|---|
| `jobs` | `SPINE_TEST_JOBS` | how many test files run at once; more than 1 needs GNU `parallel` (`brew install parallel`) | 1 |
| `toolkit_core` | `SPINE_TOOLKIT_CORE` | the spine-toolkit checkout the suite reads; relative to the plugin root, or absolute; `~` is not expanded | the spine-toolkit checkout beside this repository |
| `java_home` | `JAVA_HOME` | the OpenJDK 17 or newer (not GraalVM) for the snippets suite; absolute path | the newest JDK `/usr/libexec/java_home` lists that is not GraalVM, else `java` on `PATH` |
| `android_home` | `ANDROID_HOME`, then `ANDROID_SDK_ROOT` | the Android SDK with platform 37 for the snippets suite; absolute path | `~/Library/Android/sdk`, else `~/Android/Sdk` |

```
# dev.local.conf
jobs=8
java_home=/path/to/openjdk
```

`spine-ops/scripts/status.sh` shows each key, its value and where it came from.

Whatever `jobs` is, every run records the time of each test file in `.git/spine-test-times`, the sum
of the times of its tests, without `setup_file` and `teardown_file`, and starts the longest files first
next time, so a parallel run does not end on a long file that started late. Files with no recorded
time go first, and so does a file whose name holds characters XML escapes (`&`, `<`, `>`, quotes),
which never gets a time; deleting the file resets the order. The `snippets` mode is outside this: it
runs plain bats and records nothing.
