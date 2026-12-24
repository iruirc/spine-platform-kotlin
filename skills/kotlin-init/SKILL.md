---
name: kotlin-init
description: "Creates a new Kotlin project from scratch: an Android app, a Compose Desktop app, a JVM server, a CLI tool or a KMP module / Создаёт новый Kotlin-проект с нуля: приложение Android или Compose Desktop, JVM-сервер, CLI или KMP-модуль"
---

# Kotlin Init

Runs the `kotlin-init` agent, which asks for the stack, generates the project and hands the answers to `spine-toolkit:setup`. An existing project is attached to the toolkit with `spine-toolkit:setup`; that is not this skill's job.

Arguments: whatever the user typed after the skill's name — a project description, flags — goes to the agent as it stands. None is required: the agent asks for what is missing.

## In Claude Code

Activate the agent through the Task tool (`subagent_type=spine-platform-kotlin:kotlin-init`) with the arguments, and do none of its work yourself.

## In Codex

Do the agent's work in this context. Never hand it to a subagent: the agent asks the user questions, and Codex lets only the root thread ask.

1. Find the installed `spine-toolkit` plugin and read its `runtimes/codex-cli.md`: which Codex tool stands for each tool the instructions name, how a question is asked, and where another plugin's skills are. If the plugin is not installed, say that it has to be installed first and stop, before anything is generated: the last step belongs to it.
2. Read `<platform-root>/agents/kotlin-init.md` to its end, in parts when the output is cut. `<platform-root>` is the plugin root two directories above this file; resolve it from the loaded skill location, not from the working directory.
3. Follow the body of that file after its frontmatter, `spine-toolkit:setup` included.
