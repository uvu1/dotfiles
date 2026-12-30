"""Local-only configuration and cache management for one KWallet encryption key."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile


def encryption_keys(gpg):
    listing = subprocess.check_output([
        gpg, '--batch', '--with-colons', '--with-keygrip', '--list-secret-keys',
    ], text=True)
    keys = {}
    key_id = None
    for line in listing.splitlines():
        fields = line.split(':')
        if fields[0] in ('sec', 'ssb'):
            # Lowercase e means this key itself can decrypt, not just a subkey.
            local = fields[14] == '+' and fields[1] not in ('r', 'd', 'e', 'i')
            key_id = fields[4] if local and 'e' in fields[11] else None
        elif fields[0] == 'grp' and key_id and re.fullmatch('[0-9A-F]{40}', fields[9]):
            keys[fields[9]] = key_id
            key_id = None
    return keys


def valid_reference(value):
    return isinstance(value, str) and re.fullmatch(r'op://[^/\r\n]+/[^/\r\n]+/[^\r\n]+', value)


def select_account(op, number=None):
    accounts = json.loads(subprocess.check_output([op, 'account', 'list', '--format', 'json']))
    if number is None:
        for i, account in enumerate(accounts, 1):
            print(f"{i}: {account['url']} ({account['email']})")
        number = int(input('1Password account number: '))
    if not 1 <= number <= len(accounts):
        raise SystemExit('Invalid account number.')
    return accounts[number - 1]['user_uuid']


def save(path, settings):
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=path.parent) as tmp:
        target = Path(tmp) / 'config.json'
        target.write_text(json.dumps(settings))
        target.chmod(0o600)
        target.replace(path)


def setup(path, keys, op):
    if not keys:
        raise SystemExit('No local GPG encryption key found. Check Kleopatra first.')
    for index, key_id in enumerate(keys.values(), 1):
        print(f'{index}: GPG encryption key {key_id}')
    choice = input('KWallet key number [1]: ').strip() or '1'
    if not choice.isdecimal() or not 1 <= int(choice) <= len(keys):
        raise SystemExit('Invalid key number.')
    grip = list(keys)[int(choice) - 1]
    ref = input('1Password field reference (op://vault/item/field, NOT the passphrase): ').strip()
    if not valid_reference(ref):
        raise SystemExit('Expected an op:// field reference.')
    save(path, {'keygrip': grip, 'reference': ref, 'account': select_account(op)})
    print('Saved references only. Run: systemctl --user start kwallet-gpg.service')


def open_wallet(busctl):
    def call(method, *params):
        result = subprocess.check_output([
            busctl, '--user', '--json=short', '--timeout=45s', 'call', 'org.kde.kwalletd6',
            '/modules/kwalletd6', 'org.kde.KWallet', method, *params,
        ], timeout=50)
        return json.loads(result)['data'][0]

    name = call('localWallet')
    if call('isOpen', 's', name):
        return
    if name not in call('wallets'):
        raise SystemExit('Local KWallet does not exist.')
    if call('open', 'sxs', name, '0', 'kwallet-gpg') < 0 or not call('isOpen', 's', name):
        raise SystemExit('KWallet did not open. Check the selected encryption key.')


def refresh(op, reference, preset, grip, account):
    # No shell, secret arguments, environment variables, log output or disk cache.
    command = [op, 'read', '--no-newline', reference]
    if account:
        command.extend(['--account', account])
    result = subprocess.run(command, stdin=subprocess.DEVNULL,
                            stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, timeout=100)
    if result.returncode or not result.stdout or b'\n' in result.stdout or b'\r' in result.stdout or b'\0' in result.stdout:
        raise SystemExit('1Password read failed or field is not a single-line passphrase. Check desktop approval and field reference.')
    subprocess.run([preset, '--preset', grip], input=result.stdout + b'\n', check=True,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10)


def main():
    parser = argparse.ArgumentParser(prog='kwallet-gpg')
    parser.add_argument('bin', type=Path, help=argparse.SUPPRESS)
    parser.add_argument('op', help=argparse.SUPPRESS)
    parser.add_argument('busctl', help=argparse.SUPPRESS)
    parser.add_argument('action', choices=['setup', 'account', 'login', 'refresh', 'forget'])
    args = parser.parse_args()
    path = Path(os.environ.get('XDG_CONFIG_HOME', Path.home() / '.config')) / 'kwallet-gpg/config.json'
    keys = encryption_keys(args.bin / 'gpg')
    if args.action == 'setup':
        setup(path, keys, args.op)
        return
    if not path.is_file() or path.stat().st_mode & 0o077:
        raise SystemExit('Run kwallet-gpg setup to create a private configuration.')
    settings = json.loads(path.read_text())
    grip = settings['keygrip']
    if grip not in keys or not valid_reference(settings['reference']):
        raise SystemExit('Key or field reference no longer valid. Run kwallet-gpg setup.')
    preset = args.bin / 'gpg-preset-passphrase'
    if args.action == 'account':
        settings['account'] = select_account(args.op)
        save(path, settings)
    elif args.action == 'forget':
        reply = subprocess.check_output([
            args.bin / 'gpg-connect-agent', f'CLEAR_PASSPHRASE --mode=normal {grip}', '/bye',
        ], text=True, timeout=10)
        if not reply.strip().endswith('OK'):
            raise SystemExit('Could not clear the selected cache entry.')
    else:
        refresh(args.op, settings['reference'], preset, grip, settings.get('account'))
        if args.action == 'login':
            open_wallet(args.busctl)


if __name__ == '__main__':
    try:
        main()
    except (subprocess.SubprocessError, OSError, ValueError, KeyError):
        raise SystemExit('KWallet GPG operation failed. Check the local configuration and gpg-agent.') from None
