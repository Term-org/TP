#!/usr/bin/env bash
# tp-hash.sh - download a source archive and print its SHA-256.
#
# Usage: scripts/tp-hash.sh <https-url>
#
# Compare the result with the checksum that the project itself publishes.

set -euo pipefail

url="${1:-}"
if [ -z "$url" ]; then
    echo "usage: tp-hash.sh <url>" >&2
    exit 2
fi
case "$url" in
    https://*) ;;
    *)
        echo "tp-hash: the URL must start with https://" >&2
        exit 2
        ;;
esac

curl -fsSL --retry 5 --retry-delay 5 --retry-all-errors --connect-timeout 20 --max-time 600 "$url" \
    | sha256sum | cut -d' ' -f1