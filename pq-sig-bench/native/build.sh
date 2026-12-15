#!/usr/bin/env bash
# Build liboqs 0.17.0 (pinned) and the two native tools.
#   LIBOQS_DIR=/path/to/liboqs-0.17.0 ./build.sh
# If LIBOQS_DIR is unset, liboqs is cloned next to this script (tag 0.17.0).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
LIBOQS_DIR="${LIBOQS_DIR:-$HERE/liboqs-0.17.0}"
if [ ! -d "$LIBOQS_DIR" ]; then
  git clone --depth 1 --branch 0.17.0 https://github.com/open-quantum-safe/liboqs.git "$LIBOQS_DIR"
fi
if [ ! -f "$LIBOQS_DIR/build/lib/liboqs.a" ]; then
  cmake -S "$LIBOQS_DIR" -B "$LIBOQS_DIR/build" -GNinja -DCMAKE_BUILD_TYPE=Release -DOQS_USE_OPENSSL=OFF
  ninja -C "$LIBOQS_DIR/build" oqs
fi
SECP_DIR="${SECP_DIR:-$HERE/secp256k1-0.7.0}"
if [ ! -d "$SECP_DIR" ]; then
  git clone --depth 1 --branch v0.7.0 https://github.com/bitcoin-core/secp256k1.git "$SECP_DIR"
fi
if [ ! -f "$SECP_DIR/build/lib/libsecp256k1.a" ]; then
  cmake -S "$SECP_DIR" -B "$SECP_DIR/build" -GNinja -DCMAKE_BUILD_TYPE=Release -DSECP256K1_ENABLE_MODULE_RECOVERY=ON -DSECP256K1_BUILD_TESTS=OFF -DSECP256K1_BUILD_EXHAUSTIVE_TESTS=OFF -DSECP256K1_BUILD_BENCHMARK=OFF -DBUILD_SHARED_LIBS=OFF
  ninja -C "$SECP_DIR/build"
fi
CFLAGS="-O2 -I$LIBOQS_DIR/build/include -I$SECP_DIR/include"
LIBS="$LIBOQS_DIR/build/lib/liboqs.a $SECP_DIR/build/lib/libsecp256k1.a -lcrypto -lpthread -lm"
cc $CFLAGS -o "$HERE/bench_sig" "$HERE/bench_sig.c" $LIBS
cc $CFLAGS -o "$HERE/slh_tool" "$HERE/slh_tool.c" $LIBS
echo "built $HERE/bench_sig and $HERE/slh_tool"
