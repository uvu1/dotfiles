"""Append remaining quotas to ccstatusline, wrapping them as a group."""

import json
import os
import re
import subprocess
import sys
import unicodedata


def remaining(label, value):
    percent = round(value)
    color = 31 if percent <= 10 else 33 if percent <= 20 else 36
    return f'\033[{color}m{label} {percent}%\033[0m'


def width(text):
    plain = re.sub(r'\033\[[0-9;]*m', '', text)
    return sum(2 if unicodedata.east_asian_width(c) in 'WF' else 1
               for c in plain if not unicodedata.combining(c))


def main():
    payload = sys.stdin.buffer.read()
    data = json.loads(payload)
    cwd = (data.get('workspace') or {}).get('current_dir') or data.get('cwd')
    header = subprocess.check_output(['ccstatusline'], input=payload, cwd=cwd).decode().strip()
    limits = data.get('rate_limits') or {}
    fields = []
    for key, label in [('five_hour', '5h'), ('seven_day', '7d')]:
        used = (limits.get(key) or {}).get('used_percentage')
        if used is not None:
            fields.append(remaining(label, 100 - used))
    context = (data.get('context_window') or {}).get('remaining_percentage')
    if context is not None:
        fields.append(remaining('ctx', context))

    quotas = ' · '.join(fields)
    columns = int(os.environ.get('COLUMNS') or 80)
    separator = ' · ' if width(header) + 3 + width(quotas) <= columns - 4 else '\n'
    print(separator.join(filter(None, [header, quotas])))


if __name__ == '__main__':
    main()
