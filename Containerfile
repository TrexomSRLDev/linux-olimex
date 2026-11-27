FROM docker.io/library/ubuntu:20.04

RUN apt-get -o Acquire::Retries=3 update && \
    apt-get -o Acquire::Retries=3 install -y --no-install-recommends \
        bc binutils-arm-linux-gnueabihf bison build-essential ca-certificates \
        cpio device-tree-compiler dwarves flex gcc-arm-linux-gnueabihf kmod libelf-dev \
        libncurses-dev libssl-dev rsync u-boot-tools && \
    rm -rf /var/lib/apt/lists/* && \
    test "$(arm-linux-gnueabihf-gcc -dumpmachine)" = arm-linux-gnueabihf

ENV ARCH=arm CROSS_COMPILE=arm-linux-gnueabihf-
