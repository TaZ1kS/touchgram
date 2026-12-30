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
SHLIB_DIR="$(mktemp -d)"
trap 'rm -rf "$PKG_DIR" "$SHLIB_DIR"' EXIT

if [[ ! -d "$INSTALL_ROOT/usr" ]]; then
    echo "Error: $INSTALL_ROOT/usr not found" >&2
    exit 1
fi

mkdir -p "$PKG_DIR/DEBIAN" "$PKG_DIR/usr" "$OUT_DIR"
cp -a "$INSTALL_ROOT/usr/." "$PKG_DIR/usr/"

# Strip unneeded debug symbols from the main binary to keep the .deb slim.
if [[ -f "$PKG_DIR/usr/bin/touchgram" ]] && command -v strip >/dev/null 2>&1; then
    strip --strip-unneeded "$PKG_DIR/usr/bin/touchgram" || true
fi

# Install Droidian mobile wrapper helper.
install -m 0755 "$SCRIPT_DIR/touchgram-droidian" "$PKG_DIR/usr/bin/touchgram-droidian"

# Compute exact runtime shared-library dependencies when dpkg-shlibdeps is available.
FALLBACK_DEPENDS="libc6 (>= 2.36), libstdc++6, libglib2.0-0, feedbackd | default-dbus-session-bus, qt6-wayland | libqt5waylandclient5"
DEPENDS="$FALLBACK_DEPENDS"
if [[ -f "$PKG_DIR/usr/bin/touchgram" ]] && command -v dpkg-shlibdeps >/dev/null 2>&1; then
    mkdir -p "$SHLIB_DIR/debian"
    cat > "$SHLIB_DIR/debian/control" <<EOF
Source: touchgram

Package: touchgram
Architecture: ${ARCH}
Description: Touchgram
EOF
    if (cd "$SHLIB_DIR" && dpkg-shlibdeps -O "$PKG_DIR/usr/bin/touchgram" > "$SHLIB_DIR/shlibs.out" 2>"$SHLIB_DIR/shlibs.err"); then
        SHLIBS="$(sed -n 's/^shlibs:Depends=//p' "$SHLIB_DIR/shlibs.out" | tr -d '\n')"
        if [[ -n "$SHLIBS" ]]; then
            DEPENDS="${SHLIBS}, qt6-wayland, feedbackd | default-dbus-session-bus"
            echo "Computed runtime Depends via dpkg-shlibdeps."
        fi
    else
        echo "[warn] dpkg-shlibdeps failed, using fallback Depends:" >&2
        cat "$SHLIB_DIR/shlibs.err" >&2 || true
    fi
fi

# Escape sed replacement specials in DEPENDS.
DEPENDS_ESC="$(printf '%s' "$DEPENDS" | sed -e 's/[&|\\]/\\&/g')"
sed -e "s|@VERSION@|${VERSION}|g" \
    -e "s|@ARCH@|${ARCH}|g" \
    -e "s|@DEPENDS@|${DEPENDS_ESC}|g" \
    "$SCRIPT_DIR/control.in" > "$PKG_DIR/DEBIAN/control"

chmod 0755 "$PKG_DIR/DEBIAN"
chmod 0644 "$PKG_DIR/DEBIAN/control"

DEB_PATH="${OUT_DIR}/touchgram_${VERSION}_${ARCH}.deb"
dpkg-deb --build --root-owner-group "$PKG_DIR" "$DEB_PATH"
echo "Built: $DEB_PATH"
