#!/usr/bin/env bash
# build-apt-repo.sh - turn built .deb files into signed repositories, one per application id.
#
# Usage: scripts/build-apt-repo.sh <incoming> <site>
#   incoming  folder with one sub folder per build: debs-<application-id>-<arch>/*.deb
#   site      output folder, published with GitHub Pages
#
# Environment:
#   TERM_SIGN_KEY_FILE    Ed25519 private key (PEM) that signs the Release files (required)
#   TERM_PUBLIC_KEY       file with the matching public key, 64 hex digits (default: keys/term-packages.pub)
#   TERM_PUBLIC_KEY_NAME  name of the public key in the site (default: term-packages.pub)
#   TERM_REPO_ORIGIN      Origin field of Release (default: Term)
#   TERM_REPO_LABEL       Label field of Release (default: Term Packages)

set -euo pipefail

die() {
    echo "build-apt-repo: $*" >&2
    exit 1
}

incoming="${1:-}"
site="${2:-}"
[ -n "$incoming" ] && [ -n "$site" ] || die "usage: build-apt-repo.sh <incoming> <site>"
[ -d "$incoming" ] || die "not a folder: $incoming"

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
public_key="${TERM_PUBLIC_KEY:-$root/keys/term-packages.pub}"
public_name="${TERM_PUBLIC_KEY_NAME:-term-packages.pub}"
sign_key="${TERM_SIGN_KEY_FILE:-}"

for tool in dpkg-scanpackages apt-ftparchive gzip xz openssl od tr tail du cut; do
    command -v "$tool" >/dev/null 2>&1 || die "required tool not found: $tool"
done
[ -f "$public_key" ] || die "public key not found: $public_key"
[ -n "$sign_key" ] && [ -f "$sign_key" ] || die "TERM_SIGN_KEY_FILE is not set or the file does not exist"

expected="$(tr -d ' \n\r' < "$public_key")"
[[ "$expected" =~ ^[0-9a-f]{64}$ ]] || die "the public key must be 64 hex digits"
actual="$(openssl pkey -in "$sign_key" -pubout -outform DER | tail -c 32 | od -An -v -tx1 | tr -d ' \n')"
[ "$actual" = "$expected" ] || die "the signing key does not match $public_key"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
openssl pkey -in "$sign_key" -pubout -out "$work/public.pem"

rm -rf "$site"
mkdir -p "$site"

declare -A arches=()
for dir in "$incoming"/debs-*/; do
    [ -d "$dir" ] || continue
    name="$(basename "$dir")"
    name="${name#debs-}"
    arch="${name##*-}"
    app="${name%-*}"
    case "$arch" in
        aarch64|arm|x86_64) ;;
        *) die "unexpected architecture in $dir" ;;
    esac
    [[ "$app" =~ ^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$ ]] || die "unexpected application id in $dir"

    shopt -s nullglob
    debs=("$dir"*.deb)
    shopt -u nullglob
    [ "${#debs[@]}" -gt 0 ] || die "there are no packages in $dir"

    mkdir -p "$site/$app/pool/main"
    cp "${debs[@]}" "$site/$app/pool/main/"
    arches[$app]="${arches[$app]:-} $arch"
done
[ "${#arches[@]}" -gt 0 ] || die "there are no builds in $incoming"

for app in "${!arches[@]}"; do
    repo="$site/$app"
    dists="$repo/dists/stable"
    list=""
    for arch in ${arches[$app]}; do
        bindir="$dists/main/binary-$arch"
        mkdir -p "$bindir"
        if ! ( cd "$repo" && dpkg-scanpackages --multiversion --arch "$arch" pool/main /dev/null ) > "$bindir/Packages" 2> "$work/scan.log"; then
            cat "$work/scan.log" >&2
            die "dpkg-scanpackages failed for $app ($arch)"
        fi
        [ -s "$bindir/Packages" ] || die "the package list of $app ($arch) is empty"
        gzip -9nc "$bindir/Packages" > "$bindir/Packages.gz"
        xz -9e -c "$bindir/Packages" > "$bindir/Packages.xz"
        list="$list $arch"
    done

    apt-ftparchive \
        -o APT::FTPArchive::Release::Origin="${TERM_REPO_ORIGIN:-Term}" \
        -o APT::FTPArchive::Release::Label="${TERM_REPO_LABEL:-Term Packages}" \
        -o APT::FTPArchive::Release::Suite=stable \
        -o APT::FTPArchive::Release::Codename=stable \
        -o APT::FTPArchive::Release::Architectures="${list# }" \
        -o APT::FTPArchive::Release::Components=main \
        release "$dists" > "$work/Release"
    cp "$work/Release" "$dists/Release"

    openssl pkeyutl -sign -inkey "$sign_key" -rawin -in "$dists/Release" -out "$work/Release.sig.bin"
    openssl pkeyutl -verify -pubin -inkey "$work/public.pem" -rawin -in "$dists/Release" -sigfile "$work/Release.sig.bin" > /dev/null \
        || die "the new signature of $app does not verify"
    sig="$(od -An -v -tx1 "$work/Release.sig.bin" | tr -d ' \n')"
    [ "${#sig}" -eq 128 ] || die "the signature has an unexpected length"
    printf '%s\n' "$sig" > "$dists/Release.sig"

    cp "$public_key" "$repo/$public_name"
    echo "$app:${arches[$app]}"
done

touch "$site/.nojekyll"
{
    echo "<!doctype html><meta charset=\"utf-8\"><title>${TERM_REPO_LABEL:-Term Packages}</title>"
    echo "<h1>${TERM_REPO_LABEL:-Term Packages}</h1><ul>"
    for app in "${!arches[@]}"; do
        echo "<li>$app</li>"
    done
    echo "</ul>"
} > "$site/index.html"

size_mb="$(du -sm "$site" | cut -f1)"
echo "site size: ${size_mb} MB"
[ "$size_mb" -le 900 ] || die "the site is larger than 900 MB; GitHub Pages allows 1 GB"