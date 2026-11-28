#!/usr/bin/env bash
# tp-build.sh - build packages for one app and one architecture with the Android NDK.
#
# Usage: scripts/tp-build.sh <application-id> <arch> <package>...
#   application-id  Android applicationId, for example app.term.one
#   arch            aarch64 or x86_64
#   package         names of directories under packages/, in build order
#
# Environment:
#   TP_NDK   path of the Android NDK (default: ANDROID_NDK_LATEST_HOME, then ANDROID_NDK_HOME)
#
# Result: debs/<application-id>/<arch>/<name>_<version>_<arch>.deb

set -euo pipefail

die() {
    echo "tp-build: $*" >&2
    exit 1
}

step() {
    echo
    echo "==> $*"
}

app_id="${1:-}"
arch="${2:-}"
if [ -z "$app_id" ] || [ -z "$arch" ]; then
    die "usage: tp-build.sh <application-id> <arch> <package>..."
fi
shift 2
packages=("$@")
[ "${#packages[@]}" -gt 0 ] || die "no packages were given"

case "$arch" in
    aarch64) triple="aarch64-linux-android" ;;
    x86_64) triple="x86_64-linux-android" ;;
    *) die "unsupported architecture: $arch (use aarch64 or x86_64)" ;;
esac

if ! [[ "$app_id" =~ ^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$ ]]; then
    die "invalid application id: $app_id"
fi

for tool in curl tar make patch sha256sum dpkg-deb sed find install du; do
    command -v "$tool" >/dev/null 2>&1 || die "required tool not found: $tool"
done

ndk="${TP_NDK:-${ANDROID_NDK_LATEST_HOME:-${ANDROID_NDK_HOME:-}}}"
toolchain="$ndk/toolchains/llvm/prebuilt/linux-x86_64"
if [ -z "$ndk" ] || [ ! -d "$toolchain/bin" ]; then
    die "the Android NDK was not found; set TP_NDK"
fi
api=26
for tool in "${triple}${api}-clang" "${triple}${api}-clang++" llvm-ar llvm-ranlib llvm-strip llvm-nm; do
    [ -x "$toolchain/bin/$tool" ] || die "$tool was not found in the NDK"
done

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
work="$root/work/$app_id-$arch"
cache="$root/work/sources"
out="$root/debs/$app_id/$arch"
prefix="/data/data/$app_id/files/rootdir/usr"
deps="$work/deps"

rm -rf "$work" "$out"
mkdir -p "$work" "$cache" "$out" "$deps/.installed"

# ---------------------------------------------------------------- toolchain

export TP_PREFIX="$prefix"
export TP_ARCH="$arch"
export TP_TRIPLE="$triple"
export TP_API="$api"
export CC="$toolchain/bin/${triple}${api}-clang"
export CXX="$toolchain/bin/${triple}${api}-clang++"
export AR="$toolchain/bin/llvm-ar"
export RANLIB="$toolchain/bin/llvm-ranlib"
export STRIP="$toolchain/bin/llvm-strip"
export NM="$toolchain/bin/llvm-nm"
export CFLAGS="-Os -fPIC -ffunction-sections -fdata-sections"
export CXXFLAGS="$CFLAGS"
export CPPFLAGS="-I$deps$prefix/include"
export LDFLAGS="-L$deps$prefix/lib -Wl,--gc-sections -Wl,-rpath,$prefix/lib"
export PKG_CONFIG_LIBDIR="$deps$prefix/lib/pkgconfig:$deps$prefix/share/pkgconfig"
export PKG_CONFIG_SYSROOT_DIR="$deps"

# ---------------------------------------------------------------- default steps

# A recipe replaces any of these by defining a function with the same name.
tp_step_configure() {
    if [ -x ./configure ]; then
        # shellcheck disable=SC2086
        ./configure --host="$TP_TRIPLE" --prefix="$TP_PREFIX" --disable-nls ${TP_PKG_CONFIGURE_ARGS:-}
    fi
}

tp_step_make() {
    make -j"$(nproc)"
}

tp_step_install() {
    make install DESTDIR="$TP_STAGE"
}

# ---------------------------------------------------------------- helpers

# Downloads a source archive into the cache and checks its SHA-256. Prints the path of the file.
fetch_source() {
    local url="$1" sha="$2" file actual
    file="$cache/$(basename "$url")"
    if [ ! -f "$file" ]; then
        curl -fsSL --retry 5 --retry-delay 5 --retry-all-errors --connect-timeout 20 --max-time 600 \
            -o "$file.part" "$url" || die "the download failed: $url"
        mv "$file.part" "$file"
    fi
    actual="$(sha256sum "$file" | cut -d' ' -f1)"
    if [ "$actual" != "$sha" ]; then
        rm -f "$file"
        die "checksum mismatch for $(basename "$url"): expected $sha but got $actual (compare it with the checksum published by the project before you change the recipe)"
    fi
    printf '%s' "$file"
}

# Android has no /bin/sh and no /usr/bin/env, so scripts must point into the prefix.
fix_shebangs() {
    local base="$1" file
    while IFS= read -r file; do
        if [ "$(head -c 2 "$file" 2>/dev/null)" = "#!" ]; then
            sed -i -E "1s@^#![[:space:]]*(/usr)?/bin/(env[[:space:]]+)?@#!$prefix/bin/@" "$file"
        fi
    done < <(find "$base$prefix" -type f -perm -u+x 2>/dev/null)
}

strip_binaries() {
    local base="$1" file
    while IFS= read -r file; do
        "$STRIP" --strip-unneeded "$file" >/dev/null 2>&1 || true
    done < <(find "$base$prefix/bin" "$base$prefix/lib" "$base$prefix/libexec" -type f \
        \( -perm -u+x -o -name '*.so' -o -name '*.so.*' \) 2>/dev/null)
}

install_license() {
    local name="$1" docdir="$TP_STAGE$prefix/share/doc/$1" file found=0
    mkdir -p "$docdir"
    for file in ${TP_PKG_LICENSE_FILES:-}; do
        if [ -f "$file" ]; then
            install -m644 "$file" "$docdir/"
            found=1
        fi
    done
    if [ "$found" -eq 0 ]; then
        for file in LICENSE LICENSE.txt LICENSE.md COPYING COPYING.txt COPYRIGHT; do
            if [ -f "$file" ]; then
                install -m644 "$file" "$docdir/"
                found=1
                break
            fi
        done
    fi
    if [ "$found" -eq 0 ]; then
        echo "tp-build: warning: no license file was found for $name" >&2
    fi
}

write_deb() {
    local name="$1" version="$2" debroot="$work/deb/$1" size file
    rm -rf "$debroot"
    mkdir -p "$debroot"
    cp -a "$TP_STAGE/." "$debroot/"
    size="$(du -sk "$debroot" | cut -f1)"
    mkdir -p "$debroot/DEBIAN"
    {
        echo "Package: $name"
        echo "Version: $version"
        echo "Architecture: $arch"
        echo "Maintainer: Term-org"
        echo "Installed-Size: $size"
        if [ -n "$TP_PKG_DEPENDS" ]; then
            echo "Depends: $TP_PKG_DEPENDS"
        fi
        if [ -n "$TP_PKG_HOMEPAGE" ]; then
            echo "Homepage: $TP_PKG_HOMEPAGE"
        fi
        echo "Description: $TP_PKG_DESCRIPTION"
    } > "$debroot/DEBIAN/control"
    file="$out/${name}_${version}_${arch}.deb"
    dpkg-deb --root-owner-group -Zxz --build "$debroot" "$file" > /dev/null
    echo "built $(basename "$file") ($(du -h "$file" | cut -f1))"
}

# ---------------------------------------------------------------- building a package

build_package() {
    local name="$1"
    local dir="$root/packages/$name"
    [ -f "$dir/build.sh" ] || die "unknown package: $name"
    step "Package $name"

    # A subshell keeps the variables and functions of one recipe away from the next.
    (
        set -euo pipefail
        phase="start"
        trap 'rc=$?; if [ "$rc" -ne 0 ]; then echo "tp-build: $name failed during: $phase (exit code $rc)" >&2; fi' EXIT

        TP_PKG_NAME="$name"
        TP_PKG_VERSION=""
        TP_PKG_SRCURL=""
        TP_PKG_SHA256=""
        TP_PKG_DESCRIPTION=""
        TP_PKG_LICENSE=""
        TP_PKG_HOMEPAGE=""
        TP_PKG_DEPENDS=""
        TP_PKG_BUILD_DEPENDS=""
        TP_PKG_LICENSE_FILES=""
        TP_PKG_CONFIGURE_ARGS=""
        # shellcheck disable=SC1091
        . "$dir/build.sh"

        phase="checking the recipe"
        [ -n "$TP_PKG_VERSION" ] || die "$name: TP_PKG_VERSION is missing"
        [ -n "$TP_PKG_SRCURL" ] || die "$name: TP_PKG_SRCURL is missing"
        [ -n "$TP_PKG_DESCRIPTION" ] || die "$name: TP_PKG_DESCRIPTION is missing"
        [ -n "$TP_PKG_LICENSE" ] || die "$name: TP_PKG_LICENSE is missing"
        [[ "$TP_PKG_SHA256" =~ ^[0-9a-f]{64}$ ]] || die "$name: TP_PKG_SHA256 must be 64 lowercase hex digits"
        for dep in ${TP_PKG_BUILD_DEPENDS//,/ }; do
            [ -e "$deps/.installed/$dep" ] || die "$name needs $dep while it is built; list $dep before it in packages.toml"
        done

        phase="downloading the source"
        archive="$(fetch_source "$TP_PKG_SRCURL" "$TP_PKG_SHA256")"

        phase="unpacking the source"
        srcdir="$work/build/$name"
        rm -rf "$srcdir"
        mkdir -p "$srcdir"
        tar -xf "$archive" -C "$srcdir" --strip-components=1
        cd "$srcdir"

        phase="applying patches"
        for patch_file in "$dir"/*.patch; do
            [ -e "$patch_file" ] || continue
            patch -p1 < "$patch_file"
        done

        TP_STAGE="$work/stage/$name"
        rm -rf "$TP_STAGE"
        mkdir -p "$TP_STAGE"
        export TP_PKG_NAME TP_PKG_VERSION TP_STAGE

        phase="configure"
        tp_step_configure
        phase="make"
        tp_step_make
        phase="install"
        tp_step_install

        phase="post-processing"
        install_license "$name"
        rm -rf "$TP_STAGE$prefix/share/man" "$TP_STAGE$prefix/share/info" "$TP_STAGE$prefix/share/locale"
        find "$TP_STAGE" -name '*.la' -delete
        fix_shebangs "$TP_STAGE"
        strip_binaries "$TP_STAGE"

        phase="installing into the build sysroot"
        cp -a "$TP_STAGE/." "$deps/"
        touch "$deps/.installed/$name"

        phase="creating the package"
        write_deb "$name" "$TP_PKG_VERSION"
    )
}

# ---------------------------------------------------------------- main

step "Building for $app_id ($arch)"
echo "prefix: $prefix"
echo "ndk:    $ndk"
for name in "${packages[@]}"; do
    build_package "$name"
done

step "Done"
ls -lh "$out"