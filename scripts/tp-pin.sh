#!/usr/bin/env bash
# tp-pin.sh - record the checksums of the sources of recipes.
#
# Usage: scripts/tp-pin.sh [--force] [package...]
#
# Without package names every recipe is looked at. A recipe that already has a checksum is left
# alone unless --force is given. Every source address of the recipe (TP_PKG_SRCURL and
# TP_PKG_SRCURL_MIRRORS) is downloaded; they must be archives and they must agree.

set -euo pipefail

die() {
    echo "tp-pin: $*" >&2
    exit 1
}

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=scripts/tp-fetch.sh
. "$root/scripts/tp-fetch.sh"

for tool in curl tar sha256sum sed grep sort; do
    command -v "$tool" >/dev/null 2>&1 || die "required tool not found: $tool"
done

force=0
names=()
for arg in "$@"; do
    case "$arg" in
        --force) force=1 ;;
        -*) die "unknown option: $arg" ;;
        *)
            [[ "$arg" =~ ^[a-z0-9][a-z0-9+._-]*$ ]] || die "invalid package name: $arg"
            names+=("$arg")
            ;;
    esac
done
if [ "${#names[@]}" -eq 0 ]; then
    for dir in "$root"/packages/*/; do
        names+=("$(basename "$dir")")
    done
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
failed=0

for name in "${names[@]}"; do
    recipe="$root/packages/$name/build.sh"
    [ -f "$recipe" ] || die "unknown package: $name"

    mapfile -t info < <(
        TP_PKG_SHA256=""
        TP_PKG_SRCURL=""
        TP_PKG_SRCURL_MIRRORS=""
        TP_PKG_VERSION=""
        # shellcheck disable=SC1090
        . "$recipe"
        printf '%s\n%s\n%s\n' "$TP_PKG_SHA256" "$TP_PKG_SRCURL" "$TP_PKG_SRCURL_MIRRORS"
    )
    current="${info[0]:-}"
    primary="${info[1]:-}"
    mirrors="${info[2]:-}"

    if [ -n "$current" ] && [ "$force" -eq 0 ]; then
        echo "$name: already pinned"
        continue
    fi
    [ -n "$primary" ] || die "$name: TP_PKG_SRCURL is empty"
    grep -q '^TP_PKG_SHA256=' "$recipe" || die "$name: the recipe has no TP_PKG_SHA256= line"

    echo "$name: downloading"
    hashes=()
    total=0
    for url in $primary $mirrors; do
        total=$((total + 1))
        rm -f "$tmp/source"
        if tp_download "$url" "$tmp/source"; then
            hashes+=("$(tp_sha256 "$tmp/source")")
        fi
    done

    if [ "${#hashes[@]}" -eq 0 ]; then
        echo "tp-pin: $name: no source could be downloaded" >&2
        failed=1
        continue
    fi
    if [ "$(printf '%s\n' "${hashes[@]}" | sort -u | wc -l)" -ne 1 ]; then
        echo "tp-pin: $name: the sources disagree, nothing was pinned:" >&2
        printf '  %s\n' "${hashes[@]}" >&2
        failed=1
        continue
    fi

    hash="${hashes[0]}"
    sed -i -E "s/^TP_PKG_SHA256=.*/TP_PKG_SHA256=$hash/" "$recipe"
    grep -q "^TP_PKG_SHA256=$hash\$" "$recipe" || die "$name: could not write the checksum"
    if [ "${#hashes[@]}" -ge 2 ]; then
        echo "$name: $hash (${#hashes[@]} of $total sources agree)"
    else
        echo "$name: $hash (single source: compare it with the checksum of the project)"
    fi
done

exit "$failed"