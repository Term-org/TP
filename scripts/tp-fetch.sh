#!/usr/bin/env bash
# tp-fetch.sh - download helpers shared by tp-build.sh and tp-pin.sh. Sourced, not run.

tp_agent="term-packages/1.0 (+https://github.com/Term-org/TP)"

# Downloads one URL and checks that the answer is an archive. A web page (a bot check, an error
# page) is reported with its first lines instead of being hashed.
tp_download() {
    local url="$1" dest="$2" code
    rm -f "$dest.part"
    code="$(curl -sSL --retry 3 --retry-delay 5 --retry-all-errors --connect-timeout 20 --max-time 900 \
        -A "$tp_agent" -o "$dest.part" -w '%{http_code}' "$url" 2>/dev/null)" || code="000"
    if [ "$code" != "200" ]; then
        echo "  $url -> HTTP $code" >&2
        rm -f "$dest.part"
        return 1
    fi
    if ! tar -tf "$dest.part" >/dev/null 2>&1; then
        echo "  $url -> the answer is not an archive; it starts with:" >&2
        head -c 300 "$dest.part" | tr -c '[:print:]\n' '?' | head -n 5 | sed 's/^/      /' >&2
        echo >&2
        rm -f "$dest.part"
        return 1
    fi
    mv "$dest.part" "$dest"
}

tp_sha256() {
    sha256sum "$1" | cut -d' ' -f1
}

# Fetches a source archive from the first URL that delivers the pinned checksum.
# Usage: tp_fetch <cache dir> <sha256> <url>...   Prints the path of the file.
tp_fetch() {
    local cache="$1" sha="$2" url file actual
    shift 2
    mkdir -p "$cache"
    for url in "$@"; do
        file="$cache/$(printf '%s' "$url" | sha256sum | cut -c1-12)-$(basename "$url")"
        if [ -f "$file" ] && [ "$(tp_sha256 "$file")" = "$sha" ]; then
            printf '%s' "$file"
            return 0
        fi
        rm -f "$file"
        if ! tp_download "$url" "$file" >&2; then
            continue
        fi
        actual="$(tp_sha256 "$file")"
        if [ "$actual" = "$sha" ]; then
            printf '%s' "$file"
            return 0
        fi
        echo "  $url -> checksum mismatch: expected $sha but got $actual" >&2
        rm -f "$file"
    done
    return 1
}