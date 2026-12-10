#!/usr/bin/env python3
"""Synchronize owned TOML keys without discarding machine-local settings."""

import argparse
import copy
import json
import os
import subprocess
from pathlib import Path
import tempfile
import tomllib

BEGIN = '# >>> dotfiles:codex-defaults >>> managed by sync-ai-config.sh'
END = '# <<< dotfiles:codex-defaults <<<'


def leaves(data, prefix=()):
    for key, value in data.items():
        path = (*prefix, key)
        if isinstance(value, dict):
            yield from leaves(value, path)
        else:
            yield path, value


def without_managed(data, owned):
    result = copy.deepcopy(data)
    for path in owned:
        node = result
        parents = []
        for key in path[:-1]:
            if not isinstance(node.get(key), dict):
                break
            parents.append((node, key))
            node = node[key]
        else:
            node.pop(path[-1], None)
            for parent, key in reversed(parents):
                if not parent[key]:
                    del parent[key]
    return result


def synchronize(source, target):
    defaults = tomllib.loads(source)
    original = tomllib.loads(target)
    owned = dict(leaves(defaults))
    # Source remains dotted-key-only so local top-level settings stay top-level.
    if any(line.lstrip().startswith('[') for line in source.splitlines()):
        raise ValueError('managed defaults must use dotted keys, not table headers')
    prefixes = {path[:i] for path in owned for i in range(1, len(path))}
    source_comments = {line.strip() for line in source.splitlines() if line.lstrip().startswith('#')}
    body = []
    dotted = []
    context = ()
    table_prefix = ''
    in_managed = False
    pending = ''
    for line in target.splitlines(keepends=True):
        if not pending:
            if line.strip() in (BEGIN, END):
                in_managed = line.strip() == BEGIN
                continue
            if not line.strip() or line.lstrip().startswith('#'):
                if not (in_managed and line.strip() in source_comments):
                    body.append(line)
                continue
        pending += line
        try:
            parsed = tomllib.loads(pending)
        except tomllib.TOMLDecodeError:
            continue  # Multi-line arrays, strings and inline tables are one statement.
        if pending.lstrip().startswith('['):
            context = ()
            node = parsed
            while isinstance(node, dict) and len(node) == 1:
                key, node = next(iter(node.items()))
                context += (key,)
            table_prefix = ''
            if context in prefixes and not pending.lstrip().startswith('[['):
                # [tui] cannot coexist with managed tui.* keys. Keep its unknown
                # fields as dotted keys instead, including their original values.
                table_prefix = pending.strip().split(']', 1)[0][1:].strip() + '.'
            else:
                body.append(pending)
        else:
            paths = {context + path for path, _ in leaves(parsed)}
            if paths & owned.keys():
                if not paths <= owned.keys():
                    raise ValueError('an assignment mixes managed and local keys; split it before syncing')
            else:
                if table_prefix:
                    dotted.append(table_prefix + pending.lstrip())
                else:
                    body.append(pending)
        pending = ''
    if pending:
        raise ValueError('could not safely separate TOML statements')
    local = ''.join(dotted + body).strip()
    result = f'{BEGIN}\n{source.strip()}\n{END}\n'
    if local:
        result += '\n' + local + '\n'
    merged = tomllib.loads(result)
    if without_managed(original, owned) != without_managed(merged, owned):
        raise ValueError('sync would change machine-local settings')
    merged_values = dict(leaves(merged))
    if any(merged_values.get(path) != value for path, value in owned.items()):
        raise ValueError('managed defaults did not match after sync')
    return result


def update_file(target_path, transform, dry_run):
    original = target_path.read_text() if target_path.exists() else ''
    result = transform(original)
    if result == original:
        return
    if dry_run:
        print(f'Would synchronize {target_path.name}')
        return
    target_path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode='w', dir=target_path.parent, prefix='.codex-config-', delete=False) as tmp:
        temporary = Path(tmp.name)
        try:
            tmp.write(result)
            tmp.flush()
            if (target_path.read_text() if target_path.exists() else '') != original:
                raise ValueError('config changed during synchronization; retry')
            os.replace(temporary, target_path)
        finally:
            temporary.unlink(missing_ok=True)


def merge_display_hooks(original, source, claude=False):
    settings = json.loads(original or '{}')
    before = copy.deepcopy(settings)
    script = '~/.claude/hooks/herdr-agent-state.sh' if claude else '~/.codex/herdr-agent-state.sh'
    groups = settings.setdefault('hooks', {}).setdefault('SessionStart', [])
    for group in source['hooks']['SessionStart']:
        hooks = [hook for hook in group['hooks'] if hook.get('command') == f'bash {script} session']
        selected = {**group, 'hooks': hooks}
        if hooks and selected not in groups:
            groups.append(selected)
    if claude:
        settings['statusLine'] = {'type': 'command', 'command': 'ccstatusline'}
    if settings == before:
        return original
    return json.dumps(settings, ensure_ascii=False, indent=2) + '\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--dry-run', action='store_true')
    parser.add_argument('--work', action='store_true')
    parser.add_argument('--defaults', type=Path, help='JSON settings generated by Home Manager')
    args = parser.parse_args()
    if args.defaults:
        defaults = json.loads(args.defaults.read_text())
    else:
        declaration = Path(__file__).with_name('defaults.nix')
        defaults = json.loads(subprocess.check_output(['nix', 'eval', '--json', '--file', declaration]))
    codex = Path(os.environ.get('CODEX_HOME', Path.home() / '.codex'))
    settings = defaults['codex']
    try:
        if args.work:
            settings = {'features': {'hooks': True}, 'tui': {
                key: settings['tui'][key] for key in ('status_line', 'status_line_use_colors')
            }}
            claude = Path(os.environ.get('CLAUDE_CONFIG_DIR', Path.home() / '.claude'))
            for target, config, is_claude in [
                (claude / 'settings.json', defaults['claude'], True),
                (codex / 'hooks.json', defaults['hooks'], False),
            ]:
                update_file(target, lambda original: merge_display_hooks(original, config, is_claude), args.dry_run)
        source = ''.join(
            '.'.join(json.dumps(key) for key in path) + ' = ' + json.dumps(value, ensure_ascii=False) + '\n'
            for path, value in leaves(settings)
        )
        update_file(codex / 'config.toml', lambda original: synchronize(source, original), args.dry_run)
    except (ValueError, TypeError, AttributeError):
        parser.exit(1, 'Cannot safely merge AI settings. Check the local configuration.\n')


if __name__ == '__main__':
    main()
