//! One private OpenSSH master per Herdr process, shared by its dev UI attachments.
use std::collections::{BTreeMap, BTreeSet};
use std::io::{self, BufRead, BufReader, Read, Write};
use std::os::fd::OwnedFd;
use std::os::unix::{fs::DirBuilderExt, net::UnixStream};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::{mpsc, Arc, Mutex, Weak};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

const EXCLUDE: &[u16] = include!("excluded_ports.in");
const INTERVAL: Duration = Duration::from_secs(1);
const DEADLINE: Duration = Duration::from_secs(15);
// Linux shows addresses in host byte order on the x86_64 VM. Only report
// listeners owned by the login uid. EOF on stdin also terminates the remote loop.
const WATCH: &str = r#"uid=$(id -u) || exit 1
set -- /proc/net/tcp
if test -r /proc/net/tcp6; then set -- "$@" /proc/net/tcp6; fi
while read -r tick; do
  awk -v u="$uid" 'BEGIN {printf "ports:"}
    $4 == "0A" && $8 == u {printf " %s", $2}
    END {print ""}' "$@" || exit 1
done"#;

type Ports = BTreeMap<u16, &'static str>;

fn snapshot(line: &str, exclude: &[u16]) -> io::Result<Ports> {
    let mut ports = Ports::new();
    let body = line
        .strip_prefix("ports:")
        .ok_or(io::ErrorKind::InvalidData)?;
    for item in body.split_ascii_whitespace() {
        let (addr, hex) = item.split_once(':').ok_or(io::ErrorKind::InvalidData)?;
        let port = u16::from_str_radix(hex, 16).map_err(|_| io::ErrorKind::InvalidData)?;
        if port < 1024 || exclude.contains(&port) {
            continue;
        }
        match addr {
            "0100007F" | "00000000" => {
                ports.insert(port, "127.0.0.1");
            }
            "00000000000000000000000001000000" | "00000000000000000000000000000000" => {
                ports.entry(port).or_insert("[::1]");
            }
            _ => (),
        }
    }
    Ok(ports)
}

pub(super) struct Guard(#[allow(dead_code)] Arc<mpsc::Sender<()>>);
static OWNER: Mutex<Weak<mpsc::Sender<()>>> = Mutex::new(Weak::new());

pub(super) fn start(target: &str) -> Option<Guard> {
    if target != "dev" {
        return None;
    }
    let mut owner = OWNER.lock().ok()?;
    if let Some(sender) = owner.upgrade() {
        return Some(Guard(sender));
    }
    let (tx, stop) = mpsc::channel();
    std::thread::Builder::new()
        .name("herdr-dev-ports".into())
        .spawn(move || {
            while stop.try_recv() == Err(mpsc::TryRecvError::Empty) {
                match run(&stop) {
                    Ok(()) => break,
                    Err(error) => tracing::warn!(%error, "dev port forwarding interrupted"),
                }
                if stop.recv_timeout(Duration::from_secs(5)) != Err(mpsc::RecvTimeoutError::Timeout)
                {
                    break;
                }
            }
        })
        .inspect_err(|error| tracing::warn!(%error, "cannot start dev port forwarding"))
        .ok()?;
    let sender = Arc::new(tx);
    *owner = Arc::downgrade(&sender);
    Some(Guard(sender))
}

struct Master {
    directory: PathBuf,
    child: Option<Child>,
}

impl Drop for Master {
    fn drop(&mut self) {
        if let Some(child) = self.child.as_mut() {
            let _ = child.kill();
            let _ = child.wait();
        }
        let _ = std::fs::remove_file(self.directory.join("ctl"));
        let _ = std::fs::remove_dir(&self.directory);
    }
}

fn control(
    socket: &Path,
    op: &str,
    port: u16,
    host: &str,
    stop: &mpsc::Receiver<()>,
) -> io::Result<bool> {
    let spec = format!("127.0.0.1:{port}:{host}:{port}");
    // Never inherit extra LocalForward entries or touch Herdr's shared master.
    let mut child = Command::new("ssh")
        .args(["-F", "/dev/null", "-S"])
        .arg(socket)
        .args([
            "-O",
            op,
            "-o",
            "ExitOnForwardFailure=yes",
            "-L",
            &spec,
            "dev",
        ])
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()?;
    let start = Instant::now();
    loop {
        if let Some(status) = child.try_wait()? {
            return Ok(status.success());
        }
        if start.elapsed() >= DEADLINE
            || stop.recv_timeout(Duration::from_millis(10)) != Err(mpsc::RecvTimeoutError::Timeout)
        {
            let _ = child.kill();
            let _ = child.wait();
            return Err(io::ErrorKind::TimedOut.into());
        }
    }
}

fn run(stop: &mpsc::Receiver<()>) -> io::Result<()> {
    let nonce = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_nanos();
    let directory = PathBuf::from(format!("/tmp/herdr-ports-{}-{nonce}", std::process::id()));
    std::fs::DirBuilder::new().mode(0o700).create(&directory)?;
    let mut master = Master {
        directory,
        child: None,
    };
    let socket = master.directory.join("ctl");
    let (rx, tx) = UnixStream::pair()?;
    rx.set_read_timeout(Some(Duration::from_millis(200)))?;
    let mut reader = BufReader::new(rx);
    let mut command = Command::new("ssh");
    #[cfg(target_os = "macos")]
    command.args([
        "-o",
        "IdentityAgent=\"~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock\"",
    ]);
    let mut ssh = command
        .args(["-T", "-M", "-S"])
        .arg(&socket)
        .args([
            "-o",
            "BatchMode=yes",
            "-o",
            "ConnectTimeout=10",
            "-o",
            "ControlPersist=no",
            "-o",
            "ForwardAgent=no",
            "-o",
            "ClearAllForwardings=yes",
            "-o",
            "GatewayPorts=no",
            "-o",
            "ServerAliveInterval=10",
            "-o",
            "ServerAliveCountMax=2",
            "dev",
            WATCH,
        ])
        .stdin(Stdio::piped())
        .stdout(Stdio::from(OwnedFd::from(tx)))
        .stderr(Stdio::null())
        .spawn()?;
    let mut input = ssh.stdin.take().unwrap();
    master.child = Some(ssh);
    let mut active = Ports::new();
    let mut failed = BTreeSet::new();
    loop {
        input.write_all(b"sync\n")?;
        let start = Instant::now();
        let mut line = Vec::new();
        const LIMIT: usize = 8 * 1024 * 1024;
        loop {
            if stop.try_recv() != Err(mpsc::TryRecvError::Empty) {
                return Ok(());
            }
            if start.elapsed() >= DEADLINE {
                return Err(io::ErrorKind::TimedOut.into());
            }
            match (&mut reader)
                .take((LIMIT - line.len()) as u64)
                .read_until(b'\n', &mut line)
            {
                Ok(0) => return Err(io::ErrorKind::UnexpectedEof.into()),
                Ok(_) if line.ends_with(b"\n") => break,
                Ok(_) => return Err(io::ErrorKind::InvalidData.into()),
                Err(e)
                    if matches!(
                        e.kind(),
                        io::ErrorKind::TimedOut | io::ErrorKind::WouldBlock
                    ) =>
                {
                    continue
                }
                Err(e) => return Err(e),
            }
        }
        let wanted = snapshot(
            std::str::from_utf8(&line).map_err(|_| io::ErrorKind::InvalidData)?,
            EXCLUDE,
        )?;
        failed.retain(|p| wanted.contains_key(p));
        for (&port, &host) in &active {
            if wanted.get(&port) != Some(&host) && !control(&socket, "cancel", port, host, stop)? {
                return Err(io::Error::other("failed to remove dev forward"));
            }
        }
        active.retain(|p, host| wanted.get(p) == Some(host));
        for (port, host) in wanted {
            if active.contains_key(&port) {
                continue;
            }
            if control(&socket, "forward", port, host, stop)? {
                active.insert(port, host);
                failed.remove(&port);
            } else if failed.insert(port) {
                tracing::warn!(port, "cannot bind dev localhost forward; retrying");
            }
        }
        if stop.recv_timeout(INTERVAL) != Err(mpsc::RecvTimeoutError::Timeout) {
            return Ok(());
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn only_dev_ui_is_eligible() {
        for target in ["other", "dev2", "root@dev", "dev.example.org"] {
            assert!(start(target).is_none());
        }
    }
    #[test]
    fn filter_and_deduplicate() {
        let actual = snapshot("ports: 0100007F:03FF 00000000:0400 0100007F:1538 0100000A:1337 00000000000000000000000001000000:FFFF 00000000000000000000000000000000:0400", &[5432]).unwrap();
        assert_eq!(actual, Ports::from([(1024, "127.0.0.1"), (65535, "[::1]")]));
        assert!(snapshot("ports: 0100007F:zzz", &[]).is_err());
        assert!(snapshot("ports:", &[]).unwrap().is_empty());
    }
}
