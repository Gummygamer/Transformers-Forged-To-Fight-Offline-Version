#!/usr/bin/env bash
# Newly authored. Builds the Legible interpreter as an iOS arm64 static library (liblegible_ios.a) on Linux.
# Needs: rustup target aarch64-apple-ios, clang/llvm-ar (LLVM 15+), an iPhoneOS SDK (TFTF_IOS_SDK),
# a Legible checkout with LEGIBLE_BIND support (TFTF_LEGIBLE_SRC). Usage: build_legible.sh <output .a>
set -euo pipefail
OUT=${1:?usage: build_legible.sh <output liblegible_ios.a>}
: "${TFTF_IOS_SDK:?set TFTF_IOS_SDK to an iPhoneOS.sdk folder}"
: "${TFTF_LEGIBLE_SRC:?set TFTF_LEGIBLE_SRC to the Legible checkout (the folder with its Cargo.toml)}"
HERE=$(cd "$(dirname "$0")" && pwd)
WORK=${TFTF_WORK:-/tmp}/legible-ios
mkdir -p "$WORK"
sed -e "s|@HERE@|$HERE/legible_ios|" -e "s|@LEGIBLE_SRC@|$TFTF_LEGIBLE_SRC|" "$HERE/legible_ios/Cargo.toml.in" > "$WORK/Cargo.toml"
cp "$TFTF_LEGIBLE_SRC/Cargo.lock" "$WORK/Cargo.lock" 2>/dev/null || true
LLVM_BIN=${LLVM_BIN:-$(dirname "$(readlink -f "$(command -v clang)")")}
export IPHONEOS_DEPLOYMENT_TARGET=${IPHONEOS_DEPLOYMENT_TARGET:-12.0}
export SDKROOT="$TFTF_IOS_SDK"
export CC_aarch64_apple_ios="$LLVM_BIN/clang" CXX_aarch64_apple_ios="$LLVM_BIN/clang++" AR_aarch64_apple_ios="$LLVM_BIN/llvm-ar"
export CFLAGS_aarch64_apple_ios="-target arm64-apple-ios$IPHONEOS_DEPLOYMENT_TARGET -isysroot $TFTF_IOS_SDK"
export CXXFLAGS_aarch64_apple_ios="$CFLAGS_aarch64_apple_ios"
# a staticlib is archived, not linked: rustc only needs a linker for build scripts (host)
( cd "$WORK" && cargo build --release --target aarch64-apple-ios --lib )
cp "$WORK/target/aarch64-apple-ios/release/liblegible_ios.a" "$OUT"
echo "$OUT"
