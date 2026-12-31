#!/usr/bin/env bash
set -euo pipefail

# Touchgram native ARM64 build script for Debian Trixie / Droidian.
# Designed to run inside debian:trixie (arm64) with:
#   /work        - repository checkout
#   /deps-prefix - cached install prefix for pinned upstream libs
#   /ccache      - persistent ccache directory

export DEBIAN_FRONTEND=noninteractive
export CCACHE_DIR="${CCACHE_DIR:-/ccache}"
export CCACHE_MAXSIZE="${CCACHE_MAXSIZE:-6G}"
export DEPS_PREFIX="${DEPS_PREFIX:-/deps-prefix}"
export WORK_DIR="${WORK_DIR:-/work}"
export DEB_VERSION="${DEB_VERSION:-7.3.1.1-touchgram1}"
export NPROC="${NPROC:-$(nproc)}"

mkdir -p "$DEPS_PREFIX" "$CCACHE_DIR" /tmp/deps-src

echo "=== Touchgram ARM64 build (Debian Trixie) ==="
echo "Arch: $(dpkg --print-architecture), CPUs: $NPROC, Version: $DEB_VERSION"

# 1. Install build dependencies.
apt-get update
BASE_PKGS=(
    build-essential cmake ninja-build pkg-config git python3 dpkg-dev
    autoconf automake libtool
    ccache lld gperf curl wget ca-certificates file binutils
    qt6-base-dev qt6-base-private-dev qt6-declarative-dev qt6-svg-dev
    qt6-wayland-dev qt6-image-formats-plugins qt6-5compat-dev qt6-shader-baker
    libkf6coreaddons-dev
    libglib2.0-dev libdbus-1-dev gobject-introspection libglibmm-2.68-dev
    libavcodec-dev libavfilter-dev libavformat-dev libavutil-dev
    libswresample-dev libswscale-dev
    libopenal-dev libopus-dev libvpx-dev libdav1d-dev
    libpulse-dev libpipewire-0.3-dev libasound2-dev
    libssl-dev zlib1g-dev libminizip-dev liblz4-dev liblzma-dev libxxhash-dev
    libpango1.0-dev libcairo2-dev
    libhunspell-dev libboost-regex-dev libjpeg-dev libwebp-dev
    libavif-dev libheif-dev libjxl-dev libprotobuf-dev libabsl-dev
    libqrcodegencpp-dev libexpected-dev librange-v3-dev
    libsigc++-3.0-dev liblcms2-dev libbrotli-dev libhwy-dev
    libxcb1-dev libxcb-keysyms1-dev libxcb-icccm4-dev libxcb-image0-dev
    libxcb-record0-dev libxcb-screensaver0-dev libxcb-shape0-dev
    libxcb-xfixes0-dev libxcb-cursor-dev libxcb-render-util0-dev
    libxcb-randr0-dev libxcb-sync-dev libxcb-xkb-dev
    libxkbcommon-dev libxkbcommon-x11-dev libxcomposite-dev
    libxdamage-dev libxrandr-dev libxtst-dev libxv-dev
    libwayland-dev wayland-protocols libdrm-dev libgbm-dev libegl-dev libgl-dev
)
OPTIONAL_PKGS=(
    qt6-wayland-private-dev
    libgirepository1.0-dev
    libgirepository-2.0-dev
    libopenh264-dev
    librnnoise-dev
    libmsgsl-dev
    libgsl-dev
    libcmark-gfm-dev
    libcmark-gfm-extensions-dev
    libfido2-dev
    libcbor-dev
    libzxcvbn-dev
    libqt6opengl6-dev
    libqt6gui6
)

INSTALL_PKGS=("${BASE_PKGS[@]}")
for pkg in "${OPTIONAL_PKGS[@]}"; do
    if apt-cache show "$pkg" >/dev/null 2>&1; then
        INSTALL_PKGS+=("$pkg")
    else
        echo "[skip optional pkg] $pkg (not found in APT)"
    fi
done

apt-get install -y --no-install-recommends "${INSTALL_PKGS[@]}"
git config --global --add safe.directory '*'

echo "=== Qt6 version ==="
dpkg-query -W -f='${Package}: ${Version}\n' qt6-base-dev libavcodec-dev 2>/dev/null || true

export CMAKE_PREFIX_PATH="$DEPS_PREFIX${CMAKE_PREFIX_PATH:+:$CMAKE_PREFIX_PATH}"
export PKG_CONFIG_PATH="$DEPS_PREFIX/lib/pkgconfig:$DEPS_PREFIX/lib/aarch64-linux-gnu/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"

# 2. Fetch desktop-app/patches (used by wallet-engine).
PATCHES_COMMIT="f7433965ed33996c641a822c78a81eef3526c9e7"
ensure_patches() {
    if [[ ! -d /tmp/deps-src/patches ]]; then
        git init /tmp/deps-src/patches
        git -C /tmp/deps-src/patches remote add origin https://github.com/desktop-app/patches.git
        git -C /tmp/deps-src/patches fetch --depth=1 origin "$PATCHES_COMMIT"
        git -C /tmp/deps-src/patches reset --hard FETCH_HEAD
    fi
}

# 3. Build & cache pinned upstream dependencies into $DEPS_PREFIX.
if [[ ! -f "$DEPS_PREFIX/.built-ada" ]]; then
    echo "=== Building ada v3.2.9 ==="
    rm -rf /tmp/deps-src/ada
    git clone -b v3.2.9 --depth=1 https://github.com/ada-url/ada.git /tmp/deps-src/ada
    cmake -S /tmp/deps-src/ada -B /tmp/deps-src/ada/build -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="$DEPS_PREFIX" \
        -DADA_TESTING=OFF \
        -DADA_TOOLS=OFF \
        -DADA_INCLUDE_URL_PATTERN=OFF \
        -DBUILD_SHARED_LIBS=OFF \
        -DCMAKE_POSITION_INDEPENDENT_CODE=ON
    cmake --build /tmp/deps-src/ada/build --parallel "$NPROC"
    cmake --install /tmp/deps-src/ada/build
    rm -rf /tmp/deps-src/ada
    touch "$DEPS_PREFIX/.built-ada"
else
    echo "[cached] ada"
fi

if [[ ! -f "$DEPS_PREFIX/.built-tde2e" ]]; then
    echo "=== Building tde2e (tdlib) ==="
    rm -rf /tmp/deps-src/tde2e
    git init /tmp/deps-src/tde2e
    git -C /tmp/deps-src/tde2e remote add origin https://github.com/tdlib/td.git
    git -C /tmp/deps-src/tde2e fetch --depth=1 origin 51743dfd01dff6179e2d8f7095729caa4e2222e9
    git -C /tmp/deps-src/tde2e reset --hard FETCH_HEAD
    cmake -S /tmp/deps-src/tde2e -B /tmp/deps-src/tde2e/build -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="$DEPS_PREFIX" \
        -DTD_E2E_ONLY=ON
    cmake --build /tmp/deps-src/tde2e/build --parallel "$NPROC"
    cmake --install /tmp/deps-src/tde2e/build
    rm -rf /tmp/deps-src/tde2e
    touch "$DEPS_PREFIX/.built-tde2e"
else
    echo "[cached] tde2e"
fi

if [[ ! -f "$DEPS_PREFIX/.built-tdesktop_rust" ]]; then
    echo "=== Building tdesktop_rust (tlottie + wallet-engine) ==="
    ensure_patches
    export RUSTUP_HOME=/tmp/rustup
    export CARGO_HOME=/tmp/cargo
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs -o /tmp/rustup-init.sh
    if ! sh /tmp/rustup-init.sh -y --no-modify-path --profile minimal --default-toolchain 1.96.1; then
        echo "[warn] Rust 1.96.1 unavailable, falling back to stable"
        sh /tmp/rustup-init.sh -y --no-modify-path --profile minimal --default-toolchain stable
    fi
    rm -f /tmp/rustup-init.sh
    export PATH="$CARGO_HOME/bin:$PATH"
    rustc --version

    rm -rf /tmp/deps-src/tlottie /tmp/deps-src/wallet-engine /tmp/deps-src/tdesktop_rust
    git init /tmp/deps-src/tlottie
    git -C /tmp/deps-src/tlottie remote add origin https://github.com/dkaraush/tlottie.git
    git -C /tmp/deps-src/tlottie fetch --depth=1 origin 92df98dc209bc39b1e567ec74a8c86a0af5239de
    git -C /tmp/deps-src/tlottie reset --hard FETCH_HEAD

    git init /tmp/deps-src/wallet-engine
    git -C /tmp/deps-src/wallet-engine remote add origin https://github.com/i582/wallet-engine.git
    git -C /tmp/deps-src/wallet-engine fetch --depth=1 origin e59e0d89d7ee90c388bf36e3334c5b276f396697
    git -C /tmp/deps-src/wallet-engine reset --hard FETCH_HEAD
    if [[ -f /tmp/deps-src/patches/wallet-engine.patch ]]; then
        git -C /tmp/deps-src/wallet-engine apply /tmp/deps-src/patches/wallet-engine.patch
    fi
    # Unpin yanked serde = "=1.0.229" so cargo resolves an available 1.0.x release.
    find /tmp/deps-src/wallet-engine -name Cargo.toml -exec sed -i 's/"=1\.0\.229"/"^1.0"/g' {} +

    cargo new --lib --vcs none /tmp/deps-src/tdesktop_rust
    pushd /tmp/deps-src/tdesktop_rust >/dev/null
    printf 'pub use ::tlottie;\npub use ::wallet_engine;\n' > src/lib.rs
    cargo add --path ../tlottie --features c-api
    cargo add --path ../wallet-engine
    cargo rustc --lib --release \
        --crate-type staticlib --crate-type cdylib \
        --config "profile.release.opt-level=3" \
        --config "profile.release.lto='off'" \
        --config "profile.release.codegen-units=1" \
        --config "profile.release.panic='unwind'" \
        -- --print native-static-libs
    mkdir -p "$DEPS_PREFIX/lib" "$DEPS_PREFIX/include/tlottie" "$DEPS_PREFIX/include/wallet_engine"
    objcopy --strip-debug target/release/libtdesktop_rust.a "$DEPS_PREFIX/lib/libtdesktop_rust.a"
    cp ../tlottie/include/tlottie.h "$DEPS_PREFIX/include/tlottie/tlottie.h"
    cargo run --manifest-path ../wallet-engine/bindgen/cpp/bindgen/Cargo.toml -- \
        --library --out-dir "$DEPS_PREFIX/include/wallet_engine" \
        target/release/libtdesktop_rust.so
    popd >/dev/null
    rm -rf /tmp/deps-src/tlottie /tmp/deps-src/wallet-engine /tmp/deps-src/tdesktop_rust /tmp/rustup /tmp/cargo
    touch "$DEPS_PREFIX/.built-tdesktop_rust"
else
    echo "[cached] tdesktop_rust"
fi

if [[ ! -f "$DEPS_PREFIX/.built-tg_owt" ]]; then
    echo "=== Building tg_owt (WebRTC) ==="
    rm -rf /tmp/deps-src/tg_owt
    git init /tmp/deps-src/tg_owt
    git -C /tmp/deps-src/tg_owt remote add origin https://github.com/desktop-app/tg_owt.git
    git -C /tmp/deps-src/tg_owt fetch --depth=1 origin 07fb35bc33b3e79125a1beab7690e830f183f5d8
    git -C /tmp/deps-src/tg_owt reset --hard FETCH_HEAD
    git -C /tmp/deps-src/tg_owt submodule update --init --recursive --depth=1
    # Debian Trixie's libabsl-dev exposes absl::debian7::string_view instead of std::string_view,
    # which breaks tg_owt compilation; force tg_owt to use its bundled third_party/abseil-cpp.
    cmake -S /tmp/deps-src/tg_owt -B /tmp/deps-src/tg_owt/build -G Ninja \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="$DEPS_PREFIX" \
        -DCMAKE_DISABLE_FIND_PACKAGE_absl=ON \
        -DTG_OWT_DLOPEN_PIPEWIRE=ON \
        -DBUILD_SHARED_LIBS=OFF
    cmake --build /tmp/deps-src/tg_owt/build --parallel "$NPROC"
    cmake --install /tmp/deps-src/tg_owt/build
    rm -rf /tmp/deps-src/tg_owt
    touch "$DEPS_PREFIX/.built-tg_owt"
else
    echo "[cached] tg_owt"
fi

if [[ ! -f "$DEPS_PREFIX/.built-rnnoise" ]]; then
    echo "=== Building rnnoise v0.2 ==="
    rm -rf /tmp/deps-src/rnnoise
    git clone -b v0.2 --depth=1 https://github.com/xiph/rnnoise.git /tmp/deps-src/rnnoise
    # Upstream ARM64 NEON fix (matches snap/snapcraft.yaml).
    sed -i 's/os_support.h/common.h/g;s/OPUS_CLEAR/RNN_CLEAR/g' \
        /tmp/deps-src/rnnoise/src/vec.h \
        /tmp/deps-src/rnnoise/src/vec_neon.h
    pushd /tmp/deps-src/rnnoise >/dev/null
    ./autogen.sh
    ./configure \
        --prefix="$DEPS_PREFIX" \
        --disable-shared \
        --disable-examples \
        --disable-doc \
        CFLAGS="-fPIC -O2"
    make -j"$NPROC"
    make install
    popd >/dev/null
    rm -rf /tmp/deps-src/rnnoise
    touch "$DEPS_PREFIX/.built-rnnoise"
else
    echo "[cached] rnnoise"
fi

rm -rf /tmp/deps-src

# 4. Configure, build, and install Touchgram.
cd "$WORK_DIR"
export PATH="/usr/lib/qt6/bin:$PATH"
echo "=== Configuring Touchgram ==="
cmake -B out -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DCMAKE_PREFIX_PATH="$DEPS_PREFIX" \
    -DCMAKE_C_COMPILER_LAUNCHER=ccache \
    -DCMAKE_CXX_COMPILER_LAUNCHER=ccache \
    -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=lld" \
    -DDESKTOP_APP_USE_PACKAGED=ON \
    -DDESKTOP_APP_DISABLE_AUTOUPDATE=ON \
    -DDESKTOP_APP_DISABLE_CRASH_REPORTS=ON \
    -DTDESKTOP_API_ID="${TDESKTOP_API_ID}" \
    -DTDESKTOP_API_HASH="${TDESKTOP_API_HASH}"

echo "=== Building Touchgram ==="
cmake --build out --parallel "$NPROC"
ccache --show-stats || true

echo "=== Installing Touchgram to staging tree ==="
rm -rf out/install
mkdir -p out/install
DESTDIR="$PWD/out/install" cmake --install out

# 5. Package Droidian ARM64 .deb.
echo "=== Packaging .deb ==="
chmod +x packaging/droidian/touchgram-droidian packaging/droidian/build-droidian-deb.sh
./packaging/droidian/build-droidian-deb.sh out/install "$DEB_VERSION" arm64 out/deb
ls -lh out/deb/*.deb
