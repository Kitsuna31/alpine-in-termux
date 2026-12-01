# alpine-in-termux

[![KitStudio Project](https://img.shields.io/badge/KitStudio%20Project-GitHub%20Projects-black?style=for-the-badge&logo=github&logoColor=white&labelColor=%232F2F2F)](https://github.com/Kitsuna31?tab=repositories)

## Overview

Small script to set up Alpine Linux under Termux without root.

It downloads the latest stable Alpine minirootfs, so there is no version to keep updating.

---

## Features

- Alpine userspace inside Termux (no root)
- Simple one-shot installer script
- Always uses the latest stable release (or pick one, see below)
- Supports aarch64, arm, x86_64 and i686
- Checks the download against Alpine's SHA-256 checksum and tries other mirrors if one fails
- Run a single command without opening a shell: `./startalpine.sh apk update`
- Fakes the `/proc` files Android blocks, so `top`, `uptime` and similar don't error out

---

## Install

Use Termux from F-Droid or GitHub. The Play Store version is outdated.

1. Update Termux:
   ```
   pkg update && pkg upgrade -y
   ```

2. Install packages:
   ```
   pkg install wget proot git tar -y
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
   or skip the question with `./installer.sh -y`

7. Start Alpine:
   ```
   ./startalpine.sh
   ```

---

## Other versions

By default the installer uses the latest stable release. To use another one:

```
ALPINE_BRANCH=v3.22 ./installer.sh -y
ALPINE_BRANCH=v3.22 ALPINE_VERSION=3.22.8 ./installer.sh -y
```

---

## Remove

```
chmod -R u+rwX alpine-fs
rm -rf alpine-fs .fake startalpine.sh
```

Anything you saved inside Alpine is deleted too. To reinstall, run `./installer.sh` again afterwards.

---

## Credits

<sub>Inspired by [ubuntu-in-termux](https://github.com/MFDGaming/ubuntu-in-termux) by MFDGaming.</sub>
