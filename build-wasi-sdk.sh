#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
: "${WASI_SDK_PATH:?Set WASI_SDK_PATH to wasi-sdk 35}"
WASI_TARGET="${WASI_TARGET:-wasm32-wasip2}"
SYSROOT="${WASI_SYSROOT:-$ROOT/../wasi-libc/sysroot-${WASI_TARGET#wasm32-}}"
OPENSSL_DIR="${OPENSSL_DIR:-/etc/ssl}"

if [[ ! -f "${SYSROOT}/lib/${WASI_TARGET}/libc.a" ]]; then
  echo "Sysroot not found at ${SYSROOT}. Build wasi-libc first."
  exit 1
fi

case "${WASI_TARGET}" in
  wasm32-wasip1)
    # The preview 1 sysroot has no h_errno and lacks these socket options.
    TARGET_CPPFLAGS="-Dh_errno=errno -DSO_KEEPALIVE=9 -DSO_REUSEADDR=2 -DSO_ERROR=4 -I${SYSROOT}/include/wasm32-wasip1"
    OUTPUT_DIR="${ROOT}/precompiled"
    ;;
  wasm32-wasip2)
    # Preview 2 wasi-libc has sockets, netdb and h_errno.
    TARGET_CPPFLAGS=""
    OUTPUT_DIR="${ROOT}/precompiled-wasip2"
    ;;
  *)
    echo "Unsupported WASI_TARGET ${WASI_TARGET}: use wasm32-wasip1 or wasm32-wasip2."
    exit 1
    ;;
esac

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
  CC="${WASI_SDK_PATH}/bin/clang --target=${WASI_TARGET} --sysroot=${SYSROOT}" \
  CFLAGS="-O3 -ffile-prefix-map=${ROOT}=/src/openssl-wasm -Werror -Qunused-arguments -Wno-shift-count-overflow --target=${WASI_TARGET}" \
  CPPFLAGS="${CPPFLAGS:-} -D_BSD_SOURCE -D_WASI_EMULATED_GETPID -Dgetuid=getpagesize -Dgeteuid=getpagesize -Dgetgid=getpagesize -Dgetegid=getpagesize -DOPENSSL_NO_UNIX_SOCK ${TARGET_CPPFLAGS}" \
  CXXFLAGS="-O3 -ffile-prefix-map=${ROOT}=/src/openssl-wasm -Werror -Qunused-arguments -Wno-shift-count-overflow --target=${WASI_TARGET}" \
  LDFLAGS="-lwasi-emulated-getpid" \
  ./Configure \
    --banner="${WASI_TARGET} port" \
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

# OpenSSL embeds the literal compiler command, including host paths, in
# libcrypto. Generate the version metadata separately from compilation.
rm -f crypto/buildinf.h
make crypto/buildinf.h CC="clang --target=$WASI_TARGET" LIB_CFLAGS=-O3 CPPFLAGS_Q=
make -j"${JOBS:-8}"

cd "${ROOT}"

mkdir -p "${OUTPUT_DIR}/lib" "${OUTPUT_DIR}/include"
rm -f "${OUTPUT_DIR}/lib/libssl.a" "${OUTPUT_DIR}/lib/libcrypto.a"
cp openssl/libssl.a "${OUTPUT_DIR}/lib/"
cp openssl/libcrypto.a "${OUTPUT_DIR}/lib/"
rm -rf "${OUTPUT_DIR}/include/openssl"
cp -R openssl/include/openssl "${OUTPUT_DIR}/include/"

echo "Built OpenSSL for ${WASI_TARGET} and updated ${OUTPUT_DIR}"
