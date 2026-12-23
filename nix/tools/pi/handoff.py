import json
import os
import shutil
import subprocess
import sys
import tempfile
from datetime import datetime
from pathlib import Path

inbox = Path.home() / '.local/state/pi-handoff'


def receive(size):
    inbox.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=inbox) as tmp:
        shutil.copyfileobj(sys.stdin.buffer, tmp)
        if not size or tmp.tell() != size:
            sys.exit('Incomplete session')
        tmp.seek(0)
        if json.loads(tmp.readline()).get('type') != 'session':
            sys.exit('Invalid Pi session')
        for line in tmp:
            if line.strip():
                json.loads(line)
        os.link(tmp.name, tmp.name + '.jsonl')


def label(path):
    with path.open() as stream:
        project = json.loads(next(stream)).get('cwd', '')
        name = first = ''
        for line in stream:
            if not line.strip():
                continue
            entry = json.loads(line)
            if entry['type'] == 'session_info':
                name = entry.get('name')
            msg = entry.get('message', {})
            if not first and msg.get('role') == 'user':
                content = msg.get('content', '')
                first = content if isinstance(content, str) else ' '.join(
                    part.get('text', '') for part in content)
    stamp = datetime.fromtimestamp(path.stat().st_mtime).strftime('%m/%d %H:%M')
    text = f'{stamp}  {project}  {name or first or path.stem}'
    return ''.join(c if c.isprintable() else ' ' for c in text)[:200]


def select():
    paths = sorted(inbox.glob('*.jsonl'), key=lambda p: p.stat().st_mtime, reverse=True)
    if not paths:
        sys.exit('受信した会話はありません')
    rows = [f'{i}\t{label(p)}' for i, p in enumerate(paths)]
    choice = subprocess.run(['fzf', '--no-multi', '--no-sort', '--delimiter=\t',
                             '--with-nth=2..', '--prompt=pi-handoff > '],
                            input='\n'.join(rows), text=True, stdout=subprocess.PIPE,
                            env={**os.environ, 'FZF_DEFAULT_OPTS': '', 'FZF_DEFAULT_OPTS_FILE': ''})
    if choice.returncode in (1, 130):
        return
    choice.check_returncode()
    path = paths[int(choice.stdout.split('\t', 1)[0])]
    os.execlp('pi', 'pi', '--fork', str(path))


if len(sys.argv) == 3 and sys.argv[1] == '--receive':
    receive(int(sys.argv[2]))
elif len(sys.argv) == 1:
    select()
else:
    sys.exit('Usage: pi-handoff')
