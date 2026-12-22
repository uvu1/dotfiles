import os, socket, subprocess, sys, time, fcntl
from pathlib import Path
from urllib.parse import urlsplit

SOCK = f'/run/user/{os.getuid()}/dev-browser.sock'
LIMIT = 16384

def valid(s):
    if not s or len(s) > LIMIT or not s.isascii() or not s.isprintable() or ' ' in s or '\\' in s or '"' in s:
        return False
    try:
        u = urlsplit(s)
        return u.scheme in ('https', 'http') and bool(u.hostname) and u.username is None and u.port != 0
    except ValueError:
        return False

def submit(url):
    if not valid(url):
        sys.exit('Only HTTP(S) URLs are supported')
    with socket.socket(socket.AF_UNIX) as sock:
        sock.settimeout(15)
        sock.connect(SOCK)
        sock.sendall(url.encode() + b'\n')
        if sock.recv(1) != b'1':
            sys.exit('Local browser did not accept the URL')

def serve():
    os.umask(0o077)
    with open(SOCK + '.lock', 'a') as lock, socket.socket(socket.AF_UNIX) as server:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        Path(SOCK).unlink(missing_ok=True)
        server.bind(SOCK)
        server.listen(4)
        import select
        while True:
            ready = select.select([server, sys.stdin], [], [])[0]
            if sys.stdin in ready:
                return
            conn, _ = server.accept()
            with conn:
                conn.settimeout(3)
                try:
                    line = conn.makefile('rb').readline(LIMIT + 2)
                    if not line.endswith(b'\n') or not valid(line[:-1].decode('ascii')):
                        continue
                    sys.stdout.buffer.write(line)
                    sys.stdout.buffer.flush()
                    reply = sys.stdin.buffer.readline(3)
                    if not reply:
                        return
                    conn.sendall(reply[:1])
                except (OSError, UnicodeError):
                    continue

def client():
    cmd = [str(Path.home()/'.nix-profile/bin/ssh'), '-T', '-oBatchMode=yes', '-oForwardAgent=no',
           '-oClearAllForwardings=yes', '-oServerAliveInterval=15', '-oServerAliveCountMax=2',
           '-oConnectTimeout=8', 'dev', 'dev-browser-serve']
    last = 0
    with subprocess.Popen(cmd, stdin=subprocess.PIPE, stdout=subprocess.PIPE) as ssh:
        while True:
            line = ssh.stdout.readline(LIMIT + 2)
            if not line or not line.endswith(b'\n'):
                return
            ok = False
            try:
                url = line[:-1].decode('ascii')
                if valid(url) and time.monotonic() - last >= 1:
                    last = time.monotonic()
                    result = subprocess.run([str(Path.home()/'.local/bin/xdg-open'), url],
                        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10)
                    ok = result.returncode == 0
            except (UnicodeError, OSError, subprocess.TimeoutExpired):
                pass
            ssh.stdin.write(b'1\n' if ok else b'0\n')
            ssh.stdin.flush()

if __name__ == '__main__':
    if sys.argv[1:] == ['client']:
        client()
    elif sys.argv[1:] == ['serve']:
        serve()
    elif len(sys.argv) == 3 and sys.argv[1] == 'open':
        try:
            submit(sys.argv[2])
        except OSError:
            sys.exit('Browser bridge unavailable; check dev-browser.service on WSL')
    else:
        sys.exit(2)
