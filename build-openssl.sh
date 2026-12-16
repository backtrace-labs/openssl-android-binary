#!/usr/bin/env bash
#
# Rebuilds the static OpenSSL libraries and headers kept in this repository.
#
# Usage:
#   ANDROID_NDK_ROOT=/path/to/android-ndk ./build-openssl.sh [openssl-<version>.tar.gz]
#
# Without an argument the release tarball is downloaded from the OpenSSL GitHub releases.
# Either way the tarball has to match OPENSSL_SHA256, bump the version and the checksum together.
#
# Works on Linux and macOS hosts. Needs perl, make, tar and the Android NDK.

set -euo pipefail

OPENSSL_VERSION="${OPENSSL_VERSION:-3.5.10}"
OPENSSL_SHA256="${OPENSSL_SHA256:-809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03}"
# Lowest API level backtrace-android supports.
ANDROID_API="${ANDROID_API:-21}"
ABIS="${ABIS:-arm64-v8a armeabi-v7a x86_64}"

# Crashpad only needs a TLS 1.2 / 1.3 client that verifies X.509 chains from a PEM bundle,
# everything else is left out to keep libbacktrace-native.so small.
# Nothing is loaded at run time: no config file, no engines, no provider modules.
OPENSSL_OPTIONS=(
    no-shared no-module no-dso no-engine no-legacy
    no-apps no-tests no-docs
    no-autoload-config no-filenames no-ui-console no-async
    no-thread-pool no-default-thread-pool
    no-comp no-ssl-trace
    no-ssl3 no-tls1 no-tls1_1 no-dtls no-quic
    no-srp no-psk no-srtp no-nextprotoneg no-ct no-ocsp no-http no-cmp no-cms no-ts
    no-tls-deprecated-ec no-integrity-only-ciphers
    no-dsa no-ec2m no-gost
    no-des no-rc2 no-rc4 no-idea no-bf no-cast no-camellia no-seed no-aria
    no-md4 no-mdc2 no-rmd160 no-whirlpool
    no-sm2 no-sm3 no-sm4
    no-siv no-ocb no-scrypt no-argon2
)

# -Os and section flags keep the linked size down, the rest matches the hardening flags the NDK CMake toolchain applies to the code that links these.
OPENSSL_CFLAGS=(
    -fPIC -Os -ffunction-sections -fdata-sections
    -fstack-protector-strong -D_FORTIFY_SOURCE=2
)

die() { echo "error: $*" >&2; exit 1; }

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | cut -d' ' -f1
    else
        shasum -a 256 "$1" | cut -d' ' -f1
    fi
}

openssl_target() {
    case "$1" in
        arm64-v8a)   echo android-arm64 ;;
        armeabi-v7a) echo android-arm ;;
        x86_64)      echo android-x86_64 ;;
        *) die "unsupported ABI: $1" ;;
    esac
}

: "${ANDROID_NDK_ROOT:?Set ANDROID_NDK_ROOT to the Android NDK to build with}"
[ -f "$ANDROID_NDK_ROOT/source.properties" ] || die "ANDROID_NDK_ROOT is not an NDK: $ANDROID_NDK_ROOT"

case "$(uname -s)" in
    Linux)  ndk_host=linux-x86_64 ;;
    Darwin) ndk_host=darwin-x86_64 ;;
    *) die "unsupported build host: $(uname -s)" ;;
esac
toolchain_bin="$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/$ndk_host/bin"
[ -x "$toolchain_bin/clang" ] || die "no NDK clang in $toolchain_bin"
export ANDROID_NDK_ROOT
export PATH="$toolchain_bin:$PATH"

ndk_version="$(sed -n 's/^Pkg\.Revision *= *//p' "$ANDROID_NDK_ROOT/source.properties")"
repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
work_dir="${BUILD_DIR:-$(mktemp -d)}"
mkdir -p "$work_dir"
jobs="$(getconf _NPROCESSORS_ONLN 2>/dev/null || echo 4)"

tarball="${1:-}"
if [ -z "$tarball" ]; then
    tarball="$work_dir/openssl-$OPENSSL_VERSION.tar.gz"
    url="https://github.com/openssl/openssl/releases/download/openssl-$OPENSSL_VERSION/openssl-$OPENSSL_VERSION.tar.gz"
    echo "Downloading $url"
    curl --fail --silent --show-error --location --output "$tarball" "$url"
fi
[ -f "$tarball" ] || die "no such file: $tarball"
actual_sha256="$(sha256_of "$tarball")"
[ "$actual_sha256" = "$OPENSSL_SHA256" ] \
    || die "checksum mismatch for $tarball: expected $OPENSSL_SHA256, got $actual_sha256"

for abi in $ABIS; do
    target="$(openssl_target "$abi")"
    build_dir="$work_dir/$abi"
    stage_dir="$work_dir/$abi-stage"
    out_dir="$repo_dir/openssl-$abi"

    echo "=== OpenSSL $OPENSSL_VERSION for $abi ($target, API $ANDROID_API, NDK $ndk_version)"
    rm -rf "$build_dir" "$stage_dir"
    mkdir -p "$build_dir"
    tar -xzf "$tarball" -C "$build_dir" --strip-components=1

    (
        cd "$build_dir"
        # Stamp the release date instead of the build time, so that a rebuild of the same release with the same NDK gives the same libraries.
        if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then
            SOURCE_DATE_EPOCH="$(perl -e 'print((stat shift)[9])' VERSION.dat)"
        fi
        export SOURCE_DATE_EPOCH

        # The prefix only ends up in strings inside the library: nothing is read from it, because config autoloading and modules are disabled.
        ./Configure "$target" "-D__ANDROID_API__=$ANDROID_API" \
            --prefix=/usr/local --openssldir=/usr/local/ssl --libdir=lib \
            "${OPENSSL_OPTIONS[@]}" "${OPENSSL_CFLAGS[@]}" >configure.log
        make -j"$jobs" build_libs >build.log 2>&1 || { tail -n 40 build.log >&2; die "build failed for $abi"; }
        make install_dev DESTDIR="$stage_dir" >install.log 2>&1 || { tail -n 40 install.log >&2; die "install failed for $abi"; }
    )

    rm -rf "$out_dir"
    mkdir -p "$out_dir/lib"
    cp -R "$stage_dir/usr/local/include" "$out_dir/include"
    cp "$stage_dir/usr/local/lib/libssl.a" "$stage_dir/usr/local/lib/libcrypto.a" "$out_dir/lib/"

    {
        echo "OpenSSL:     $OPENSSL_VERSION"
        echo "Source:      openssl-$OPENSSL_VERSION.tar.gz"
        echo "SHA-256:     $OPENSSL_SHA256"
        echo "Target:      $target"
        echo "Android API: $ANDROID_API"
        echo "NDK:         $ndk_version"
        echo "Compiler:    $(clang --version | head -n 1)"
        echo "Options:     ${OPENSSL_OPTIONS[*]}"
        echo "CFLAGS:      ${OPENSSL_CFLAGS[*]}"
    } >"$out_dir/BUILD_INFO.txt"
done

if [ -z "${BUILD_DIR:-}" ]; then
    rm -rf "$work_dir"
fi
echo "Done: OpenSSL $OPENSSL_VERSION for $ABIS"
