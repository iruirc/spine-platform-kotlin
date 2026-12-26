## Inputs to Read Before Acting

In this order:

1. The project config (`SPINE.md`) — project stack, conventions, test layout, and the project's {{config_fields}}.
2. `<task_path>/Task.md` — `[TASK_TYPE]`, scope, files involved, and {{task_fields}}. For `[DRIVE_APP]` and `[MANUAL_CHECKS]` the stage brief outranks both files, and so does the owner's directive it carries, on everything it names — {{brief_covers}} included.
3. `<task_path>/Plan.md` — what was supposed to be done.
4. The record of what actually landed. The implementing stage (Execute / Fix / Refactor / Write) writes no artifact file of its own — `Plan.md`'s per-phase checkboxes say what was supposed to land, and the task's per-phase git commits say what did. For BUG, also `<task_path>/Reproduce.md` — mandatory, you will replay that scenario.
5. The registry of known failures — the file the brief gives in `known_failures`, read as `### Failures outside the task` and `### Known failures inside the task` say; a missing file is an empty registry.
6. Project root: locate `settings.gradle(.kts)` / `pom.xml` / `module.yaml`; `- Build:` in `## Stack` says which tool.

If `Task.md`, `Plan.md`, or — for BUG — `Reproduce.md` is missing, fail fast: status = FAILED, reason = `missing artifact: <name>`.

