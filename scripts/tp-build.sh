#!/usr/bin/env bash
# tp-build.sh - build packages for one app and one architecture with the Android NDK.
#
# Usage: scripts/tp-build.sh <application-id> <arch> <package>...
#   application-id  Android applicationId, for example app.term.one
#   arch            aarch64, arm or x86_64
#   package         names of directories under packages/, in build order
#
# Environment:
#   TP_NDK          path of the Android NDK (default: ANDROID_NDK_LATEST_HOME, then ANDROID_NDK_HOME)
#   TP_KEEP_GOING   1 to go on when a package fails (packages that need it are skipped)
#
# Result: debs/<application-id>/<arch>/<name>_<version>_<arch>.deb
#         work/<application-id>-<arch>/logs/<name>.log

set -euo pipefail

die() {
    echo "tp-build: $*" >&2
    exit 1
}

step() {
    echo
    echo "==> $*"
}

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/tp-fetch.sh
. "$root/scripts/tp-fetch.sh"

app_id="${1:-}"
arch="${2:-}"
if [ -z "$app_id" ] || [ -z "$arch" ]; then
    die "usage: tp-build.sh <application-id> <arch> <package>..."
fi
shift 2
packages=("$@")
[ "${#packages[@]}" -gt 0 ] || die "no packages were given"
keep_going="${TP_KEEP_GOING:-0}"

case "$arch" in
    aarch64)
        triple="aarch64-linux-android"
        host="aarch64-linux-android"
        ;;
    arm)
        triple="armv7a-linux-androideabi"
        host="arm-linux-androideabi"
        ;;
    x86_64)
        triple="x86_64-linux-android"
        host="x86_64-linux-android"
        ;;
    *) die "unsupported architecture: $arch (use aarch64, arm or x86_64)" ;;
esac

if ! [[ "$app_id" =~ ^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$ ]]; then
    die "invalid application id: $app_id"
fi

for tool in curl tar make patch sha256sum dpkg-deb sed find install du gcc xz bzip2; do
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

work="$root/work/$app_id-$arch"
cache="$root/work/sources"
out="$root/debs/$app_id/$arch"
logs="$work/logs"
prefix="/data/data/$app_id/files/rootdir/usr"
deps="$work/deps"

rm -rf "$work" "$out"
mkdir -p "$work" "$cache" "$out" "$logs" "$deps/.installed"

# ---------------------------------------------------------------- toolchain

export TP_PREFIX="$prefix"
export TP_ARCH="$arch"
export TP_HOST="$host"
export TP_TRIPLE="$triple"
case "$arch" in
    aarch64) export TP_RUST_TARGET="aarch64-linux-android" ;;
    arm) export TP_RUST_TARGET="armv7-linux-androideabi" ;;
    x86_64) export TP_RUST_TARGET="x86_64-linux-android" ;;
esac
export TP_API="$api"
export TP_DEPS="$deps"
export TP_NDK="$ndk"
export TP_TOOLCHAIN="$toolchain"
export CC="$toolchain/bin/${triple}${api}-clang"
export CXX="$toolchain/bin/${triple}${api}-clang++"
export AR="$toolchain/bin/llvm-ar"
export RANLIB="$toolchain/bin/llvm-ranlib"
export STRIP="$toolchain/bin/llvm-strip"
export NM="$toolchain/bin/llvm-nm"
export CC_FOR_BUILD="gcc -std=gnu17"
export BUILD_CC="gcc -std=gnu17"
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
        ./configure --host="$TP_HOST" --prefix="$TP_PREFIX" --disable-nls ${TP_PKG_CONFIGURE_ARGS:-}
    fi
}

tp_step_make() {
    make -j"$(nproc)"
}

tp_step_install() {
    make install DESTDIR="$TP_STAGE"
}

# ---------------------------------------------------------------- helpers

# Android has no /bin/sh and no /usr/bin/env, so scripts must point into the prefix.
fix_shebangs() {
    local base="$1" file
    while IFS= read -r file; do
        if [ "$(head -c 2 "$file" 2>/dev/null)" = "#!" ]; then
            sed -i -E "1s@^#![[:space:]]*(/usr)?/bin/(env[[:space:]]+)?@#!$prefix/bin/@" "$file"
        fi
    done < <(find "$base$prefix" -type f -perm -u+x 2>/dev/null)
}

# A link that points into the staging folder would be broken on the phone; make it relative.
fix_symlinks() {
    local base="$1" link target relative
    while IFS= read -r link; do
        target="$(readlink "$link")"
        case "$target" in
            "$base"/*)
                relative="$(realpath -m --relative-to="$(dirname "$link")" "$target")"
                ln -sfn "$relative" "$link"
                ;;
        esac
    done < <(find "$base" -type l)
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

# Prints one variable of a recipe.
recipe_value() {
    (
        TP_PKG_BUILD_DEPENDS=""
        # shellcheck disable=SC1090
        . "$root/packages/$1/build.sh" >/dev/null 2>&1
        printf '%s' "${!2:-}"
    )
}

# ---------------------------------------------------------------- building a package

# Runs in a subshell, so the variables and functions of one recipe never reach the next one.
recipe_build() {
    set -euo pipefail
    name="$1"
    dir="$root/packages/$name"
    export TP_RECIPE_DIR="$dir"
    phase="start"
    trap 'rc=$?; if [ "$rc" -ne 0 ]; then echo "tp-build: $name failed during: $phase (exit code $rc)" >&2; fi' EXIT

    TP_PKG_NAME="$name"
    TP_PKG_VERSION=""
    TP_PKG_SRCURL=""
    TP_PKG_SRCURL_MIRRORS=""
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
    [ -n "$TP_PKG_SHA256" ] || die "$name: the checksum of the source is not pinned; run the Pin sources workflow"
    [[ "$TP_PKG_SHA256" =~ ^[0-9a-f]{64}$ ]] || die "$name: TP_PKG_SHA256 must be 64 lowercase hex digits"
    for dep in ${TP_PKG_BUILD_DEPENDS//,/ }; do
        [ -e "$deps/.installed/$dep" ] || die "$name needs $dep while it is built; list $dep before it in packages.toml"
    done

    phase="downloading the source"
    # shellcheck disable=SC2086
    archive="$(tp_fetch "$cache" "$TP_PKG_SHA256" $TP_PKG_SRCURL $TP_PKG_SRCURL_MIRRORS)" \
        || die "$name: no source address delivered the pinned checksum (see the lines above)"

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
    fix_symlinks "$TP_STAGE"
    fix_shebangs "$TP_STAGE"
    strip_binaries "$TP_STAGE"

    phase="installing into the build sysroot"
    cp -a "$TP_STAGE/." "$deps/"
    touch "$deps/.installed/$name"

    phase="creating the package"
    write_deb "$name" "$TP_PKG_VERSION"
}

build_package() {
    local name="$1"
    if [ ! -f "$root/packages/$name/build.sh" ]; then
        echo "tp-build: unknown package: $name" >&2
        return 1
    fi
    step "Package $name"
    ( recipe_build "$name" ) 2>&1 | tee "$logs/$name.log"
}

show_failure() {
    local log="$logs/$1.log"
    echo
    echo "---- $1: lines that mention errors ----"
    { grep -nE 'error:|Error [0-9]|fatal|undefined reference|No such file|cannot find|not found|checksum mismatch|failed' "$log" | grep -v 'Werror' | tail -n 25; } || true
    echo "---- $1: last 25 lines ----"
    tail -n 25 "$log" || true
}

# True when none of the build dependencies of a package failed or was skipped.
deps_ok() {
    local dep
    for dep in $(recipe_value "$1" TP_PKG_BUILD_DEPENDS | tr ',' ' '); do
        case " ${failed[*]:-} ${skipped[*]:-} " in
            *" $dep "*) return 1 ;;
        esac
    done
    return 0
}

# ---------------------------------------------------------------- main

step "Building for $app_id ($arch)"
echo "prefix: $prefix"
echo "ndk:    $ndk"

built=()
failed=()
skipped=()
for name in "${packages[@]}"; do
    [[ "$name" =~ ^[a-z0-9][a-z0-9+._-]*$ ]] || die "invalid package name: $name"
    if ! deps_ok "$name"; then
        skipped+=("$name")
        echo
        echo "==> Skipping $name: a package it needs was not built"
        continue
    fi

    # -e must stay off around the call: inside it the status is read, not acted on.
    set +e
    build_package "$name"
    status=$?
    set -e

    if [ "$status" -eq 0 ]; then
        built+=("$name")
    else
        failed+=("$name")
        show_failure "$name"
        if [ "$keep_going" != "1" ]; then
            die "$name failed"
        fi
    fi
done

step "Summary for $app_id ($arch)"
echo "built:   ${built[*]:-none}"
echo "failed:  ${failed[*]:-none}"
echo "skipped: ${skipped[*]:-none}"
if [ "${#failed[@]}" -gt 0 ]; then
    for name in "${failed[@]}"; do
        echo "::warning::$name failed for $app_id ($arch)"
    done
fi
if [ "${#skipped[@]}" -gt 0 ]; then
    for name in "${skipped[@]}"; do
        echo "::warning::$name was skipped for $app_id ($arch)"
    done
fi
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    {
        echo "### $app_id ($arch)"
        echo
        echo "- built: ${built[*]:-none}"
        echo "- failed: ${failed[*]:-none}"
        echo "- skipped: ${skipped[*]:-none}"
        if [ "${#failed[@]}" -gt 0 ]; then
            for name in "${failed[@]}"; do
                echo
                echo "#### $name"
                echo '```'
                { grep -nE 'error:|Error [0-9]|fatal|undefined reference|No such file|cannot find|not found|checksum mismatch|failed' "$logs/$name.log" | grep -v 'Werror' | tail -n 15; } || true
                echo '```'
            done
        fi
    } >> "$GITHUB_STEP_SUMMARY"
fi
[ "${#built[@]}" -gt 0 ] || die "no package was built"
ls -lh "$out"