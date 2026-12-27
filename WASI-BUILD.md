# WASI build

Set `WASI_SDK_PATH` to wasi-sdk 35. Check out `lodebear/wasi-libc` next to
this repository and build its Preview 2 sysroot. To use a different install
directory, export the same absolute `WASI_SYSROOT` for every command.

```sh
../wasi-libc/build-wasi-libc.sh
./build-wasi-sdk.sh
../wasi-libc/install-openssl-wasm.sh
```

The build initializes the OpenSSL submodule from `lodebear/wasm-openssl`.
It defaults to `wasm32-wasip2` and writes `precompiled-wasip2/`. The install
step copies its headers and libraries into `../wasi-libc/sysroot-wasip2`
for both wget and OpenSSH. `OPENSSL_DIR` sets the guest certificate directory
and defaults to `/etc/ssl`.

For the separate Preview 1 build, set `WASI_TARGET=wasm32-wasip1` and supply
a socket-capable sysroot. Its output goes to `precompiled/`.
