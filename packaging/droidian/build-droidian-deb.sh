#!/usr/bin/env bash
set -euo pipefail

# Build a Droidian ARM64 .deb package from an already-installed staging tree.
# Usage: ./packaging/droidian/build-droidian-deb.sh <install-root> <version> [arch] [out-dir]

INSTALL_ROOT="${1:-out/install}"
VERSION="${2:-7.3.1.1-touchgram1}"
ARCH="${3:-arm64}"
OUT_DIR="${4:-out/deb}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_DIR="$(mktemp -d)"
trap 'rm -rf "$PKG_DIR"' EXIT

if [[ ! -d "$INSTALL_ROOT/usr" ]]; then
    echo "Error: $INSTALL_ROOT/usr not found" >&2
    exit 1
fi

mkdir -p "$PKG_DIR/DEBIAN" "$PKG_DIR/usr" "$OUT_DIR"
cp -a "$INSTALL_ROOT/usr/." "$PKG_DIR/usr/"

# Install Droidian mobile wrapper helper.
install -m 0755 "$SCRIPT_DIR/touchgram-droidian" "$PKG_DIR/usr/bin/touchgram-droidian"

sed -e "s|@VERSION@|${VERSION}|g" \
    -e "s|@ARCH@|${ARCH}|g" \
    "$SCRIPT_DIR/control.in" > "$PKG_DIR/DEBIAN/control"

chmod 0755 "$PKG_DIR/DEBIAN"
chmod 0644 "$PKG_DIR/DEBIAN/control"

DEB_PATH="${OUT_DIR}/touchgram_${VERSION}_${ARCH}.deb"
dpkg-deb --build --root-owner-group "$PKG_DIR" "$DEB_PATH"
echo "Built: $DEB_PATH"
