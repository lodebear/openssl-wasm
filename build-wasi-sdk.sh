#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WASI_SDK_PATH="${WASI_SDK_PATH:-${WASI_SDK_ROOT:-}}"
WASI_LIBC_ROOT="${WASI_LIBC_ROOT:-${ROOT}/../wasi-libc}"
SYSROOT="${WASI_SYSROOT:-${WASI_LIBC_ROOT}/sysroot-monocp}"
OPENSSL_DIR="${OPENSSL_DIR:-/etc/ssl}"
NPROCESSORS=$(getconf NPROCESSORS_ONLN 2>/dev/null || getconf _NPROCESSORS_ONLN 2>/dev/null || echo 1)

if [[ -z "${WASI_SDK_PATH}" ]]; then
  echo "Set WASI_SDK_PATH (or WASI_SDK_ROOT) to your wasi-sdk install."
  exit 1
fi

if [[ ! -d "${SYSROOT}" ]]; then
  echo "Sysroot not found at ${SYSROOT}. Build wasi-libc first."
  exit 1
fi

cd "${ROOT}"

if [[ ! -d "${ROOT}/openssl" ]] || [[ -z "$(ls -A "${ROOT}/openssl" 2>/dev/null)" ]]; then
  git submodule update --init --recursive --depth=1
fi

PATCH_MARKER="${ROOT}/.monocp_patched"
if [[ ! -f "${PATCH_MARKER}" ]]; then
  if rg -q "\"wasm32-wasi\"" "${ROOT}/openssl/Configurations/10-main.conf" 2>/dev/null; then
    touch "${PATCH_MARKER}"
  else
    ./patch.sh
    touch "${PATCH_MARKER}"
  fi
fi

cd openssl

env \
  CROSS_COMPILE="" \
  AR="${WASI_SDK_PATH}/bin/llvm-ar" \
  RANLIB="${WASI_SDK_PATH}/bin/llvm-ranlib" \
  CC="${WASI_SDK_PATH}/bin/clang --target=wasm32-wasip1 --sysroot=${SYSROOT}" \
  CFLAGS="-O3 -Werror -Qunused-arguments -Wno-shift-count-overflow --target=wasm32-wasip1" \
  CPPFLAGS="${CPPFLAGS:-} -D_BSD_SOURCE -D_WASI_EMULATED_GETPID -Dgetuid=getpagesize -Dgeteuid=getpagesize -Dgetgid=getpagesize -Dgetegid=getpagesize -DOPENSSL_NO_UNIX_SOCK -Dh_errno=errno -DSO_KEEPALIVE=9 -DSO_REUSEADDR=2 -DSO_ERROR=4 -I${SYSROOT}/include/wasm32-wasip1" \
  CXXFLAGS="-O3 -Werror -Qunused-arguments -Wno-shift-count-overflow --target=wasm32-wasip1" \
  LDFLAGS="-lwasi-emulated-getpid" \
  ./Configure \
    --banner="wasm32-wasip1 port" \
    --openssldir="${OPENSSL_DIR}" \
    no-asm \
    no-async \
    no-egd \
    no-ktls \
    no-module \
    no-apps \
    no-quic \
    no-secure-memory \
    no-shared \
    no-thread-pool \
    no-threads \
    no-ui-console \
    no-weak-ssl-ciphers \
    wasm32-wasi

make "-j${NPROCESSORS}"

cd "${ROOT}"

mkdir -p precompiled/lib precompiled/include
rm -f precompiled/lib/libssl.a precompiled/lib/libcrypto.a
cp openssl/libssl.a precompiled/lib/
cp openssl/libcrypto.a precompiled/lib/
rm -rf precompiled/include/openssl
cp -R openssl/include/openssl precompiled/include/

echo "Built OpenSSL for WASI and updated ${ROOT}/precompiled"
