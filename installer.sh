#!/data/data/com.termux/files/usr/bin/bash

# quick alpine installer for termux

set -e

cd "$(dirname "$0")"

log() { echo "[$(date +%T)] $*"; }

is_alpine_installed() {
    # usr/bin/env and bin/sh are absolute symlinks to /bin/busybox, which
    # don't resolve from termux, so check busybox itself
    [ -x alpine-fs/bin/busybox ] && [ -d alpine-fs/etc/apk ]
}

tools_ok() {
    for t in wget proot tar sha256sum sed head cut; do
        $t --version >/dev/null 2>&1 || return 1
    done
}

termux_bootstrap() {
    # nothing to do if the tools already work
    if tools_ok; then
        return
    fi

    log "updating termux packages..."
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get upgrade -y \
        -o Dpkg::Options::="--force-confdef" \
        -o Dpkg::Options::="--force-confold"
    apt-get install -y libandroid-posix-semaphore wget git proot tar coreutils sed openssh

    tools_ok || { echo "wget/proot/tar still not working, try termux-change-repo"; exit 1; }
}

install1() {
    directory="alpine-fs"
    ALPINE_BRANCH="${ALPINE_BRANCH:-latest-stable}"
    ALPINE_VERSION="${ALPINE_VERSION:-}"
    # tried in order, next one is used if a mirror is down
    MIRRORS="${ALPINE_MIRROR:-https://dl-cdn.alpinelinux.org/alpine https://dk.archive.ubuntu.com/alpine https://mirrors.vcea.wsu.edu/alpine}"

    if is_alpine_installed; then
        log "alpine already installed, skipping."
        first=1
    else
        termux_bootstrap
    fi

    if [ "${first-0}" != 1 ]; then
        rm -f alpine.tar.gz

        # leftover from a failed install
        if [ -e "$directory" ]; then
            chmod -R u+rwX "$directory"
            rm -rf "$directory"
        fi

        log "grabbing alpine rootfs..."
        ARCHITECTURE=$(dpkg --print-architecture 2>/dev/null || uname -m)
        case "$ARCHITECTURE" in
            aarch64|arm64) ARCHITECTURE=aarch64 ;;
            arm|armhf|armv7l|armv8l) ARCHITECTURE=armv7 ;;
            amd64|x86_64) ARCHITECTURE=x86_64 ;;
            i686|i386) ARCHITECTURE=x86 ;;
            *)
                echo "unsupported arch: $ARCHITECTURE"
                exit 1
                ;;
        esac

        if [ -z "$ALPINE_VERSION" ]; then
            for m in $MIRRORS; do
                ALPINE_VERSION=$(wget -qO- -T 15 "$m/$ALPINE_BRANCH/releases/$ARCHITECTURE/latest-releases.yaml" |
                    sed -n "s/.*alpine-minirootfs-\([0-9.]*\)-${ARCHITECTURE}\.tar\.gz.*/\1/p" | head -n1) || true
                [ -n "$ALPINE_VERSION" ] && break
            done
            if [ -z "$ALPINE_VERSION" ]; then
                echo "couldn't find the latest alpine version, check your connection."
                exit 1
            fi
        fi

        file="alpine-minirootfs-${ALPINE_VERSION}-${ARCHITECTURE}.tar.gz"
        log "alpine ${ALPINE_VERSION}"

        ok=""
        for m in $MIRRORS; do
            url="$m/$ALPINE_BRANCH/releases/$ARCHITECTURE/$file"
            wget -q --show-progress -T 30 -t 3 -O alpine.tar.gz "$url" || continue
            [ -s alpine.tar.gz ] || continue

            # the checksum is required, no checksum = don't trust the file
            sum=$(wget -qO- -T 30 -t 3 "$url.sha256" | cut -d' ' -f1)
            if [ -z "$sum" ]; then
                log "no checksum from $m, trying the next one"
                continue
            fi
            if [ "$sum" != "$(sha256sum alpine.tar.gz | cut -d' ' -f1)" ]; then
                log "bad checksum from $m, trying the next one"
                continue
            fi
            ok=1
            break
        done

        if [ -z "$ok" ]; then
            rm -f alpine.tar.gz
            echo "failed to download rootfs (or it didn't pass the checksum)."
            exit 1
        fi

        # extract to a temp dir so a failed run doesn't leave a broken alpine-fs
        rm -rf "$directory.tmp"
        mkdir -p "$directory.tmp"
        log "extracting..."
        # proot first, plain tar can't create hard links on android
        if ! proot --link2symlink -0 tar -xpzf alpine.tar.gz -C "$directory.tmp" 2>/dev/null &&
           ! tar -xpzf alpine.tar.gz -C "$directory.tmp"; then
            chmod -R u+rwX "$directory.tmp"
            rm -rf "$directory.tmp"
            echo "extract failed."
            exit 1
        fi
        if [ ! -x "$directory.tmp/bin/busybox" ]; then
            chmod -R u+rwX "$directory.tmp"
            rm -rf "$directory.tmp"
            echo "rootfs looks incomplete."
            exit 1
        fi
        mv "$directory.tmp" "$directory"
        rm -f alpine.tar.gz

        mkdir -p "$directory/tmp" "$directory/root"
        chmod 1777 "$directory/tmp"

        # basic dns
        echo "nameserver 8.8.8.8" > "$directory/etc/resolv.conf"
        echo "nameserver 8.8.4.4" >> "$directory/etc/resolv.conf"
    fi

    log "writing start script..."
    cat > startalpine.sh <<'EOF'
#!/data/data/com.termux/files/usr/bin/bash
# ./startalpine.sh          shell
# ./startalpine.sh <cmd>    run one command, e.g. ./startalpine.sh apk update
unset LD_PRELOAD
cd "$(dirname "$0")"

command -v proot >/dev/null 2>&1 || { echo "proot is not installed (pkg install proot)"; exit 1; }
[ -x alpine-fs/bin/busybox ] || { echo "alpine-fs is missing or broken, run ./installer.sh"; exit 1; }

mkdir -p alpine-fs/tmp alpine-fs/root .fake
chmod 1777 alpine-fs/tmp
[ -s alpine-fs/etc/resolv.conf ] || printf 'nameserver 8.8.8.8\nnameserver 8.8.4.4\n' > alpine-fs/etc/resolv.conf

binds=(-b /dev -b /proc -b /sys)

# android hides some of /proc, so top/free/uptime etc break without these
for f in loadavg uptime version vmstat stat; do
    cat /proc/$f >/dev/null 2>&1 && continue
    case $f in
        loadavg) echo "0.12 0.07 0.02 2/165 765" ;;
        uptime)  echo "5400.00 5400.00" ;;
        version) echo "Linux version 5.4.0 (termux@localhost) #1 SMP PREEMPT" ;;
        vmstat)  echo "nr_free_pages 1743136" ;;
        stat)    echo "cpu  1957 0 2877 93280 262 342 254 87 0 0"
                 echo "cpu0 1957 0 2877 93280 262 342 254 87 0 0" ;;
    esac > ".fake/$f"
    binds+=(-b "$PWD/.fake/$f:/proc/$f")
done

# /sdcard only works after termux-setup-storage
ls /sdcard >/dev/null 2>&1 && binds+=(-b /sdcard)

cmd=(/bin/sh --login)
[ $# -gt 0 ] && cmd=(/bin/sh -l -c "$*")

exec proot --link2symlink --kill-on-exit -0 -r "$PWD/alpine-fs" \
    "${binds[@]}" -w /root \
    /usr/bin/env -i HOME=/root \
    PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    TERM="${TERM:-xterm-256color}" "${cmd[@]}"
EOF

    chmod +x startalpine.sh
    log "done. run ./startalpine.sh"
}

if [ "${1-}" = "-y" ]; then
    install1
else
    echo -n "Install Alpine? [Y/n] "
    read -r cmd
    if [ -z "$cmd" ] || [[ "$cmd" =~ ^[Yy]$ ]]; then
        install1
    else
        echo "cancelled."
    fi
fi
