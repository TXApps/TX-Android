# Build container for Android 7.1 and 8.1 (OpenJDK 8, Python 2.7, Jack) on Ubuntu 16.04
FROM ubuntu:16.04

ENV DEBIAN_FRONTEND=noninteractive LC_ALL=C

RUN apt-get update && apt-get install -y --no-install-recommends \
        git-core gnupg flex bison gperf build-essential zip curl zlib1g-dev \
        gcc-multilib g++-multilib libc6-dev-i386 lib32ncurses5-dev x11proto-core-dev \
        libx11-dev lib32z-dev ccache libgl1-mesa-dev libxml2-utils xsltproc unzip \
        openjdk-8-jdk python python-mako gettext bc rsync ca-certificates libssl-dev lzop imagemagick \
        libncurses5-dev squashfs-tools pngcrush schedtool liblz4-tool \
 && rm -rf /var/lib/apt/lists/*

# Android 8.x builds Java with Jack. The Jack server and its client talk TLS 1.0/1.1 over localhost with a
# self-signed certificate, but current OpenJDK 8 updates disable TLSv1/TLSv1.1 (and 3DES) by default, which makes
# the build die with "SSL error when connecting to the Jack server". Re-enable them for this build container only.
RUN for f in $(find /etc/java-8-openjdk /usr/lib/jvm -name java.security 2>/dev/null); do \
        sed -i -e 's/TLSv1\.1, //' -e 's/TLSv1, //' -e 's/3DES_EDE_CBC, //' "$f"; \
    done \
 && jrunscript -e "print(java.security.Security.getProperty('jdk.tls.disabledAlgorithms'))" \
 && ! jrunscript -e "print(java.security.Security.getProperty('jdk.tls.disabledAlgorithms'))" | grep -q "TLSv1"

WORKDIR /aosp
