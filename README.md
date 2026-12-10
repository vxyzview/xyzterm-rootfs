# xyzterm Debian rootfs

An **arm64 Debian rootfs for proot**, made for
[xyzterm](https://github.com/vxyzview/xyzterm) the same way
[proot-distro](https://github.com/termux/proot-distro) makes its Debian image:
a real Debian system (debootstrap inside the official Debian image), plus the
proot/Android adjustments, packed as a tarball.

## How it stays on the latest Debian

`.github/workflows/rootfs.yml` runs daily. It reads
`https://deb.debian.org/debian/dists/stable/Release`, takes the current stable
version, and only builds when no release for that version exists yet. So:

- Debian stable today: **trixie (13)** → release `debian-13`
- When Debian publishes the next stable → a new `debian-NN` release appears
  automatically on the next scheduled run.

## Releases

Each release tag is `debian-<major version>` and carries:

```
xyzterm-debian-<version>-arm64.tar.xz
xyzterm-debian-<version>-arm64.tar.xz.sha256
```

Download the latest:

```sh
curl -LO "$(curl -fsSL https://api.github.com/repos/vxyzview/xyzterm-rootfs/releases/latest \
  | grep -o 'https://[^"]*arm64.tar.xz')"
sha256sum -c <(curl -fsSL https://github.com/vxyzview/xyzterm-rootfs/releases/latest/download/xyzterm-debian-$( \
  curl -fsSL https://deb.debian.org/debian/dists/stable/Release | sed -n 's/^Version: //p' | cut -d. -f1)-arm64.tar.xz.sha256)
```

## Using it with proot / xyzterm

```sh
mkdir -p ~/debian
tar -xpf xyzterm-debian-13-arm64.tar.xz -C ~/debian
# bind /dev, /proc, /sys and run proot over ~/debian
```

The rootfs includes the shell packages xyzterm bundles in its Alpine image
(bash, git, curl, nodejs/npm, python3, ffmpeg, ripgrep, nano, starship, ...) so
it works as a ready-to-use shell environment.

## Building locally

The GitHub workflow builds natively on an arm64 runner. Locally (also arm64
here) the same steps are:

```sh
docker build --platform linux/arm64 -t debian-rootfs:trixie .
docker create --name debian-export debian-rootfs:trixie
docker export debian-export | gzip -n > debian-base.tar.gz
docker rm debian-export
./build-rootfs.sh debian-base.tar.gz xyzterm-debian-13-arm64.tar.xz
```

- `docker-debian.sh` - runs inside the Debian image: installs the shell
  packages and the proot-distro-style Debian setup (locale, sudo, groups).
- `build-rootfs.sh` - proot/Android adjustments (resolver, hosts, bash login
  shell, profile hook) and compression.

## Credits

Layout and Debian setup follow [termux/proot-distro](https://github.com/termux/proot-distro)'s
Debian image. Built for [xyzterm](https://github.com/vxyzview/xyzterm).
