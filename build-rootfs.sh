#!/usr/bin/env bash
# Build the Debian arm64 rootfs assets for proot (no root, like proot-distro).
#
# The base system comes from the official Debian docker image built by
# docker-debian.sh in this repository (debootstrap + docker import), so the
# result is a real Debian install, not a hand-assembled tree. This script
# trims it, layers the proot/Android adjustments on top, and packs three
# variants: base (shell toolkit), full (+ AI agents) and agents (npm overlay).
#
# Usage: build-rootfs.sh <input.tar(.gz|.xz)> <output-dir> <version>
#   e.g. build-rootfs.sh debian-base.tar.gz dist 13
set -euo pipefail

src=$1
outdir=$2
version=${3:?usage: build-rootfs.sh <input.tar> <output-dir> <version>}

# Reproducible archive: fixed mtime/owner/order, so the same Debian version
# and inputs always produce the same sha256.
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-$(date -u -d "2026-01-01" +%s)}

root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT

tar -xpf "$src" -C "$root"

# --- trim -------------------------------------------------------------------
# Docs, man pages, translations and package lists are never read by a shell.
# Fewer files also means a faster proot install (xyzterm copies file by file).
#
# shortcut: a few packages need /usr/share/doc files at runtime; none of the
# installed shell toolset does. Revisit if an installed package breaks.
trim() {
    rm -rf "$root"/usr/share/doc/* "$root"/usr/share/man/* "$root"/usr/share/info/* \
        "$root"/usr/share/locale/* "$root"/usr/share/groff/* "$root"/usr/share/lintian/* \
        "$root"/usr/share/X11/locale/* "$root"/var/lib/apt/lists/* \
        "$root"/var/cache/apt/archives/*.deb "$root"/var/log/* \
        "$root"/usr/share/nodejs/*/{test,tests,example,examples,docs,doc} \
        "$root"/root/.npm/_cacache "$root"/root/.cache \
        "$root"/usr/local/lib/node_modules/*/{docs,doc,test,tests,examples,example} \
        "$root"/usr/lib/python3*/test "$root"/usr/lib/go*/{doc,pkg/mod} \
        "$root"/usr/share/gocode "$root"/usr/lib/rustlib/*/share/doc 2>/dev/null || true
    mkdir -p "$root"/var/lib/apt/lists/partial "$root"/var/cache/apt/archives/partial \
        "$root"/var/log "$root"/usr/share/doc "$root"/usr/share/man "$root"/usr/share/locale
}
trim

# --- proot adjustments ------------------------------------------------------
# proot has no namespaces: give it the Termux/proot-distro style base and
# the resolver Android's network (often NAT64) needs.
cp -L /etc/resolv.conf "$root/etc/resolv.conf" 2>/dev/null || true
cat >"$root/etc/hosts" <<'EOF'
127.0.0.1 localhost
::1 localhost ip6-localhost ip6-loopback
EOF

# Login shell for root (proot-distro debian uses bash).
sed -i 's|^root:\([^:]*\):0:0:root:/root:/bin/sh$|root:\1:0:0:root:/root:/bin/bash|' "$root/etc/passwd"

# apt refuses its sandbox user without root, which proot is not.
mkdir -p "$root/etc/apt/apt.conf.d"
cat >"$root/etc/apt/apt.conf.d/99proot" <<'EOF'
APT::Sandbox::User "root";
EOF

# Termux-style profile hook, so a normal.xyzterm "container" can drop snippets in.
mkdir -p "$root/etc/profile.d"
cat >"$root/etc/profile.d/termux.sh" <<'EOF'
# proot/Android environment fixes (sourced by login shells)
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
# Some Android kernels block the syscalls glibc uses for getpwnam over NSS.
export LANG="${LANG:-C.UTF-8}"
export TERM="${TERM:-xterm-256color}"
# Follow the device timezone when the app exports one.
if [ -n "${TZ:-}" ] && [ -e "/usr/share/zoneinfo/$TZ" ]; then
    ln -snf "/usr/share/zoneinfo/$TZ" /etc/localtime 2>/dev/null || true
fi
# Starship prompt on top of bash, like xyzterm's Alpine image.
if command -v starship >/dev/null 2>&1; then
    eval "$(starship init bash)"
fi
EOF

# proot-distro marks its images with this file; keep the convention so tools
# that detect a proot container can recognise this rootfs too.
printf 'xyzterm-debian-arm64\n' >"$root/etc/proot-distro-image"

# --- pack -------------------------------------------------------------------
# zstd decompresses much faster than xz on a phone; -19 keeps the size close.
mkdir -p "$outdir"
pack() {
    tar -C "$root" --numeric-owner --sort=name --mtime="@$SOURCE_DATE_EPOCH" \
        --owner=0 --group=0 --clamp-mtime -cf - . \
        | zstd -19 -T0 --no-progress -o "$outdir/$1"
}
base="xyzterm-debian-$version-arm64-base.tar.zst"
full="xyzterm-debian-$version-arm64-full.tar.zst"
pack "$base"

# The full image is the base plus the AI agents, which live in npm globals.
cp -a "$root" "$root.full"
agents="xyzterm-debian-$version-arm64-agents.tar.zst"
tar -C "$root.full" --numeric-owner --sort=name --mtime="@$SOURCE_DATE_EPOCH" \
    --owner=0 --group=0 --clamp-mtime -c \
    usr/local/lib/node_modules usr/local/bin/claude usr/local/bin/opencode usr/local/bin/pi \
    | zstd -19 -T0 --no-progress -o "$outdir/$agents"
cp "$outdir/$base" "$outdir/$full"
# Concatenated zstd frames decode as one tar, so cat base + agents = full.
cat "$outdir/$agents" >>"$outdir/$full"

for f in "$outdir"/*.tar.zst; do
    sha256sum "$f" >"$f.sha256"
done
