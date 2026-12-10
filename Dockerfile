# Debian arm64 base for xyzterm, built by debootstrap inside a Debian image
# (the docker-debian.sh way) instead of a hand-assembled rootfs.
# Pinned by digest so the same Debian version always yields the same base.
FROM --platform=linux/arm64 debian:stable@sha256:27de6270243901c45d28607eef03aee588917d73d239fc746d66145172b3f6aa

COPY docker-debian.sh /docker-debian.sh
RUN chmod +x /docker-debian.sh && /docker-debian.sh

CMD ["/bin/bash"]
