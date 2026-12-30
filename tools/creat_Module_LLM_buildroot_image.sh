#!/bin/bash
# SPDX-FileCopyrightText: 2024 M5Stack Technology CO LTD
#
# SPDX-License-Identifier: MIT

download_dl() {
    local dst="$1"
    local sha="$2"
    shift 2

    if [ -f "$dst" ] && [ "$(sha256sum "$dst" | awk '{ print $1 }')" = "$sha" ]; then
        return 0
    fi
    for url in "$@"; do
        echo "Downloading $(basename "$dst") from $url"
        rm -f "$dst.tmp"
        if wget -q -T 60 -t 2 -O "$dst.tmp" "$url" && \
           [ "$(sha256sum "$dst.tmp" | awk '{ print $1 }')" = "$sha" ]; then
            mv "$dst.tmp" "$dst"
            return 0
        fi
    done
    rm -f "$dst.tmp"
    echo "ERROR: failed to download $(basename "$dst")" >&2
    return 1
}



clone_buildroot() {
    if [ -d '../buildroot' ] ; then
        [ -d 'buildroot' ] || cp -r ../buildroot buildroot 
    else
        [ -d 'buildroot' ] || git clone https://github.com/bootlin/buildroot.git -b st/2023.02.10
    fi
        [ -d 'buildroot' ] || { echo "not found buildroot" && exit -1; }
        pushd buildroot
        mkdir -p dl
        # module_LLM_uboot/module_LLM_linux fetch the upstream sources
        # themselves, but ftp.denx.de is gone and kernel.org snapshots are not
        # reproducible any more. Pre-fetch the exact tarballs those wrappers
        # expect (their sha256 is checked by the wrapper makefiles).
        download_dl dl/u-boot-2020.04.tar.bz2 \
            fe732aaf037d9cc3c0909bad8362af366ae964bbdac6913a34081ff4ad565372 \
            https://sources.openwrt.org/u-boot-2020.04.tar.bz2 \
            https://u-boot.osuosl.org/u-boot-2020.04.tar.bz2 \
            https://mirror.cyberbits.eu/u-boot/u-boot-2020.04.tar.bz2 || exit 1
        download_dl dl/linux-4.19.125.tar.gz \
            cfecceea9120449cfa45c1db36fd1e245a3496c65b77f30b3544c0dc46a310fb \
            https://cdn.kernel.org/pub/linux/kernel/v4.x/linux-4.19.125.tar.gz \
            https://mirrors.edge.kernel.org/pub/linux/kernel/v4.x/linux-4.19.125.tar.gz || exit 1
        hostname=$(hostname)
        if [ "$hostname" = "nihao-z690" ]; then
            [ -f 'dl.7z' ] || wget https://m5stack.oss-cn-shenzhen.aliyuncs.com/resource/linux/llm/dl.7z
            [ -d 'dl' ] || 7z x dl.7z -odl
            [ -d 'dl' ] || { echo "not found dl" && exit -1; }
        fi
        [ -f '../../../board/m5stack/module_LLM/image_support/opt.tar.gz' ] || wget https://github.com/m5stack/LLM_buildroot-external-m5stack/releases/download/v0.0.0/opt.tar.gz -O ../../../board/m5stack/module_LLM/image_support/opt.tar.gz
        popd
}

make_buildroot() {
    cd buildroot
    make BR2_EXTERNAL=../../.. m5stack_module_llm_4_19_defconfig
    [[ -v ROOTFS_SIZE ]] && sed -i 's/^\(BR2_TARGET_ROOTFS_EXT2_SIZE=\).*$/\1"'"${ROOTFS_SIZE}"'"/' .config
    make -j `nproc`
}

sudo apt install debianutils sed make binutils build-essential gcc g++ bash patch gzip bzip2 perl tar cpio unzip rsync file bc git cmake p7zip-full python3 python3-pip expect libssl-dev qemu-user-static android-sdk-libsparse-utils -y

fun_lists=("clone_buildroot" "make_buildroot")

[ -d 'build_Module_LLM_buildroot' ] || mkdir build_Module_LLM_buildroot
pushd build_Module_LLM_buildroot
for item in "${fun_lists[@]}"; do
    $item
    ret=$?
    [ "$ret" == "0" ] || exit $ret
done
popd
