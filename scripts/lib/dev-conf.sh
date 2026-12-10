# Adapted from spine-toolkit scripts/lib/dev-conf.sh sha256:b4bf510d046aa37b9920eec6d9fe044420f6d16eca07f3c95fb94853239b92c1
# Adapted from spine-toolkit's dev settings reader. Plugins share no code; update both or neither.
# dev-conf.sh: the one reader of the per-machine dev settings of a spine plugin. Source it from bash
# (3.2 and later) or zsh; sourcing only defines functions, prints nothing and changes no shell option.
#
#   dev_setting <key> <ENV_VAR>...   looks the setting up and returns 0, or returns 1 when nothing sets it.
#       It prints nothing: DEV_SETTING_VALUE holds the value, DEV_SETTING_SOURCE says where it came from
#       (the name of the env var, `local`, or `default`). With nothing found both are empty.
#   dev_conf_dir                     prints the folder that holds the two files.
#   dev_toolkit_core                 prints the spine-toolkit checkout this platform's tests read and
#       returns 0: toolkit_core (env SPINE_TOOLKIT_CORE), a relative value from a file taken from the
#       plugin root, not from the cwd; with nothing set, ../spine-toolkit beside the plugin root.
#       A relative value is resolved from the plugin root even under SPINE_DEV_CONF_DIR.
#
# Order, first one that gives a non-empty value wins:
#   1. the env vars named after the key, in the order given (an empty one counts as unset);
#   2. dev.local.conf in the folder (git ignores it; the machine's own value);
#   3. dev.conf in the folder (committed; the default).
#
# Format of both files: key=value lines. Blank lines and lines starting with # are ignored, blanks
# around the key, the = and the value are trimmed, the last line for a key counts, other keys are
# ignored, and an empty value counts as absent. The key matches whole and in its own case. A file is
# read with grep and sed, never run.
#
# The folder is the plugin root, the reader's directory with /../.. appended, found when the file is
# sourced. SPINE_DEV_CONF_DIR, when set and not empty, names another folder: the seam tests use.

if [ -n "${ZSH_VERSION:-}" ]; then
  # ${(%):-%x} is a bad substitution in bash, so it stays inside eval, in a branch only zsh takes.
  eval '_dev_conf_self="${(%):-%x}"'
else
  _dev_conf_self="${BASH_SOURCE[0]}"
fi
_dev_conf_root="$(cd -- "$(dirname -- "$_dev_conf_self")/../.." 2>/dev/null && pwd)" || _dev_conf_root=""
unset _dev_conf_self

dev_conf_dir() {
  printf '%s\n' "${SPINE_DEV_CONF_DIR:-$_dev_conf_root}"
}

# Prints the value of the last `key=value` line of a file, blanks trimmed; returns 1 when the file or
# the key is absent. The key matches whole, after optional blanks, and before optional blanks and the =.
_dev_conf_from() {
  local line
  [ -f "$1" ] || return 1
  line="$(grep -E "^[[:space:]]*$2[[:space:]]*=" "$1" | tail -n 1)" || return 1
  printf '%s\n' "$line" | sed -e 's/^[^=]*=//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//'
}

dev_setting() {
  local _dc_key="$1" _dc_name _dc_v _dc_dir _dc_f
  DEV_SETTING_VALUE=""
  DEV_SETTING_SOURCE=""
  shift
  for _dc_name in "$@"; do
    _dc_v=""
    eval "_dc_v=\${$_dc_name:-}"
    if [ -n "$_dc_v" ]; then
      DEV_SETTING_VALUE="$_dc_v" DEV_SETTING_SOURCE="$_dc_name"
      return 0
    fi
  done
  _dc_dir="$(dev_conf_dir)"
  for _dc_f in local default; do
    if [ "$_dc_f" = local ]; then
      _dc_v="$(_dev_conf_from "$_dc_dir/dev.local.conf" "$_dc_key")" || _dc_v=""
    else
      _dc_v="$(_dev_conf_from "$_dc_dir/dev.conf" "$_dc_key")" || _dc_v=""
    fi
    if [ -n "$_dc_v" ]; then
      DEV_SETTING_VALUE="$_dc_v" DEV_SETTING_SOURCE="$_dc_f"
      return 0
    fi
  done
  return 1
}

dev_toolkit_core() {
  if dev_setting toolkit_core SPINE_TOOLKIT_CORE; then
    if [ "$DEV_SETTING_SOURCE" = SPINE_TOOLKIT_CORE ]; then
      printf '%s\n' "$DEV_SETTING_VALUE"
    else
      case "$DEV_SETTING_VALUE" in
        /*) printf '%s\n' "$DEV_SETTING_VALUE" ;;
        *) printf '%s\n' "$_dev_conf_root/$DEV_SETTING_VALUE" ;;
      esac
    fi
  else
    printf '%s\n' "$_dev_conf_root/../spine-toolkit"
  fi
  return 0
}
