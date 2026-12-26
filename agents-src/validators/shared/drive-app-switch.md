## Validation Process by Profile

### The drive_app switch

When the stage brief names this run's `drive_app` or `manual_checks`, that value is final: core walked the chain below before dispatch and may have overridden it for this run alone, which neither file records. Walk the chain only for a field the brief does not name.

Two independent fields, each resolved the same way — `<task_path>/Task.md` first, then the project config, then the default. Both files spell the field the same way. A missing line in either, or an unrecognised value, falls through to the next step.

| Field | Default | Governs |
|---|---|---|
| `[DRIVE_APP]` | `auto` | whether **you** drive the app |
| `[MANUAL_CHECKS]` | `auto` | whether a tester gets test cases |

- `auto` — the per-profile rules below apply unchanged.
