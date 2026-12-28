#!/usr/bin/env python3
import json
import os
import socket
import socketserver
import subprocess
import sys
import stat

SOCKET_ENV = "NON_STEAM_DAEMON_SOCKET"
DEFAULT_SOCKET = "/run/non-steam-daemon.sock"
FALLBACK_SOCKET = "/tmp/non-steam-daemon.sock"
PROTON = os.environ.get("PROTON_SH", "/usr/local/bin/proton.sh")
UID = 1000
GID = 1000



def choose_socket():
    explicit = os.environ.get(SOCKET_ENV)
    if explicit:
        return explicit
    for path in (DEFAULT_SOCKET, FALLBACK_SOCKET):
        parent = os.path.dirname(path)
        if os.path.isdir(parent) and os.access(parent, os.W_OK | os.X_OK):
            return path
    raise SystemExit(f"non-steam-daemon: no writable socket directory (tried {DEFAULT_SOCKET}, {FALLBACK_SOCKET})")


def remove_stale(path):
    if not os.path.exists(path):
        return
    if not stat.S_ISSOCK(os.stat(path).st_mode):
        os.unlink(path)
        return
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as probe:
            probe.settimeout(1)
            probe.connect(path)
        print(f"non-steam-daemon: already running on {path}", flush=True)
        sys.exit(0)
    except OSError:
        os.unlink(path)


def within(path, roots):
    return any(path == root or path.startswith(root.rstrip("/") + "/") for root in roots)


class Handler(socketserver.BaseRequestHandler):
    def reply(self, message):
        self.request.sendall((message + "\n").encode())

    def handle(self):
        self.request.settimeout(5)
        try:
            line = self.request.recv(65536).splitlines()[0]
            request = json.loads(line.decode())
            mode = str(request["mode"])
            exe = os.path.realpath(str(request["exe"]))
            install = os.path.realpath(str(request.get("install") or os.path.dirname(exe)))
        except Exception as exc:
            self.reply(f"ERR invalid request: {exc}")
            return
        if mode not in ("proton", "linux"):
            self.reply(f"ERR unsupported mode: {mode}")
            return
        if not os.path.isfile(exe):
            self.reply(f"ERR executable not found: {exe}")
            return
        if not os.path.isdir(install):
            self.reply(f"ERR install directory not found: {install}")
            return

        env = os.environ.copy()
        command = [PROTON, exe, install] if mode == "proton" else [exe]

        try:
            proc = subprocess.Popen(
                command,
                env=env,
                cwd=install,
                start_new_session=True,
            )
        except OSError as exc:
            self.reply(f"ERR failed to start {mode} executable: {exc}")
            return
        self.reply(f"{proc.pid}")


class Server(socketserver.ThreadingUnixStreamServer):
    daemon_threads = True


def main():
    path = choose_socket()
    remove_stale(path)
    server = Server(path, Handler)
    if os.geteuid() == 0:
        os.chown(path, UID, GID)
        os.chmod(path, 0o660)
        os.setgroups([])
        os.setgid(GID)
        os.setuid(UID)
    print(f"non-steam-daemon: listening on {path}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
