#!/bin/sh
# SPDX-FileCopyrightText: 2024 M5Stack Technology CO LTD
#
# SPDX-License-Identifier: MIT
#
# Called from the Buildroot post-patch hooks for the custom linux/uboot
# packages. The module_LLM_linux and module_LLM_uboot repositories only contain
# a makefile that downloads the real upstream source at build time. Point it at
# reachable, immutable tarballs and make wrapper failures abort instead of
# recursing through the catch-all rule until the job times out.

set -e

file="$1"
kind="$2"

case "$kind" in
linux)
    # git.kernel.org snapshots are generated on demand, the URL without ?h=
    # now returns an empty file and the hardcoded snapshot sha256 is not
    # reproducible. Use the official 4.19.125 release tarball instead; the
    # same file is pre-fetched by creat_Module_LLM_buildroot_image.sh.
    sed -i \
        -e 's#https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git/snapshot/linux-4.19.125.tar.gz#https://cdn.kernel.org/pub/linux/kernel/v4.x/linux-4.19.125.tar.gz#g' \
        -e 's#^LINUX_TAR_SHA := .*#LINUX_TAR_SHA := cfecceea9120449cfa45c1db36fd1e245a3496c65b77f30b3544c0dc46a310fb#' \
        "$file"
    ;;
uboot)
    # ftp.denx.de was retired; the mirror serves the identical
    # u-boot-2020.04.tar.bz2 (same sha256 the wrapper expects).
    sed -i \
        -e 's#https://ftp.denx.de/pub/u-boot/u-boot-2020.04.tar.bz2#https://sources.openwrt.org/u-boot-2020.04.tar.bz2#g' \
        "$file"
    ;;
*)
    echo "Unknown source wrapper type: $kind" >&2
    exit 1
    ;;
esac

# The wrapper's catch-all rule ignores a failed build_init and runs the build
# inside itself again, retrying the download in an endless loop. Stop on the
# first failure instead.
sed -i -e 's#\$(MAKE) build_init ;#$(MAKE) build_init || exit 1 ;#' "$file"
