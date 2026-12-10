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
    ffmpeg
    findutils
    gawk
    git
    gh
    grep
    gzip
    imagemagick
    less
    nano
    ncurses-term
    nodejs
    npm
    openssh-client
    patch
    procps
    python3
    python3-pip
    ripgrep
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

# proot-distro's Debian setup: locale, sudo, sudoers, motd.
apt-get install -y --no-install-recommends locales sudo
sed -i 's/^# *en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
locale-gen

echo 'xyzterm' >/etc/hostname

groupadd -g 3003 aid_inet
groupadd -g 3004 aid_net_raw
groupadd -g 1003 aid_graphics
usermod -aG aid_inet,aid_net_raw,aid_graphics root

cat >/etc/sudoers.d/root <<'EOF'
root ALL=(ALL) ALL
EOF

cat >/etc/motd <<'EOF'
Welcome to Debian on xyzterm!
EOF

apt-get clean
rm -rf /var/lib/apt/lists/*
