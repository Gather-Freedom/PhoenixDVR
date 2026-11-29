#!/bin/sh
# Build a public, identity-free ARM RAM-root archive in an isolated working tree.
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
mini=${1:?minirootfs archive}
out=${2:?new output archive}
fail() { echo "ROOTFS_BUILD_FAILED: $*" >&2; exit 1; }
[ "$(id -u)" = 0 ] && [ "$(uname -m)" = armv7l ] || fail 'run on Alpine armv7 as root'
[ ! -e "$out" ] || fail 'output exists'
expected=dc1ddfaf03ede4be79ad7475490f6b7859dbcbbbbb85150aa1ee013b4bc2f0c1
[ "$(sha256sum "$mini" | cut -d' ' -f1)" = "$expected" ] || fail 'minirootfs checksum'
base=$(cd "$(dirname "$out")" && pwd)
work=$(mktemp -d "$base/phoenix-rootfs.XXXXXX")
trap 'rm -rf "$work"' EXIT
root=$work/root
mkdir "$root"
tar -xzf "$mini" -C "$root"
[ "$(cat "$root/etc/alpine-release")" = 3.24.3 ] || fail 'minirootfs release'
cp /etc/resolv.conf "$root/etc/resolv.conf"
mkdir -p "$root/dev"
for name in null zero random urandom; do cp -a "/dev/$name" "$root/dev/$name"; done
printf '%s\n' https://dl-cdn.alpinelinux.org/alpine/v3.24/main https://dl-cdn.alpinelinux.org/alpine/v3.24/community > "$root/etc/apk/repositories"
apk --root "$root" --arch armv7 --keys-dir "$root/etc/apk/keys" --repositories-file "$root/etc/apk/repositories" --no-cache add dropbear tvheadend python3 tzdata ca-certificates-bundle
[ "$(cat "$root/etc/alpine-release")" = 3.24.3 ] || fail 'rootfs release drift'
cp -R "$repo/source/boot/rootfs/." "$root/"
chmod 755 "$root"/usr/local/sbin/* "$root"/usr/local/bin/*
mkdir -p "$root/etc/dropbear" "$root/etc/phoenix"
rm -f "$root"/etc/dropbear/*_host_key "$root/etc/resolv.conf"
# The distributed root has no usable password, authorized key or private host identity.
sed -i 's/^root:[^:]*:/root:!:/' "$root/etc/shadow"
grep -q '^root:!:' "$root/etc/shadow" || fail 'root account not locked'
[ ! -e "$root/root/.ssh/authorized_keys" ] || fail 'unexpected authentication material'
chroot "$root" /usr/bin/python3 -I -B -c 'import http.server, ssl, urllib.request; from zoneinfo import ZoneInfo; print("ROOTFS_PYTHON_READY", ZoneInfo("UTC"))'
chroot "$root" /lib/ld-musl-armhf.so.1 --list /usr/bin/tvheadend > "$out.dependencies.txt"
apk --root "$root" info -v | sort > "$out.packages.txt"
for f in "$root"/usr/local/sbin/* "$root"/usr/local/bin/*; do sh -n "$f" || fail "syntax $f"; done
for name in null zero random urandom; do rm -f "$root/dev/$name"; done
kib=$(du -sk "$root" | cut -f1)
[ "$kib" -lt 204800 ] || fail "root needs $kib KiB; 256 MiB RAM-root budget exceeded"
tar -czf "$out.partial" -C "$root" .
tar -tzf "$out.partial" >/dev/null
mv "$out.partial" "$out"
printf '{"root_kib":%s,"root_account":"locked","private_identity":false}\n' "$kib" > "$out.build.json"
sha256sum "$out"
echo "ROOTFS_BUILD_COMPLETE SIZE_KIB=$kib"
