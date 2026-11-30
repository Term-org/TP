#!/usr/bin/env bash
# make-signing-key.sh - create the Ed25519 key pair that signs a repository.
#
# Usage: scripts/make-signing-key.sh [name]
#   name  term-packages (default) or term-community
#
# keys/<name>.pub        the public key, 64 hex digits: commit it and copy it to TermApp
# <name>-private-key.pem the private key: store it in a repository secret, then delete the file

set -euo pipefail

die() {
    echo "make-signing-key: $*" >&2
    exit 1
}

name="${1:-term-packages}"
[[ "$name" =~ ^[a-z][a-z0-9-]*$ ]] || die "invalid name: $name"
for tool in openssl tail od tr; do
    command -v "$tool" >/dev/null 2>&1 || die "required tool not found: $tool"
done

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pem="$root/$name-private-key.pem"
pub="$root/keys/$name.pub"
[ ! -e "$pub" ] || die "keys/$name.pub already exists; delete it only if you really want a new key"
[ ! -e "$pem" ] || die "$name-private-key.pem already exists"

mkdir -p "$root/keys"
umask 077
openssl genpkey -algorithm ed25519 -out "$pem"
openssl pkey -in "$pem" -pubout -outform DER | tail -c 32 | od -An -v -tx1 | tr -d ' \n' > "$pub"
echo >> "$pub"

echo "public key:  keys/$name.pub"
echo "  $(cat "$pub")"
echo "private key: $name-private-key.pem"
echo "  store its content in a repository secret (TERM_SIGN_KEY for TP), then delete the file"