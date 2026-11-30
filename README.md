# alpine-in-termux

[![KitStudio Project](https://img.shields.io/badge/KitStudio%20Project-GitHub%20Projects-black?style=for-the-badge&logo=github&logoColor=white&labelColor=%232F2F2F)](https://github.com/Kitsuna31?tab=repositories)

## Overview

Small script to set up Alpine Linux under Termux without root (using `proot`).

The installer automatically picks the **newest Alpine stable release** for your CPU, so there is no hardcoded version to go out of date. You can still pin a specific version, see [Options](#options).

---

## Features

- Alpine userspace inside Termux (no root)
- One-shot installer script
- Always fetches the latest stable minirootfs (auto-detected)
- Verifies the download with the official SHA-256 checksum
- Safe extraction: a failed or interrupted install can't leave a half-broken `alpine-fs`
- Re-running the installer is safe (it skips if Alpine is already installed)
- Works from any directory; `startalpine.sh` can be run from anywhere
- Supported CPUs: `aarch64`, `arm` (armv7), `x86_64`, `x86` (i686)

---

## Requirements

- **Termux from [F-Droid](https://f-droid.org/packages/com.termux/) or [GitHub releases](https://github.com/termux/termux-app/releases)**. The Google Play version is outdated and its package repositories no longer work, which causes many of the problems below.
- Internet connection and ~100 MB free storage

---

## Install

1. Update Termux:
   ```
   pkg update && pkg upgrade -y
   ```

2. Install the packages:
   ```
   pkg install -y wget proot git tar
   ```

3. Clone the repo:
   ```
   git clone https://github.com/Kitsuna31/alpine-in-termux.git
   ```

4. Enter the directory:
   ```
   cd alpine-in-termux
   ```

5. Make the installer executable:
   ```
   chmod +x installer.sh
   ```

6. Run the installer:
   ```
   ./installer.sh
   ```
   Press Enter (or `y`) to confirm. Use `./installer.sh -y` to skip the prompt.

7. Start Alpine:
   ```
   ./startalpine.sh
   ```

---

twq1## Usage

Inside Alpine, update the package index and install what you need:

```
apk update
apk upgrade
apk add nano git curl
```

Run a single command without opening a shell:

```
./startalpine.sh apk update
```

Leave Alpine with `exit`.

To use your phone storage inside Alpine, run `termux-setup-storage` in Termux once. It is then available at `/sdcard`.

---

## Options

```
./installer.sh [-y|--yes] [-h|--help]
```

| Option | Description |
| --- | --- |
| `-y`, `--yes` | Don't ask for confirmation (also needed when there is no terminal) |
| `-h`, `--help` | Show help |

Environment variables:

| Variable | Default | Description |
| --- | --- | --- |
| `ALPINE_BRANCH` | `latest-stable` | Release branch, e.g. `v3.22` |
| `ALPINE_VERSION` | newest on the branch | Exact version, e.g. `3.22.8` |
| `ALPINE_MIRROR` | `https://dl-cdn.alpinelinux.org/alpine` | Download mirror |

Example, install a specific branch:

```
ALPINE_BRANCH=v3.22 ./installer.sh -y
```

---

## Uninstall / reinstall

Files extracted by proot can be read-only, so a plain `rm -rf` may fail with `Permission denied`. Fix the permissions first:

```
chmod -R u+rwX alpine-fs
rm -rf alpine-fs startalpine.sh
```

Then run `./installer.sh` again to reinstall. Anything you stored inside `alpine-fs` (including `/root`) is deleted, so back it up first.

---

## Troubleshooting

### `proot error: '/usr/bin/env' not found`

Example output:
```
./startalpine.sh
proot warning: can't sanitize binding "alpine-fs/tmp": No such file or directory
proot warning: can't chdir("/root/.") in the guest rootfs: No such file or directory
proot info: default working directory is now "/"
proot error: '/usr/bin/env' not found (root = /data/data/com.termux/files/home/alpine-fs, cwd = /, $PATH=(null))
fatal error: see proot --help.
```

The rootfs didn't unpack properly (interrupted download or extraction, or an install made with the old version of this script).

Current versions extract into a temporary folder and only rename it when it is complete, and they detect and remove a broken `alpine-fs` automatically. Just update the repo and run the installer again:

```
git pull
./installer.sh -y
```

If it still fails, remove everything as described in [Uninstall / reinstall](#uninstall--reinstall) and run the installer again.

### `wget` fails with linker error

```
CANNOT LINK EXECUTABLE "wget": library "libandroid-posix-semaphore.so" not found: needed by ... libuuid.so in namespace (default)
```

This is a Termux environment problem (partially upgraded packages), not a bug in this script. The installer detects a broken `wget`/`proot`/`tar` and repairs it for you. To do it manually:

```
apt-get update
DEBIAN_FRONTEND=noninteractive \
apt-get upgrade -y \
  -o Dpkg::Options::="--force-confdef" \
  -o Dpkg::Options::="--force-confold"
apt-get install -y libandroid-posix-semaphore
apt-get install -y wget git proot tar
```

Then re-run the installer. If `apt-get update` itself fails, you are probably on the outdated Google Play version of Termux, see [Requirements](#requirements).

### `could not detect the Alpine version` / `download failed`

The installer couldn't reach the mirror (no internet, captive Wi-Fi, mirror down, or a blocked CDN). Check your connection and try again, or use another mirror or a fixed version:

```
ALPINE_MIRROR=https://mirror.example.org/alpine ./installer.sh -y
ALPINE_VERSION=3.22.8 ALPINE_BRANCH=v3.22 ./installer.sh -y
```

### `checksum mismatch`

The download was corrupted. Run `./installer.sh -y` again. Nothing is installed when the checksum fails.

### `unsupported architecture`

Only `aarch64`, `arm`, `x86_64` and `i686` are supported. Check yours with `dpkg --print-architecture`.

### `no terminal for the prompt. Run with -y`

The installer was started without an interactive terminal (for example from a pipe or a script). Run `./installer.sh -y`.

### `proot warning: can't sanitize binding "/sdcard"`

Termux doesn't have storage permission. Run `termux-setup-storage`, allow the permission, then start Alpine again. `startalpine.sh` skips the `/sdcard` bind automatically when it isn't accessible, so this is only a warning on older generated scripts.

### `apk` fails with `temporary error` / cannot resolve hostnames

DNS is not working inside Alpine. The installer writes Google DNS to `alpine-fs/etc/resolv.conf`. If that file was changed or your network blocks it, set another resolver:

```
echo "nameserver 1.1.1.1" > alpine-fs/etc/resolv.conf
```

### `[Process completed (signal 9)]` or Alpine closes by itself (Android 12+)

Android 12 and newer can kill background child processes ("phantom process killer"). On Android 14+ you can turn it off in Developer options (*Disable child process restrictions*). On Android 12/13 use `adb` (from a PC, or wireless debugging):

```
adb shell "settings put global settings_enable_monitor_phantom_procs false"
```

### `top`, `free`, `uptime` or `ps` show errors or empty output

Android restricts access to some `/proc` files, and proot can't fully hide this. These tools may show warnings or partial data inside Alpine. This is a known proot/Android limitation, not an installer problem.

### `rm: ... Permission denied` when deleting `alpine-fs`

See [Uninstall / reinstall](#uninstall--reinstall); run `chmod -R u+rwX alpine-fs` first.

### `./installer.sh: Permission denied` or `bad interpreter`

Run `chmod +x installer.sh` first. If you edited the script on Windows, convert it to Unix line endings (`sed -i 's/\r$//' installer.sh`).

---

## Credits

Inspired by the ubuntu-in-termux project by **MFDGaming**:

- https://github.com/MFDGaming/ubuntu-in-termux
