#!/usr/bin/env bats
# changed: always
# changed: sweep skills agents conventions templates commands
# The platform half of core's driver contract: what this manifest declares to a
# driver, and the guarantee that no file here decides for the project which MCP
# server drives its app.

setup() {
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
  M="$ROOT/skills/manifest/SKILL.md"
}

@test "the manifest declares a Driver block with both rows" {
  block="$(sed -n '/^## Driver$/,/^## /p' "$M")"
  grep -qE '^default[[:space:]]*=[[:space:]]*spine-driver-mobile$' <<<"$block"
  grep -qE '^surfaces[[:space:]]*=' <<<"$block"
}

@test "the declared surfaces are the two Android ones and the three desktop hosts" {
  # The vendored lint rejects a name outside core's eight; this pins which five of
  # the eight we mean. The server and CLI lanes produce none and appear in neither.
  block="$(sed -n '/^## Driver$/,/^## /p' "$M")"
  got="$(sed -n 's/^surfaces[[:space:]]*=[[:space:]]*//p' <<<"$block" | tr -d '[:space:]')"
  [ "$got" = "android-emulator,android-device,macos,windows,linux" ] \
    || { echo "surfaces: $got"; return 1; }
}

@test "the declared core floor reads everything this plugin relies on" {
  # `surfaces` and the unpinned agent models all arrive by 1.12.0; 2.0 held the floor
  # while the reason was the config format — every config this plugin's skills and
  # agents read names `[FIELD] = [value]` lines, and a 1.x core neither writes nor
  # parses them. 2.7.0 raises it: the testers, the reviewer, the developers and
  # diagnostics point at sections of `spine-toolkit:test-authoring` that 2.6.0 does not
  # have all of, and test-discipline.test.bats checks them against the core checkout at
  # this floor.
  # 2.12.0: the reviewer reviews the ranges core computes, per conventions/task-ranges.md.
  # 2.30.0: core ships the artifact-reader skill the agents and conventions/i18n.md name.
  # 2.31.0: core ships the Impact line, the Review.md closing block and the Research.md Short answer the agents write to.
  # 2.36.0: core ships ## What a case must prove and ## Code references, on top of 2.32.0 ## Does this check need a person?, which the validators apply before they write a case.
  # 2.37.0: core ships ## Marks for a collective pass, which the validator points at when the epic asks for one.
  # 2.39.0: core hands Validation the regression set, validation_ranges and lint-validation-scope.sh, which the validator runs.
  # 2.44.0: core classifies failures outside the task, returns PASSED_WITH_FLAKES and carries green whole-module runs, which the validator follows.
  # 2.46.0: core retires ops-checklist for ops-risks, so a platform no longer names the skill that is gone.
  # 2.55.0: core's lint-validation-scope.sh accepts the none row the validators write.
  # 2.56.0: core defines <Tasks>, the configurable task root, which the agents now name.
  # 2.61.0: core reads ## TestScopes and checks a declared module by parts, which test-frameworks ## Module parts serves.
  # 2.78.0: core's driver vocabulary has hold, which the UI validator plans a held finger with.
  # 2.82.0: core judges a known failure inside the task and prints the [FAILED_COMMIT] lines, `tips --kind failed`, which the validators follow and write.
  run python3 -c 'import json,sys; d=json.load(open(sys.argv[1]))["dependencies"]; print([x["version"] for x in d if x["name"]=="spine-toolkit"][0])' "$ROOT/.claude-plugin/plugin.json"
  [ "$status" -eq 0 ] || { echo "$output"; return 1; }
  [ "$output" = ">=2.82.0 <3" ] || { echo "floor: $output"; return 1; }
}

@test "the vendored manifest lint is the copy that knows the Driver block" {
  # A pre-1.7.0 copy passes this manifest by never parsing the block at all — a
  # green run that checked nothing, which is worse than a red one.
  grep -q '^SURFACES=' "$ROOT/scripts/lint-manifest.sh"
}

@test "the vendored lint rejects a surface outside core's vocabulary" {
  # The negative control for the test above: proves the copy not only carries the
  # list but reaches it. Without this the guard is a grep for a variable name.
  tmp="$BATS_TEST_TMPDIR/plugin"
  mkdir -p "$tmp"
  cp -R "$ROOT/.claude-plugin" "$ROOT/agents" "$ROOT/skills" "$tmp/"
  sed 's/^surfaces[[:space:]]*=.*$/surfaces = android-emulator, pixel, macos/' "$M" \
    > "$tmp/skills/manifest/SKILL.md"
  run "$ROOT/scripts/lint-manifest.sh" "$tmp"
  [ "$status" -eq 1 ] || { echo "expected exit 1, got $status: $output"; return 1; }
  grep -q "surface outside core's vocabulary: pixel" <<<"$output" || { echo "$output"; return 1; }
}

@test "the UI validator glosses all four driver states" {
  V="$ROOT/agents/kotlin-ui-validator.md"
  bad=""
  for s in ok none unavailable incompatible; do
    grep -qF "\`$s\`" "$V" || bad="$bad $s"
  done
  [ -z "$bad" ] || { echo "states not glossed:$bad"; return 1; }
}

@test "the return contract carries driver_status with core's four values" {
  # core's profile scripts declare driver_status with exactly this enum under
  # additionalProperties:false, so a fifth value is a field the orchestrator drops.
  grep -qF 'driver_status: ok | none | unavailable | incompatible' \
    "$ROOT/agents/kotlin-ui-validator.md"
}

@test "no retired call name survives in the UI validator" {
  # The prefixed forms are caught by Task 7's tree-wide guard; `enable_module` is
  # the one bare name the old file used, and it would sail straight past it.
  V="$ROOT/agents/kotlin-ui-validator.md"
  grep -qF 'driver_status' "$V" || { echo "not the validator, or it lost driver_status"; return 1; }
  bad=""
  for c in enable_module app_launch input_tap screen_capture; do
    grep -qF "$c" "$V" && bad="$bad $c"
  done
  [ -z "$bad" ] || { echo "retired call names present:$bad"; return 1; }
}

@test "the UI validator names each lane's surface from core's vocabulary" {
  # The lane is what fixes the surface, and the surface is what the driver matches
  # on. A lane whose surface is unnamed cannot be matched against anything.
  V="$ROOT/agents/kotlin-ui-validator.md"
  bad=""
  for s in android-emulator android-device macos windows linux; do
    grep -qF "\`$s\`" "$V" || bad="$bad $s"
  done
  [ -z "$bad" ] || { echo "surfaces not named:$bad"; return 1; }
}

@test "no file in this plugin decides which MCP server drives the app" {
  # Which server drives is the project's choice from core 1.7.1 on. A name written
  # here is that choice made for them, wrong for every project that made another.
  # No --include: a YAML agent definition decides this as much as a Markdown one,
  # and enumerating types is how the first version of this guard missed files.
  # tests/ is excluded because this guard carries the very strings it forbids.
  scanned="$(grep -rl --exclude-dir=.git --exclude-dir=tests --exclude-dir=.superpowers \
               -e . "$ROOT" | wc -l | tr -d ' ')"
  [ "$scanned" -ge 60 ] || { echo "scan went vacuous: $scanned file(s)"; return 1; }
  offenders="$(grep -rliE 'mcp__mobile|mobile`?[ -]mcp' "$ROOT" \
                 --exclude-dir=.git --exclude-dir=tests --exclude-dir=.superpowers || true)"
  [ -z "$offenders" ] || { echo "$offenders"; return 1; }
}

@test "the brief's drive_app and manual_checks outrank every validator's file chain" {
  # Core resolves drive_app and manual_checks before dispatch and may override them for one run,
  # which neither Task.md nor CLAUDE-spine-toolkit.md records; the file chain must yield to the brief.
  bad=""
  for V in "$ROOT"/agents/kotlin-*-validator.md; do
    sw="$(sed -n '/^### The drive_app switch$/,/^### /p' "$V")"
    grep -qF 'that value is final' <<<"$sw" || bad="$bad ${V##*/}:switch"
    grep -qF 'the stage brief outranks both files' "$V" || bad="$bad ${V##*/}:inputs"
  done
  [ -z "$bad" ] || { echo "file chain not subordinate to the brief:$bad"; return 1; }
}

@test "the owner's directive outranks every validator's files, and picks the device" {
  # Core puts the owner's words for one run into the brief (spine-toolkit
  # conventions/stage-dispatch.md → Owner's directive); a device they name must beat the first one
  # adb lists.
  bad=""
  for V in "$ROOT"/agents/kotlin-*-validator.md; do
    grep -qF "and so does the owner's directive it carries, on everything it names" "$V" || bad="$bad ${V##*/}"
  done
  [ -z "$bad" ] || { echo "directive not above the files:$bad"; return 1; }
  # Only the ui validator has a device for the directive to pick.
  ! grep -lF 'the simulator or device included' "$ROOT"/agents/kotlin-{jvm,server}-validator.md || return 1
  e="$(sed -n '/^### Emulator lane (Android)$/,/^### /p' "$ROOT/agents/kotlin-ui-validator.md")"
  grep -qF "A device or emulator the brief's owner's directive names wins over the first one listed" <<<"$e" || { echo "emulator lane"; return 1; }
}

@test "the UI validator plans a multi-finger or held move as gesture or drag, never as swipe" {
  # A pinch driven as a swipe passes a step nothing checked; core names both motions.
  V="$ROOT/agents/kotlin-ui-validator.md"
  grep -qF '`gesture`' "$V" || { echo "gesture not named"; return 1; }
  grep -qF '`drag`' "$V" || { echo "drag not named"; return 1; }
  grep -qF 'never stands in for either' "$V" || { echo "no swipe stand-in rule"; return 1; }
}

@test "the UI validator plans a finger kept at one point as hold, and reads the screen during it off a video" {
  # A held finger planned as a tap passes a step nothing held; the screen cannot be read mid-hold.
  V="$ROOT/agents/kotlin-ui-validator.md"
  grep -qF 'for a finger kept at one point for as long as the scenario says, `hold`, and no other motion stands in for it — not `drag`, not `tap`, not a `swipe` that does not move' "$V" || { echo "no hold rule"; return 1; }
  grep -qF 'what it shows during the hold is read off a recording, frame by frame, which needs `video` as well' "$V" || { echo "no video rule"; return 1; }
  grep -qF 'names `video` as its missing capability' "$V" || { echo "no deferral reason"; return 1; }
  grep -qF 'keep the frames that show the state with `<core root>/scripts/evidence.sh keep-image`' "$V" || { echo "no evidence path for frames"; return 1; }
  grep -qF 'the recording stays in `raw/`' "$V" || { echo "recording not kept in raw"; return 1; }
  grep -qF '`tap` / `type` / `swipe` / `gesture` / `drag` / `hold`' "$V" || { echo "drive step lacks hold"; return 1; }
}

@test "the validator looks a hyphenated prefix up the way Codex names it" {
  V="$ROOT/agents/kotlin-ui-validator.md"
  grep -qF '[A-Za-z0-9_]' "$V"
  grep -qF 'mcp__agent_device__' "$V"
}
