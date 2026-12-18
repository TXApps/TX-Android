# Build container for Android 8.1 (OpenJDK 8, Python 2.7, Jack) on Ubuntu 16.04
FROM ubuntu:16.04

ENV DEBIAN_FRONTEND=noninteractive LC_ALL=C

RUN apt-get update && apt-get install -y --no-install-recommends \
        git-core gnupg flex bison gperf build-essential zip curl zlib1g-dev \
        gcc-multilib g++-multilib libc6-dev-i386 lib32ncurses5-dev x11proto-core-dev \
        libx11-dev lib32z-dev ccache libgl1-mesa-dev libxml2-utils xsltproc unzip \
        openjdk-8-jdk python bc rsync ca-certificates libssl-dev lzop imagemagick \
        libncurses5-dev squashfs-tools pngcrush schedtool liblz4-tool \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /aosp
