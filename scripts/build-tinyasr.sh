#!/usr/bin/env bash
# Rebuilds the vendored TinyASR static library from upstream and installs it
# into Transcribe/Vendor/TinyASR/ (libtinyasr.a + tinyasr.h).
#
# Upstream: https://github.com/dkaraush/tinyasr (Apache-2.0), models from
# https://huggingface.co/TelegramMessenger/TinyASR
# Vendored build: upstream commit 82df8aaa266baacd80f54f80459028dd24e55b31,
# `cargo build --release --features c-api --target aarch64-apple-darwin`, stripped.
#
# Requires Rust (https://rustup.rs — edition 2024, so rustc >= 1.85).
# The upstream repo is ~2 GB because it bundles every language model, so we
# clone it blobless + sparse (source only) and download models at runtime.
set -euo pipefail

# The commit the vendored library was built from. Override with
# TINYASR_COMMIT to build a different revision.
COMMIT="${TINYASR_COMMIT:-82df8aaa266baacd80f54f80459028dd24e55b31}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="${TINYASR_SRC:-$HOME/Developer/tinyasr-upstream}"

command -v cargo >/dev/null 2>&1 || { echo "error: cargo not found — install Rust from https://rustup.rs" >&2; exit 1; }

# Release builds are universal (ARCHS = "arm64 x86_64"), and the app links
# this archive unconditionally, so ship both slices or Release fails to link.
TARGETS=(aarch64-apple-darwin x86_64-apple-darwin)
for t in "${TARGETS[@]}"; do
  rustup target add "$t" >/dev/null 2>&1 || true
done

if [ ! -d "$SRC/.git" ]; then
  # Blobless + sparse: upstream is ~2 GB because it bundles every model.
  git clone --filter=blob:none --no-checkout \
    https://github.com/dkaraush/tinyasr.git "$SRC"
  git -C "$SRC" sparse-checkout set include src --skip-checks
fi

# Check out exactly COMMIT so rebuilds match the vendored binary (a reused
# checkout must not silently build whatever HEAD happens to be).
git -C "$SRC" fetch --quiet origin "$COMMIT"
git -C "$SRC" checkout --quiet "$COMMIT"
echo "Building tinyasr at $(git -C "$SRC" rev-parse --short HEAD)"

SLICES=()
for t in "${TARGETS[@]}"; do
  cargo build --release --features c-api \
    --manifest-path "$SRC/Cargo.toml" --target "$t"
  SLICES+=("$SRC/target/$t/release/libtinyasr.a")
done

DEST="$ROOT/Transcribe/Vendor/TinyASR"
mkdir -p "$DEST"
lipo -create -output "$DEST/libtinyasr.a" "${SLICES[@]}"
strip -S "$DEST/libtinyasr.a"
cp "$SRC/include/tinyasr.h" "$DEST/tinyasr.h"

echo "Vendored TinyASR from $(git -C "$SRC" rev-parse --short HEAD 2>/dev/null || echo unknown commit):"
ls -lh "$DEST"
