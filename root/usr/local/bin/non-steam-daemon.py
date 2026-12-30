#!/usr/bin/env python3
import json
import os
import socket
import socketserver
import subprocess
import sys
import stat
import time

SOCKET_ENV = "NON_STEAM_DAEMON_SOCKET"
DEFAULT_SOCKET = "/run/non-steam-daemon.sock"
FALLBACK_SOCKET = "/tmp/non-steam-daemon.sock"
RCLONE_INSTALL = "/usr/local/bin/rclone-install"
GAMES_INSTALL_FOLDER = "/mnt/rclone/games"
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


def desktop_rclone_folder(path):
    """Read the optional X-Rclone-Folder value from a desktop file."""
    in_entry = False
    with open(path, encoding="utf-8") as desktop:
        for raw in desktop:
            line = raw.strip()
            if line == "[Desktop Entry]":
                in_entry = True
            elif line.startswith("["):
                in_entry = False
            elif in_entry and line.startswith("X-Rclone-Folder="):
                return line.split("=", 1)[1].strip() or None
    return None


def check_installed_folder(rclone_folder):
    """Start installation and wait for its marker file to appear."""
    if not rclone_folder:
        return

    target_dir = os.path.join(GAMES_INSTALL_FOLDER, rclone_folder)
    installed = os.path.join(target_dir, ".installed")
    if os.path.isfile(installed):
        return

    installer = subprocess.Popen([RCLONE_INSTALL, rclone_folder])
    while not os.path.isfile(installed):
        return_code = installer.poll()
        if return_code is not None and return_code != 0:
            raise subprocess.CalledProcessError(return_code, installer.args)
        time.sleep(1.0)


class Handler(socketserver.BaseRequestHandler):
    def reply(self, message):
        self.request.sendall((message + "\n").encode())

    def handle(self):
        self.request.settimeout(5)
        try:
            line = self.request.recv(65536).splitlines()[0]
            request = json.loads(line.decode())
            desktop = os.path.realpath(str(request["desktop"]))
        except Exception as exc:
            self.reply(f"ERR invalid request: {exc}")
            return
        if not os.path.isfile(desktop):
            self.reply(f"ERR desktop file not found: {desktop}")
            return

        env = os.environ.copy()
        try:
            rclone_folder = desktop_rclone_folder(desktop)
            check_installed_folder(rclone_folder)
            command = ["gio", "launch", desktop]
            cwd = os.path.dirname(desktop)
        except (OSError, RuntimeError, UnicodeError) as exc:
            self.reply(f"ERR cannot read desktop metadata: {exc}")
            return
        except subprocess.CalledProcessError as exc:
            self.reply(f"ERR rclone copy failed with exit code {exc.returncode}")
            return

        try:
            proc = subprocess.Popen(
                command,
                env=env,
                cwd=cwd,
                start_new_session=True,
            )
        except OSError as exc:
            self.reply(f"ERR failed to start desktop application: {exc}")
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
