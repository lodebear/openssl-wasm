# WASI build

Initialize the OpenSSL submodule with `git submodule update --init --recursive`.
It points to the WASI patches in `lodebear/wasm-openssl`.

Set `WASI_SDK_PATH` to your WASI SDK and `WASI_SYSROOT` to your built WASI sysroot,
then run `./build-wasi-sdk.sh`. The generated static libraries are written to
`precompiled/lib/` and are not tracked. `OPENSSL_DIR` sets the guest certificate
directory and defaults to `/etc/ssl`.
