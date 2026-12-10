#!/usr/bin/env bats
# The reader of dev.conf and dev.local.conf: env var, then the local file, then dev.conf; and
# dev_toolkit_core, the spine-toolkit checkout it names.

setup() {
  ROOT="$(cd -- "$(dirname -- "$BATS_TEST_FILENAME")/../../.." && pwd)"
  unset SPINE_TEST_JOBS JAVA_HOME ANDROID_HOME ANDROID_SDK_ROOT
  CONF="$BATS_TEST_TMPDIR/conf"
  mkdir -p "$CONF"
  export SPINE_DEV_CONF_DIR="$CONF"
  # shellcheck source=/dev/null
  . "$ROOT/scripts/lib/dev-conf.sh"
}

@test "env wins over both files" {
  printf 'jobs=4\n' > "$CONF/dev.conf"
  printf 'jobs=6\n' > "$CONF/dev.local.conf"
  export SPINE_TEST_JOBS=3
  dev_setting jobs SPINE_TEST_JOBS
  [ "$DEV_SETTING_VALUE" = "3" ]
  [ "$DEV_SETTING_SOURCE" = "SPINE_TEST_JOBS" ]
}

@test "the local file wins over dev.conf" {
  printf 'jobs=4\n' > "$CONF/dev.conf"
  printf 'jobs=6\n' > "$CONF/dev.local.conf"
  dev_setting jobs SPINE_TEST_JOBS
  [ "$DEV_SETTING_VALUE" = "6" ]
  [ "$DEV_SETTING_SOURCE" = "local" ]
}

@test "dev.conf alone" {
  printf 'jobs=4\n' > "$CONF/dev.conf"
  dev_setting jobs SPINE_TEST_JOBS
  [ "$DEV_SETTING_VALUE" = "4" ]
  [ "$DEV_SETTING_SOURCE" = "default" ]
}

@test "nothing set returns 1 and empties both variables" {
  DEV_SETTING_VALUE=stale DEV_SETTING_SOURCE=stale
  run dev_setting jobs SPINE_TEST_JOBS
  [ "$status" -eq 1 ]
  [ -z "$output" ]
  DEV_SETTING_VALUE=stale DEV_SETTING_SOURCE=stale
  rc=0
  dev_setting jobs SPINE_TEST_JOBS || rc=$?
  [ "$rc" -eq 1 ]
  [ -z "$DEV_SETTING_VALUE" ]
  [ -z "$DEV_SETTING_SOURCE" ]
}

@test "an empty env var and an empty value in a file fall through" {
  printf 'jobs=4\n' > "$CONF/dev.conf"
  printf 'jobs=\n' > "$CONF/dev.local.conf"
  export SPINE_TEST_JOBS=
  dev_setting jobs SPINE_TEST_JOBS
  [ "$DEV_SETTING_VALUE" = "4" ]
  [ "$DEV_SETTING_SOURCE" = "default" ]
}

@test "comments, blank lines, blanks around = and the last line count" {
  printf '%s\n' '# jobs=9' '' '   # jobs=8' 'jobsx=9' '  jobs = 2  ' '	jobs	=	5	' 'Jobs=7' > "$CONF/dev.conf"
  dev_setting jobs SPINE_TEST_JOBS
  [ "$DEV_SETTING_VALUE" = "5" ]
  [ "$DEV_SETTING_SOURCE" = "default" ]
}

@test "a prefix key does not match" {
  printf '%s\n' 'jobsx=9' 'xjobs=9' > "$CONF/dev.conf"
  rc=0
  dev_setting jobs SPINE_TEST_JOBS || rc=$?
  [ "$rc" -eq 1 ]
  [ -z "$DEV_SETTING_VALUE" ]
}

@test "a file is read, not executed" {
  m1="$BATS_TEST_TMPDIR/marker1" m2="$BATS_TEST_TMPDIR/marker2"
  printf '%s\n' "jobs=\$(touch $m1)" "touch $m2" > "$CONF/dev.conf"
  dev_setting jobs SPINE_TEST_JOBS
  [ "$DEV_SETTING_VALUE" = "\$(touch $m1)" ]
  [ ! -e "$m1" ]
  [ ! -e "$m2" ]
}

@test "several env vars are tried in order" {
  export ANDROID_SDK_ROOT=/s
  dev_setting android_home ANDROID_HOME ANDROID_SDK_ROOT
  [ "$DEV_SETTING_VALUE" = "/s" ]
  [ "$DEV_SETTING_SOURCE" = "ANDROID_SDK_ROOT" ]
  export ANDROID_HOME=/h
  dev_setting android_home ANDROID_HOME ANDROID_SDK_ROOT
  [ "$DEV_SETTING_VALUE" = "/h" ]
  [ "$DEV_SETTING_SOURCE" = "ANDROID_HOME" ]
}

@test "dev_conf_dir prints the seam" {
  [ "$(dev_conf_dir)" = "$CONF" ]
}

@test "sourcing prints nothing and leaves shell options alone" {
  run bash -c ". '$ROOT/scripts/lib/dev-conf.sh'; case \$- in *e*) echo errexit;; esac"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "without the seam the plugin root is read, from any cwd" {
  mkdir -p "$BATS_TEST_TMPDIR/p/scripts/lib"
  cp "$ROOT/scripts/lib/dev-conf.sh" "$BATS_TEST_TMPDIR/p/scripts/lib/"
  printf 'jobs=7\n' > "$BATS_TEST_TMPDIR/p/dev.conf"
  cd /
  . "$BATS_TEST_TMPDIR/p/scripts/lib/dev-conf.sh"
  unset SPINE_DEV_CONF_DIR
  [ "$(dev_conf_dir)" = "$BATS_TEST_TMPDIR/p" ]
  dev_setting jobs SPINE_TEST_JOBS
  [ "$DEV_SETTING_VALUE" = "7" ]
}

@test "sourced from zsh it finds its own root" {
  command -v zsh >/dev/null || skip "no zsh"
  mkdir -p "$BATS_TEST_TMPDIR/p/scripts/lib"
  cp "$ROOT/scripts/lib/dev-conf.sh" "$BATS_TEST_TMPDIR/p/scripts/lib/"
  printf 'jobs=7\n' > "$BATS_TEST_TMPDIR/p/dev.conf"
  unset SPINE_DEV_CONF_DIR
  cd /
  run zsh -c "source '$BATS_TEST_TMPDIR/p/scripts/lib/dev-conf.sh'; dev_setting jobs SPINE_TEST_JOBS; print \$DEV_SETTING_VALUE \$DEV_SETTING_SOURCE"
  [ "$status" -eq 0 ]
  [ "$output" = "7 default" ]
}

@test "zsh reads env vars and the local file too" {
  command -v zsh >/dev/null || skip "no zsh"
  printf 'jobs=4\n' > "$CONF/dev.conf"
  printf 'jobs=6\n' > "$CONF/dev.local.conf"
  run zsh -c "source '$ROOT/scripts/lib/dev-conf.sh'; dev_setting jobs SPINE_TEST_JOBS; print \$DEV_SETTING_VALUE \$DEV_SETTING_SOURCE; SPINE_TEST_JOBS=3; dev_setting jobs SPINE_TEST_JOBS; print \$DEV_SETTING_VALUE \$DEV_SETTING_SOURCE"
  [ "$status" -eq 0 ]
  [ "${lines[0]}" = "6 local" ]
  [ "${lines[1]}" = "3 SPINE_TEST_JOBS" ]
}

# dev_toolkit_core: the spine-toolkit checkout the platform's tests read. A copy of the reader in a
# scratch plugin root, so the real root's dev.local.conf stays out of it.
scratch_plugin() {
  unset SPINE_DEV_CONF_DIR SPINE_TOOLKIT_CORE
  P="$BATS_TEST_TMPDIR/p"
  mkdir -p "$P/scripts/lib"
  cp "$ROOT/scripts/lib/dev-conf.sh" "$P/scripts/lib/"
  P="$(cd -- "$P" && pwd)"
}

@test "dev_toolkit_core: no setting gives ../spine-toolkit from the plugin root" {
  scratch_plugin
  cd /
  . "$P/scripts/lib/dev-conf.sh"
  [ "$(dev_toolkit_core)" = "$P/../spine-toolkit" ]
}

@test "a relative toolkit_core is resolved from the plugin root, from any cwd" {
  scratch_plugin
  printf 'toolkit_core=../x\n' > "$P/dev.local.conf"
  cd /
  . "$P/scripts/lib/dev-conf.sh"
  [ "$(dev_toolkit_core)" = "$P/../x" ]
}

@test "a relative toolkit_core with a colon is resolved from the plugin root" {
  scratch_plugin
  printf 'toolkit_core=a:/b\n' > "$P/dev.local.conf"
  . "$P/scripts/lib/dev-conf.sh"
  [ "$(dev_toolkit_core)" = "$P/a:/b" ]
}

@test "an absolute toolkit_core is taken as it is" {
  scratch_plugin
  printf 'toolkit_core=/abs/core\n' > "$P/dev.local.conf"
  . "$P/scripts/lib/dev-conf.sh"
  [ "$(dev_toolkit_core)" = "/abs/core" ]
}

@test "SPINE_TOOLKIT_CORE wins over the file" {
  scratch_plugin
  printf 'toolkit_core=../x\n' > "$P/dev.local.conf"
  . "$P/scripts/lib/dev-conf.sh"
  SPINE_TOOLKIT_CORE=/from/env
  export SPINE_TOOLKIT_CORE
  [ "$(dev_toolkit_core)" = "/from/env" ]
}

@test "dev_toolkit_core returns 0 under set -e with nothing set" {
  scratch_plugin
  run bash -c "set -euo pipefail; . '$P/scripts/lib/dev-conf.sh'; dev_toolkit_core"
  [ "$status" -eq 0 ]
  [ "$output" = "$P/../spine-toolkit" ]
}

@test "dev_toolkit_core works sourced from zsh" {
  command -v zsh >/dev/null || skip "no zsh"
  scratch_plugin
  printf 'toolkit_core=../x\n' > "$P/dev.local.conf"
  cd /
  run zsh -c "source '$P/scripts/lib/dev-conf.sh'; dev_toolkit_core"
  [ "$status" -eq 0 ]
  [ "$output" = "$P/../x" ]
}
