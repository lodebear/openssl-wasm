# WASI build

Initialize the OpenSSL submodule with `git submodule update --init --recursive`.
It points to the WASI patches in `lodebear/wasm-openssl`.

Set `WASI_SDK_PATH` to your WASI SDK and `WASI_SYSROOT` to your built WASI sysroot,
then run `./build-wasi-sdk.sh`. The generated static libraries are written to
`precompiled/lib/` and are not tracked. `OPENSSL_DIR` sets the guest certificate
directory and defaults to `/etc/ssl`.

`WASI_TARGET` selects the target: `wasm32-wasip1` (default) or `wasm32-wasip2`.
A `wasm32-wasip2` build writes to `precompiled-wasip2/` instead. It works with
the wasi-libc that ships with wasi-sdk 35 or later:

```sh
WASI_TARGET=wasm32-wasip2 WASI_SYSROOT="$WASI_SDK_PATH/share/wasi-sysroot" ./build-wasi-sdk.sh
```
