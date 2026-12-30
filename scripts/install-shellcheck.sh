#!/usr/bin/env bash
# =============================================================================
# install-shellcheck.sh
#
# Downloads the pinned ShellCheck release into node_modules/.cache on the first
# run, verifies its checksum, and prints the path of the binary. Used by
# `make lint`, so every machine and the PR pipeline lint with the same version.
#
# Usage:
#   scripts/install-shellcheck.sh
# =============================================================================
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CACHE_DIR="$REPO_ROOT/node_modules/.cache/shellcheck"

# Renovate updates the version and checksum of every platform together
case "$(uname -s).$(uname -m)" in
  Linux.x86_64|Linux.amd64)
    PLATFORM=linux.x86_64
    # renovate: datasource=github-release-attachments depName=koalaman/shellcheck
    VERSION=v0.12.0
    SHA256=11b3672390576d2dc9d7172d52d51a90f917100b07e0f840a1a96bcc6bc9294e ;;
  Linux.aarch64|Linux.arm64)
    PLATFORM=linux.aarch64
    # renovate: datasource=github-release-attachments depName=koalaman/shellcheck
    VERSION=v0.12.0
    SHA256=67c620344c90f87fe229844d537bc45499c9e6bb93efeb136d0ccf05b6f51aed ;;
  Darwin.x86_64)
    PLATFORM=darwin.x86_64
    # renovate: datasource=github-release-attachments depName=koalaman/shellcheck
    VERSION=v0.12.0
    SHA256=5d7d970bb3b1f4bbc085bb832931732628969873df9e13678cd0204ab540fc65 ;;
  Darwin.arm64)
    PLATFORM=darwin.aarch64
    # renovate: datasource=github-release-attachments depName=koalaman/shellcheck
    VERSION=v0.12.0
    SHA256=c014f7e5f766d68c9ce6f2cd322f8c2b7e531dc7ad7f008b30ec76b6d606a307 ;;
  *)
    echo "ERROR: No ShellCheck download for $(uname -s) $(uname -m)" >&2
    exit 1 ;;
esac

BINARY="$CACHE_DIR/shellcheck-$VERSION/shellcheck"

if [ ! -x "$BINARY" ]; then
  ARCHIVE="shellcheck-$VERSION.$PLATFORM.tar.gz"
  URL="https://github.com/koalaman/shellcheck/releases/download/$VERSION/$ARCHIVE"
  mkdir -p "$CACHE_DIR"
  echo "Downloading $URL" >&2
  curl -fsSL -o "$CACHE_DIR/$ARCHIVE" "$URL"
  if ! echo "$SHA256  $CACHE_DIR/$ARCHIVE" | sha256sum -c - >&2; then
    echo "ERROR: Checksum verification failed for $ARCHIVE" >&2
    exit 1
  fi
  tar -xzf "$CACHE_DIR/$ARCHIVE" -C "$CACHE_DIR"
fi

echo "$BINARY"
