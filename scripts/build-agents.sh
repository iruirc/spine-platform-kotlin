#!/usr/bin/env bash
set -euo pipefail

# Builds agents/<name>.md from every agents-src/validators/<name>.md.
#
# An agent is a static file: the host has no include for it, so a rule the validators share would be
# written out in each. The rule lives once, in agents-src/validators/shared/<fragment>.md, and a
# source takes it in with a block that starts at the beginning of a line:
#
#   <!-- include: plain-rule -->
#
#   <!-- include: rule-with-slots
#   app: the server module
#   note:
#   -->
#
# The fragment replaces the block, final newline included. `{{app}}` in it becomes the value of `app`:
# the rest of the line after `app: `, untouched, possibly empty. A fragment includes nothing itself.
# The built files stay in git, because the plugin is installed straight from it, and carry no mark:
# they are an agent's instructions. Edit the source or the fragment, never the built file.
#
# Usage: scripts/build-agents.sh [--check]
#   (no flag)  write every built file that differs from its source
#   --check    write nothing; list the files that differ or are missing
#
# Exit: 0 in sync (or written), 1 --check found a difference, 2 usage or an error in the sources. On
# 2 nothing is written: everything is built before the first file is touched.

cd "$(dirname "$0")/.."

usage() { echo "usage: scripts/build-agents.sh [--check]" >&2; exit 2; }
[ $# -le 1 ] || usage
mode=write
case "${1:-}" in
  "") ;;
  --check) mode=check ;;
  *) usage ;;
esac

python3 - "$mode" <<'PY'
import glob, os, re, sys

mode = sys.argv[1]
SRC = 'agents-src/validators'
SHARED = f'{SRC}/shared'
MARK = '<!-- include'
OPEN = re.compile(r'<!-- include: ([a-z0-9-]+)( -->)?')
VALUE = re.compile(r'([a-z0-9_]+):(?: (.*))?')
SLOT = re.compile(r'\{\{([a-z0-9_]+)\}\}')

errors = []

def error(path, reason):
    errors.append(f'build-agents: {path}: {reason}')

def read(path):
    with open(path, encoding='utf-8', newline='') as f:
        return f.read()

fragments, used = {}, set()
for path in sorted(glob.glob(f'{SHARED}/*.md')):
    text = read(path)
    fragments[os.path.basename(path)[:-3]] = text
    if any(line.startswith(MARK) for line in text.split('\n')):
        error(path, 'include inside a fragment')
    if not text.endswith('\n'):
        error(path, 'no newline at the end')

def fill(path, name, values):
    """The fragment with its slots filled, or '' after an error."""
    used.add(name)
    if name not in fragments:
        error(path, f"no fragment '{name}'")
        return ''
    slots = set(SLOT.findall(fragments[name]))
    for slot in sorted(slots - values.keys()):
        error(path, f"slot '{slot}' has no value")
    for slot in sorted(values.keys() - slots):
        error(path, f"'{slot}' is not a slot of '{name}'")
    return SLOT.sub(lambda m: values.get(m.group(1), ''), fragments[name])

def build(path):
    out, lines, i = [], read(path).split('\n'), 0
    while i < len(lines):
        line, at = lines[i], i + 1
        i += 1
        if not line.startswith(MARK):
            out.append(line + ('\n' if i < len(lines) else ''))
            continue
        m = OPEN.fullmatch(line)
        if not m:
            error(path, f'unreadable include, line {at}: {line}')
            continue
        values = {}
        if not m.group(2):
            while i < len(lines) and lines[i] != '-->' and not lines[i].startswith(MARK):
                v = VALUE.fullmatch(lines[i])
                if not v:
                    # The empty string after the last newline is the end of the file, not a line.
                    if i < len(lines) - 1 or lines[i]:
                        error(path, f'unreadable include, line {i + 1}: {lines[i]}')
                elif v.group(1) in values:
                    error(path, f"'{v.group(1)}' is given twice")
                else:
                    values[v.group(1)] = v.group(2) or ''
                i += 1
            if i == len(lines) or lines[i] != '-->':
                error(path, f'include is not closed, line {at}')
                used.add(m.group(1))
                continue
            i += 1
        out.append(fill(path, m.group(1), values))
    text = ''.join(out)
    if '{{' in text:
        error(path, '{{ left in the text')
    # A misspelled or indented include is no include: without this the agent would lose the rule.
    if re.search(r'<!--\s*include', text):
        error(path, 'an include is left in the text')
    return text

sources = sorted(glob.glob(f'{SRC}/*.md'))
if not sources:
    error(SRC, 'no sources')
built = {f'agents/{os.path.basename(path)}': build(path) for path in sources}
for name in sorted(fragments.keys() - used):
    error(f'{SHARED}/{name}.md', 'is included nowhere')
if errors:
    print('\n'.join(errors), file=sys.stderr)
    sys.exit(2)

plan = [p for p, text in built.items() if not os.path.exists(p) or read(p) != text]
if mode == 'check':
    for path in plan:
        why = 'differs from its source' if os.path.exists(path) else 'is missing'
        print(f'{path}: {why} — run scripts/build-agents.sh')
    sys.exit(1 if plan else 0)
for path in plan:
    with open(path, 'w', encoding='utf-8', newline='') as f:
        f.write(built[path])
    print(f'built {path}')
print(f'built {len(plan)} of {len(built)}')
PY
