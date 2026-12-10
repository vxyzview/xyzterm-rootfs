#!/bin/sh
# Runs INSIDE the Debian docker image (arm64, native on the runner) and turns
# it into the proot shell environment xyzterm expects.
set -e

export DEBIAN_FRONTEND=noninteractive

apt-get update

# The same shell packages xyzterm bundles into its Alpine rootfs
# (features/terminal/build.gradle.kts), so the Debian image feels identical.
SHELL_PKGS="
    bash
    bzip2
    ca-certificates
    coreutils
    curl
    diffutils
    fd-find
    ffmpeg
    findutils
    gawk
    git
    gh
    golang
    grep
    gzip
    imagemagick
    less
    nano
    ncurses-term
    openssh-client
    patch
    procps
    python3
    python3-pip
    ripgrep
    rustc
    cargo
    sed
    passwd
    starship
    tar
    tzdata
    util-linux
    wget
    xz-utils
    zstd
"

apt-get install -y --no-install-recommends $SHELL_PKGS

# uv is not packaged in Debian; use the official standalone installer.
curl -LsSf https://astral.sh/uv/install.sh | env UV_INSTALL_DIR=/usr/local/bin sh
ln -sf /usr/local/bin/uv /usr/local/bin/uvx 2>/dev/null || true

# Debian calls fd 'fdfind'; give it its upstream name too.
ln -sf /usr/bin/fdfind /usr/local/bin/fd

# proot-distro's Debian setup: locale, sudo, sudoers, motd.
apt-get install -y --no-install-recommends locales sudo
sed -i 's/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
locale-gen

echo 'xyzterm' >/etc/hostname

groupadd -g 3003 aid_inet
groupadd -g 3004 aid_net_raw
groupadd -g 1003 aid_graphics
usermod -aG aid_inet,aid_net_raw,aid_graphics root

# A normal user with sudo: agents and shells should not have to run as root.
# proot fakes root anyway, so the ids just need to be consistent.
useradd -m -s /bin/bash -G aid_inet,aid_net_raw,aid_graphics,staff,sudo xyzterm
passwd -d xyzterm
cat >/etc/sudoers.d/xyzterm <<'EOF'
xyzterm ALL=(ALL) NOPASSWD: ALL
EOF
chmod 0440 /etc/sudoers.d/xyzterm

cat >/etc/sudoers.d/root <<'EOF'
root ALL=(ALL) ALL
EOF
chmod 0440 /etc/sudoers.d/root

cat >/etc/motd <<'EOF'
Welcome to Debian on xyzterm!
EOF

# Sensible defaults for a shell used over proot: no CRLF surprises, quiet npm.
git config --system core.autocrlf false
git config --system init.defaultBranch main
npm config set --global fund false
npm config set --global update-notifier false

# Node.js for the AI coding agents (claude code needs >= 22, Debian ships 20).
# Official arm64 binary from nodejs.org, pinned to an LTS line.
NODE_VERSION=${NODE_VERSION:-v24.11.1}
arch=$(dpkg --print-architecture)
case "$arch" in
    arm64) node_arch=arm64 ;;
    *) echo "unsupported arch $arch" >&2; exit 1 ;;
esac
node_tar="node-$NODE_VERSION-linux-$node_arch"
tmp=$(mktemp -d)
curl -fsSL "https://nodejs.org/dist/$NODE_VERSION/$node_tar.tar.xz" -o "$tmp/$node_tar.tar.xz"
curl -fsSL "https://nodejs.org/dist/$NODE_VERSION/SHASUMS256.txt" -o "$tmp/SHASUMS256.txt"
(cd "$tmp" && grep " $node_tar.tar.xz\$" SHASUMS256.txt | sed "s/ \+/  /" | sha256sum -c -)
tar -xJf "$tmp/$node_tar.tar.xz" -C /usr/local --strip-components=1
rm -rf "$tmp"

# AI coding agents, installed globally like on any dev machine.
# Claude Code and opencode ship prebuilt arm64 binaries as optional deps.
npm install -g --no-fund --no-audit \
    @anthropic-ai/claude-code \
    @mariozechner/pi-coding-agent \
    opencode-ai

# git needs an identity before an agent can commit; default it for root.
git config --system user.name "${GIT_USER_NAME:-xyzterm}"
git config --system user.email "${GIT_USER_EMAIL:-xyzterm@localhost}"

apt-get clean
rm -rf /var/lib/apt/lists/*
