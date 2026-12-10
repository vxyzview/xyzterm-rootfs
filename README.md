<div align="center">

# xyzterm rootfs

**A real Debian arm64 rootfs for [xyzterm](https://github.com/vxyzview/xyzterm) - proot-powered, no root needed.**

[![Debian stable](https://img.shields.io/endpoint?url=https%3A%2F%2Fraw.githubusercontent.com%2Fvxyzview%2Fxyzterm-rootfs%2Fmain%2Fdebian.json&style=for-the-badge&labelColor=1A1816)](https://deb.debian.org/debian/dists/stable/Release)
[![arm64](https://img.shields.io/badge/arch-arm64-A81D33?style=for-the-badge&labelColor=1A1816)](#)
[![proot](https://img.shields.io/badge/proot-ready-D4AB88?style=for-the-badge&labelColor=1A1816)](https://github.com/termux/proot)
[![Latest release](https://img.shields.io/github/v/release/vxyzview/xyzterm-rootfs?style=for-the-badge&labelColor=1A1816&color=9CCFD8)](https://github.com/vxyzview/xyzterm-rootfs/releases/latest)
[![Build](https://img.shields.io/github/actions/workflow/status/vxyzview/xyzterm-rootfs/rootfs.yml?style=for-the-badge&labelColor=1A1816)](https://github.com/vxyzview/xyzterm-rootfs/actions/workflows/rootfs.yml)

<sub>A Debian userspace in your pocket. No bootloader, no warranty voided.</sub>

</div>

---

## What is this?

A **ready-to-run Debian arm64 rootfs** packaged for
[proot](https://github.com/termux/proot): the same idea as
[proot-distro](https://github.com/termux/proot-distro)'s Debian image, built for
[xyzterm](https://github.com/vxyzview/xyzterm).

It is a genuine Debian system (debootstrap base from the official Debian image),
not a hand-assembled tree - trimmed, adjusted for proot/Android, and packed as
zstd-compressed tarballs.

## Releases

Every Debian stable version gets its own release, tagged `debian-<major>`:

| Tag | Debian | Assets |
| --- | --- | --- |
| `debian-13` | trixie (13.x) | `-base`, `-agents`, `-full` |

Three variants per release, each with a `.sha256`:

| Asset | Size | What |
| --- | --- | --- |
| `xyzterm-debian-13-arm64-base.tar.zst` | ~600 MB | The shell toolkit: bash + starship, git, curl, python3, node LTS, fd, ripgrep, ffmpeg, imagemagick, golang, rust, gh, uv |
| `xyzterm-debian-13-arm64-agents.tar.zst` | ~190 MB | AI coding agents overlay: claude code, pi, opencode |
| `xyzterm-debian-13-arm64-full.tar.zst` | ~780 MB | base + agents |

`full` is literally `base` followed by `agents` (concatenated zstd frames decode
as one tar), so the agents can be added to a base install later. Archives are
reproducible - fixed mtime, owner and order (`SOURCE_DATE_EPOCH`) - so the
published sha256 means something.

The release is rebuilt automatically whenever Debian publishes a new stable
release - see [How it stays on the latest Debian](#how-it-stays-on-the-latest-debian).

## Quick start

```sh
# 1. download the latest full rootfs
gh release download --repo vxyzview/xyzterm-rootfs --pattern '*-full.tar.zst*' --dir .

# 2. verify it
sha256sum -c xyzterm-debian-*-arm64-full.tar.zst.sha256

# 3. unpack it (GNU tar detects zstd; otherwise: zstd -d < file | tar -xp -C dir)
mkdir -p ~/debian
tar -xpf xyzterm-debian-*-arm64-full.tar.zst -C ~/debian

# 4. enter it with proot (bind the usual Android filesystems)
proot --link2symlink -0 -r ~/debian \
  -b /dev -b /proc -b /sys -b /sdcard \
  -w /root /usr/bin/env -i HOME=/root PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin TERM=xterm-256color \
  /usr/bin/bash -l
```

Inside xyzterm the app manages the proot invocation for you - this rootfs drops
into the same asset slot the bundled Alpine rootfs uses.

## What's inside

Beyond a minimal Debian, the image ships the shell toolkit xyzterm bundles in
its Alpine rootfs, plus the AI coding agents:

| Group | Packages |
| --- | --- |
| Shell & tools | `bash` `coreutils` `findutils` `grep` `sed` `gawk` `diffutils` `tar` `gzip` `bzip2` `xz-utils` `zstd` `less` `nano` `patch` `procps` `util-linux` |
| Dev | `git` `gh` `nodejs` (v24 LTS) `npm` `python3` `python3-pip` `uv` `golang` `rustc` `cargo` |
| Search & media | `ripgrep` `fd` `ffmpeg` `imagemagick` |
| Remote | `openssh-client` `ca-certificates` |
| Prompt | `starship`, wired into bash via `/etc/profile.d/termux.sh` |
| AI agents (agents/full) | `claude` ([Claude Code](https://github.com/anthropics/claude-code)) · `pi` ([pi coding agent](https://github.com/badlogic/pi-mono)) · `opencode` ([opencode](https://opencode.ai)) |

The default login shell is **bash + starship**. The image is trimmed of docs,
man pages, translations, package lists and caches, and comes configured for
proot: `APT::Sandbox::User "root"`, a `/etc/hosts`, a resolver copied from the
build host, a timezone that follows the app's `TZ`, and `TERM` defaulting to
`xterm-256color`.

## How it stays on the latest Debian

The workflow runs daily and follows Debian's own `stable` pointer:

```
deb.debian.org/dists/stable/Release
        │  read Version + Codename
        ▼
  release debian-<major> already exists?
        │ yes                     │ no
        ▼                         ▼
      skip              ubuntu-24.04-arm runner
                                  │
                                  ▼
                 docker build  (debian:stable + docker-debian.sh)
                                  │
                                  ▼
                  docker export → build-rootfs.sh
                                  │
                                  ▼
        base / agents / full .tar.zst (+ .sha256 each)
                                  │
                                  ▼
                    GitHub Release  debian-<major>
```

So when Debian ships the next stable (say 14), the next scheduled run publishes
`debian-14` on its own - no code change needed. A manual run with the
**force** input rebuilds the current version and re-uploads its assets.

## Build it yourself

Requires Docker and an arm64 host (the runner is `ubuntu-24.04-arm`; on x86 use
qemu binfmt, it will be slow).

```sh
docker build --platform linux/arm64 -t debian-rootfs:trixie .
docker create --name debian-export debian-rootfs:trixie
docker export debian-export | gzip -n > debian-base.tar.gz
docker rm debian-export
./build-rootfs.sh debian-base.tar.gz dist 13
ls dist/
```

## Repo layout

| Path | What |
| --- | --- |
| `Dockerfile` | Starts from the official `debian:stable` arm64 image, pinned by digest |
| `docker-debian.sh` | Runs inside it: installs packages, Node.js LTS, AI agents, proot-distro-style Debian setup |
| `build-rootfs.sh` | Trims, applies proot/Android fixups, packs base/agents/full `tar.zst` |
| `.github/workflows/rootfs.yml` | Daily Debian-stable check, build on arm64 runner, release |

## Notes

- **proot only** - no namespaces, no root. Some kernel features (e.g. certain
  mounts, `iptables`) are unavailable inside the container.
- Verify the SHA-256 before unpacking - the `.sha256` file is published next to
  each tarball.
- The tarball contains Debian packages under their own licenses;
  `/usr/lib/os-release` identifies the Debian release inside.
- The scripts here are MIT (see `LICENSE`); bundled third-party components are
  listed in `NOTICE`.

## Credits

- [termux/proot-distro](https://github.com/termux/proot-distro) - the layout and Debian setup this follows
- [termux/proot](https://github.com/termux/proot) - the userspace chroot magic
- [Debian](https://www.debian.org) - the actual system

<div align="center">
<sub><b>Your shell is your business.</b></sub>
</div>
