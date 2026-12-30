#!/usr/bin/env bash
# =============================================================================
# setup-local.sh
#
# Prepares this machine to run and lint the GitHub Actions workflows locally:
#   - installs `act` (nektos/act) and `actionlint` into ~/.local/bin
#     (override with BIN_DIR=...), verifying release checksums
#   - checks for a container runtime: Docker, or Podman's Docker-compatible
#     user socket (enabled automatically when Podman is installed)
#   - creates `.secrets` from `.secrets.example` if missing
#
# Usage:
#   scripts/setup-local.sh            # install pinned versions
#   ACT_VERSION=x.y.z ACTIONLINT_VERSION=x.y.z scripts/setup-local.sh
# =============================================================================
set -euo pipefail

# renovate: datasource=github-releases depName=nektos/act
ACT_VERSION="${ACT_VERSION:-0.2.99}"
# renovate: datasource=github-releases depName=rhysd/actionlint
ACTIONLINT_VERSION="${ACTIONLINT_VERSION:-1.7.12}"
BIN_DIR="${BIN_DIR:-$HOME/.local/bin}"
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

info()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn()  { printf '\033[1;33mWARN:\033[0m %s\n' "$*" >&2; }
fail()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

case "$(uname -s)" in
  Linux)  OS_ACT=Linux;  OS_AL=linux ;;
  Darwin) OS_ACT=Darwin; OS_AL=darwin ;;
  *) fail "Unsupported OS: $(uname -s)" ;;
esac
case "$(uname -m)" in
  x86_64|amd64)  ARCH_ACT=x86_64; ARCH_AL=amd64 ;;
  aarch64|arm64) ARCH_ACT=arm64;  ARCH_AL=arm64 ;;
  *) fail "Unsupported architecture: $(uname -m)" ;;
esac

for tool in curl tar sha256sum; do
  command -v "$tool" >/dev/null 2>&1 || fail "'$tool' is required"
done

mkdir -p "$BIN_DIR"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# install_release <name> <version> <archive url> <checksums url> <archive file name>
install_release() {
  local name="$1" version="$2" url="$3" sums_url="$4" file="$5"

  if command -v "$name" >/dev/null 2>&1 && grep -q "$version" <<<"$("$name" --version 2>/dev/null)"; then
    info "$name $version already installed ($(command -v "$name"))"
    return 0
  fi

  info "Installing $name $version into $BIN_DIR"
  mkdir -p "$TMP/$name"
  curl -fsSL -o "$TMP/$name/$file" "$url"
  curl -fsSL -o "$TMP/$name/checksums.txt" "$sums_url"
  (cd "$TMP/$name" && grep " ${file}\$" checksums.txt | sha256sum -c -) \
    || fail "Checksum verification failed for $file"
  tar -xzf "$TMP/$name/$file" -C "$TMP/$name" "$name"
  install -m 0755 "$TMP/$name/$name" "$BIN_DIR/$name"
  "$BIN_DIR/$name" --version | head -n 1
}

install_release act "$ACT_VERSION" \
  "https://github.com/nektos/act/releases/download/v${ACT_VERSION}/act_${OS_ACT}_${ARCH_ACT}.tar.gz" \
  "https://github.com/nektos/act/releases/download/v${ACT_VERSION}/checksums.txt" \
  "act_${OS_ACT}_${ARCH_ACT}.tar.gz"

install_release actionlint "$ACTIONLINT_VERSION" \
  "https://github.com/rhysd/actionlint/releases/download/v${ACTIONLINT_VERSION}/actionlint_${ACTIONLINT_VERSION}_${OS_AL}_${ARCH_AL}.tar.gz" \
  "https://github.com/rhysd/actionlint/releases/download/v${ACTIONLINT_VERSION}/actionlint_${ACTIONLINT_VERSION}_checksums.txt" \
  "actionlint_${ACTIONLINT_VERSION}_${OS_AL}_${ARCH_AL}.tar.gz"

case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *) warn "$BIN_DIR is not on PATH. Add it, e.g.: export PATH=\"$BIN_DIR:\$PATH\"" ;;
esac

# -----------------------------------------------------------------------------
# Container runtime
# -----------------------------------------------------------------------------
info "Checking container runtime"
if docker info >/dev/null 2>&1; then
  info "Docker daemon reachable - act will use it"
elif command -v podman >/dev/null 2>&1; then
  SOCK="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/podman/podman.sock"
  if [ ! -S "$SOCK" ]; then
    info "Enabling Podman user socket (systemctl --user enable --now podman.socket)"
    systemctl --user enable --now podman.socket
  fi
  if [ -S "$SOCK" ]; then
    info "Podman socket available: $SOCK"
    info "scripts/act.sh sets DOCKER_HOST=unix://$SOCK automatically"
  else
    warn "Podman socket not found at $SOCK"
  fi
else
  warn "No container runtime found. Install Docker or Podman to run workflows with act."
fi

# -----------------------------------------------------------------------------
# Secrets file
# -----------------------------------------------------------------------------
if [ ! -f "$REPO_ROOT/.secrets" ]; then
  cp "$REPO_ROOT/.secrets.example" "$REPO_ROOT/.secrets"
  chmod 600 "$REPO_ROOT/.secrets"
  info "Created .secrets from .secrets.example (git-ignored)"
fi

info "Done. Try: make lint && make list"
