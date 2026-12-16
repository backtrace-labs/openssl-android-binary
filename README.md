# Android OpenSSL binaries built by Backtrace I/O

This repository contains pre-built binaries of OpenSSL prepared by 
[Backtrace I/O](https://backtrace.io).

OpenSSL Version: 3.5.10 (LTS)

## Contents

For each of `arm64-v8a`, `armeabi-v7a` and `x86_64`:

- `openssl-<abi>/lib/libssl.a` and `openssl-<abi>/lib/libcrypto.a`: static libraries.
- `openssl-<abi>/include`: the matching headers.
- `openssl-<abi>/BUILD_INFO.txt`: the source checksum, NDK, options and flags of that build.

The libraries are a TLS 1.2 / 1.3 client build for Crashpad's HTTPS upload.
Protocols and algorithms it does not need are compiled out, and nothing is loaded at run time: no `openssl.cnf`, no engines and no provider modules.
TLS 1.3 offers the hybrid post-quantum key exchange `X25519MLKEM768` by default.

## Rebuilding

`build-openssl.sh` builds every ABI from the official release tarball and replaces the `openssl-<abi>` directories:

```sh
ANDROID_NDK_ROOT=/path/to/android-ndk ./build-openssl.sh
```

To move to another OpenSSL release, change `OPENSSL_VERSION` and `OPENSSL_SHA256` in the script together, run it, and update the version above.
The script stops if the tarball does not match the checksum.
