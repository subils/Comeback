#!/bin/sh
# Draws the images in docs/. With a folder as argument, the portfolio card goes there.
set -e
cd "$(dirname "$0")"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
swiftc -O images.swift -o "$tmp/images"
"$tmp/images" .. "$@"
