#!/usr/bin/env bash
# Build an arm64 Debian rootfs tarball for proot (no root, like proot-distro).
#
# The base system comes from the official Debian docker image built by
# docker-debian.sh in this repository (debootstrap + docker import), so the
# result is a real Debian install, not a hand-assembled tree. This script
# layers the proot/Android adjustments on top of it.
#
# Usage: build-rootfs.sh <input.tar.gz or .tar.xz> <output.tar.xz>
set -euo pipefail

src=$1
out=$2
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT

tar -xpf "$src" -C "$root"

# proot has no namespaces: give it the Termux/proot-distro style base and
# the resolver Android's network (often NAT64) needs.
cp -L /etc/resolv.conf "$root/etc/resolv.conf" 2>/dev/null || true
cat >"$root/etc/hosts" <<'EOF'
127.0.0.1 localhost
::1 localhost ip6-localhost ip6-loopback
EOF

# Login shell for root (proot-distro debian uses bash).
chroot_cfg="$root/etc/passwd"
sed -i 's|^root:\([^:]*\):0:0:root:/root:/bin/sh$|root:\1:0:0:root:/root:/bin/bash|' "$chroot_cfg"

# Termux-style profile hook, so a normal.xyzterm "container" can drop snippets in.
mkdir -p "$root/etc/profile.d"
cat >"$root/etc/profile.d/termux.sh" <<'EOF'
# proot/Android environment fixes (sourced by login shells)
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
# Some Android kernels block the syscalls glibc uses for getpwnam over NSS.
export LANG="${LANG:-C.UTF-8}"
# Starship prompt on top of bash, like xyzterm's Alpine image.
if command -v starship >/dev/null 2>&1; then
    eval "$(starship init bash)"
fi
EOF

# proot-distro marks its images with this file; keep the convention so tools
# that detect a proot container can recognise this rootfs too.
printf 'xyzterm-debian-arm64\n' >"$root/etc/proot-distro-image"

# Drop package lists and caches; the guest runs apt-get update itself.
rm -rf "$root/var/lib/apt/lists"/* "$root/var/cache/apt/archives"/*.deb
mkdir -p "$root/var/lib/apt/lists/partial" "$root/var/cache/apt/archives/partial"

tar -C "$root" --numeric-owner -cJf "$out" .
