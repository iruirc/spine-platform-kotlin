#!/usr/bin/env bats
# changed: always
# changed: sweep skills agents conventions templates commands
# A platform plugin ships alone: the only thing it may name across the plugin
# boundary is a namespaced skill or agent (`spine-toolkit:setup`). A bare relative
# path resolves under THIS plugin's root, so one that belongs to core finds nothing
# and carries no prefix for the cross-plugin grep to catch.

setup() {
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
}

@test "every bare relative path spine-platform-kotlin names resolves under its own root" {
  missing=""
  for p in $(grep -rhoE '`[A-Za-z_][A-Za-z0-9_.-]*/[^` ]*`' "$ROOT" \
               --include='*.md' --include='*.sh' --include='*.bats' --include='*.yml' \
               --exclude-dir=.git --exclude-dir=.superpowers --exclude-dir=build --exclude-dir=.gradle --exclude-dir=.kotlin \
             | tr -d '`' | sort -u); do
    case "$p" in
      skills/*|agents/*|commands/*|conventions/*|templates/*|scripts/*|tests/*) ;;
      *) continue ;;
    esac
    # conventions/task-ranges.md is core's own file, pointed at from a required peer
    # (spine-toolkit) rather than forked; the floor test in review-scope.test.bats
    # checks it resolves there.
    [ "$p" = "conventions/task-ranges.md" ] && continue
    q="$(printf '%s' "$p" | sed 's/<[^>]*>/*/g')"
    compgen -G "$ROOT/${q%/}" >/dev/null || missing="$missing $p"
  done
  [ -z "$missing" ] || { echo "path(s) that do not resolve under spine-platform-kotlin:$missing"; return 1; }
}

@test "no file names the retired plugin's namespace" {
  # Agent bodies were ported from kotlin-toolkit; a `kotlin-toolkit:<agent>` left in a
  # subagent_type dispatches to nothing. The two files that spell the string as a guard —
  # this one and the shape helper — are the only legitimate mentions.
  offenders="$(grep -rn --exclude-dir=.git --exclude-dir=.superpowers --exclude-dir=build --exclude-dir=.gradle --exclude-dir=.kotlin 'kotlin-toolkit' "$ROOT" \
    | grep -vF -e 'self-containment.test.bats' -e 'helpers/shape.bash' || true)"
  [ -z "$offenders" ] || { echo "$offenders"; return 1; }
}

@test "no file in spine-platform-kotlin names the core tree by a filesystem path" {
  pat='(\.\./(core|spine-toolkit|spine-platform-swift|spine-platform-kotlin)([^A-Za-z0-9_-]|$)'
  pat="$pat"'|(^|[^A-Za-z0-9_.$])core/'
  pat="$pat"'|(^|[^A-Za-z0-9_-])(spine-toolkit|spine-platform-swift|spine-platform-kotlin)/)'
  # Five files are excluded by name, each one naming the default place of the spine-toolkit checkout
  # beside this one: the dev settings reader that resolves it (scripts/lib/dev-conf.sh, which the
  # suites and the runner read it through), dev.conf's commented toolkit_core example, the runner's
  # header, and the tests of the reader and of the runner. This file spells the patterns out. Whatever
  # reads the checkout skips rather than dangles when it is absent. The cost is a blind spot inside
  # those files.
  # .superpowers/ is gitignored scratch that never ships, and a review diff there
  # quotes the very files this scan excludes by name. Core excludes it from its
  # own i18n lint for the same reason.
  # The snippet sandbox's Gradle output is gitignored too, and embeds the absolute checkout path.
  hits="$(grep -rnE --exclude-dir=.git --exclude-dir=.superpowers --exclude-dir=build --exclude-dir=.gradle --exclude-dir=.kotlin \
            --exclude=self-containment.test.bats --exclude=test-foundation.sh --exclude=dev-conf.sh \
            --exclude=dev.conf --exclude=dev-conf.test.bats --exclude=test-foundation-stamp.test.bats \
            "$pat" "$ROOT" | grep -vE '/\.claude/plugins/(cache|marketplaces)/' || true)"
  [ -z "$hits" ] || { echo "spine-platform-kotlin reference(s) to the core tree:"; echo "$hits"; return 1; }
}
