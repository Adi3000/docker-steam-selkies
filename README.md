# Docker Steam Selkies

A Steam-in-a-container image built on the [Selkies base image](https://github.com/selkies-project/selkies). Selkies streams the Linux desktop to a web browser over HTTPS, so you can use Steam remotely without a separate streaming client.

The image is currently built for `amd64`. It installs Steam, GE-Proton, and tools for launching non-Steam Linux and Windows programs. Selkies provides the desktop, browser-streaming server, audio, input, and GPU plumbing.

## Build

With Docker:

```bash
docker build --platform=linux/amd64 -t steam-selkies:local .
```

With Podman:

```bash
podman build --arch amd64 -t steam-selkies:local .
```

## Run

Create a directory to keep the Steam home directory between container recreations, then start the container:

```bash
mkdir -p ./steam-home

docker run -d \
  --name steam-selkies \
  --init \
  --shm-size=2g \
  -p 8080:8080/tcp \
  -v "$PWD/steam-home:/home/ubuntu" \
  -e PASSWD='change-this-password' \
  steam-selkies:local
```

Open **https://localhost:8080** on the Docker host, or replace `localhost` with its address to connect from another device. Selkies uses a self-signed certificate by default; accept the browser warning for a trusted, private deployment. Set a non-default password before allowing other people to reach the session.

The Selkies login user is `ubuntu`; `PASSWD` sets its password. Use a strong password and put the service behind an appropriately secured reverse proxy before exposing it beyond a trusted network.

### Port

For Selkies' default WebSocket transport, publish **TCP port 8080**. This single port serves the browser interface and the stream; the default setup does not require separate Sunshine, Moonlight, or game-streaming UDP ports.

WebRTC is an optional Selkies transport and has different network requirements. If you enable it, follow the current [Selkies firewall guide](https://docs.selkies.io/latest/firewall/) rather than opening extra ports speculatively.

### GPU acceleration (optional)

The container can run without a passed-through GPU, using software rendering. For Intel or AMD graphics, pass the DRM devices and, if needed, the host render-node group:

```bash
--device /dev/dri \
--group-add "$(stat -c %g /dev/dri/renderD128)"
```

For NVIDIA, use the NVIDIA Container Toolkit and Docker's GPU option:

```bash
--gpus all
```

GPU setup varies by driver, host, and runtime. See Selkies' [Getting Started guide](https://docs.selkies.io/latest/start/) for current device and driver requirements. Avoid running the container with broad privileges just to make GPU access work.

## Steam options

### Big Picture

Set `STEAM_BIG_PICTURE=true` to start Steam in Big Picture mode:

```bash
-e STEAM_BIG_PICTURE=true
```

The Steam wrapper recognizes `true` case-insensitively and adds Steam's `-bigpicture` argument.

### Steam UI language

The wrapper maps the language prefix from `LANG` (or, only when `LANG` is empty or unset, `LANGUAGE`) to Steam's UI language option:

| Prefix | Steam UI language |
| --- | --- |
| `fr` | French |
| `de` | German |
| `es` | Spanish |
| `it` | Italian |
| `pt` | Portuguese |
| `ru` | Russian |

For example, to request the French Steam UI:

```bash
-e LANG=fr_FR.UTF-8 \
-e LANGUAGE=fr
```

`LANG` takes precedence when it is set, so setting `LANGUAGE=fr` alone will not override a non-empty `LANG`. If the selected value does not begin with one of the prefixes above, the wrapper does not add a Steam language argument and Steam uses its normal default. This option selects Steam's UI language; it is separate from Selkies and desktop locale configuration.

## Launching non-Steam programs

The `non-steam-request` command asks the `non-steam-daemon` service to launch a program. The service starts with the container, listens on a local Unix socket, and runs requested programs as the container's `ubuntu` user (UID/GID `1000`). No network port needs to be opened for this service.

```text
non-steam-request <linux|proton> <executable> [install-dir]
```

- **`linux`** runs a Linux executable directly.
- **`proton`** runs a Windows executable using the bundled GE-Proton installation (`/opt/GE-Proton/proton run`).
- **`install-dir`** is optional. It becomes the program's working directory; when omitted, the executable's parent directory is used.

Examples:

```bash
non-steam-request linux /home/ubuntu/Games/native-game/run.sh
non-steam-request proton /home/ubuntu/Games/windows-game/game.exe /home/ubuntu/Games/windows-game
```

The executable and install directory must exist and be accessible to the `ubuntu` user. The command prints the launched process ID and stays attached until that process exits. In Proton mode, `proton.sh` sets `STEAM_COMPAT_INSTALL_PATH` to the install directory. It defaults `STEAM_COMPAT_CLIENT_INSTALL_PATH` to `$HOME` and `STEAM_COMPAT_DATA_PATH` to `$HOME/.config/proton/prefix` only when those variables are not already set.

The daemon socket defaults to `/run/non-steam-daemon.sock`, with `/tmp/non-steam-daemon.sock` as a fallback. Set `NON_STEAM_DAEMON_SOCKET` if a different socket path is needed.

## Steam sandbox fallback

Steam uses Bubblewrap (`bwrap`) when the host permits its user-namespace operations. The wrapper checks whether Bubblewrap works at startup. If it does not, it falls back to the bundled [proot-next](https://github.com/selkies-project/proot-next) through a lightweight `bwrap` compatibility link and adds Steam's `-no-cef-sandbox` option. The fallback can have different performance and isolation characteristics from Bubblewrap.

To try Bubblewrap instead, the wrapper's startup message suggests allowing the required syscalls with Docker's `--security-opt seccomp=unconfined`; on Debian or Ubuntu hosts, AppArmor may also need `--security-opt apparmor=unconfined`. These options weaken container confinement. Use them only when appropriate for your host and deployment; they are not required for the Proot-Next fallback.

## Selkies documentation

This image follows the Selkies base-container model. Selkies' documentation is the source of truth for browser streaming, authentication, certificates, GPU setup, transport modes, settings, and troubleshooting:

- [Selkies documentation](https://docs.selkies.io/)
- [Getting Started](https://docs.selkies.io/latest/start/)
- [Base Container](https://docs.selkies.io/latest/components/base-image/)
- [Usage](https://docs.selkies.io/latest/usage/)
- [Settings reference](https://docs.selkies.io/latest/settings/)
- [Firewall and WebRTC](https://docs.selkies.io/latest/firewall/)
- [Troubleshooting and FAQs](https://docs.selkies.io/latest/faq/)

## Inspiration and related projects

- [linuxserver/docker-steam](https://github.com/linuxserver/docker-steam) was an inspiration for running Steam in a browser-streamed container and for the Bubblewrap/Proot fallback approach. This repository is a separate image built on the Selkies Project base image.
- [Selkies Project](https://github.com/selkies-project/selkies) provides the streaming platform and base container.
- [proot-next](https://github.com/selkies-project/proot-next) is used here as a lightweight userspace fallback when Bubblewrap cannot run in the container.
