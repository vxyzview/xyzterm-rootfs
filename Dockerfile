# Debian arm64 base for xyzterm, built by debootstrap inside a Debian image
# (the docker-debian.sh way) instead of a hand-assembled rootfs.
FROM --platform=linux/arm64 debian:stable

ARG DEBIAN_VERSION=trixie

COPY docker-debian.sh /docker-debian.sh
RUN chmod +x /docker-debian.sh && /docker-debian.sh

CMD ["/bin/bash"]
