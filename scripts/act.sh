#!/usr/bin/env bash
# =============================================================================
# act.sh — thin wrapper around `act` for this repository.
#
#   - Runs from the repository root (so .actrc is picked up)
#   - Uses the Podman user socket when Docker is not available
#   - Loads `.secrets` when present
#   - Supplies GITHUB_TOKEN from `gh auth token` when not set in `.secrets`
#
# Usage:
#   scripts/act.sh workflow_dispatch -W .github/workflows/sample-dotnet.yml \
#     --input prValidation=true --input ciBuild=false
#   scripts/act.sh -l                                  # list jobs
# =============================================================================
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

ACT_BIN="$(command -v act || true)"
if [ -z "$ACT_BIN" ] && [ -x "$HOME/.local/bin/act" ]; then
  ACT_BIN="$HOME/.local/bin/act"
fi
if [ -z "$ACT_BIN" ]; then
  echo "act is not installed. Run: make setup" >&2
  exit 1
fi

# Container runtime: prefer a working Docker daemon (incl. Docker Desktop,
# whose socket is only known via the active docker context), fall back to Podman.
if [ -z "${DOCKER_HOST:-}" ]; then
  if docker info >/dev/null 2>&1; then
    CONTEXT_HOST="$(docker context inspect --format '{{.Endpoints.docker.Host}}' 2>/dev/null || true)"
    if [ -n "$CONTEXT_HOST" ]; then
      export DOCKER_HOST="$CONTEXT_HOST"
    fi
  else
    PODMAN_SOCK="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/podman/podman.sock"
    if [ -S "$PODMAN_SOCK" ]; then
      export DOCKER_HOST="unix://$PODMAN_SOCK"
    fi
  fi
fi

ARGS=()
if [ -f .secrets ]; then
  ARGS+=(--secret-file .secrets)
fi
if [ -f .vars ]; then
  ARGS+=(--var-file .vars)
fi

# Use the GitHub CLI token unless GITHUB_TOKEN is already provided.
has_token=false
if [ -n "${GITHUB_TOKEN:-}" ]; then
  has_token=true
elif [ -f .secrets ] && grep -Eq '^GITHUB_TOKEN=.+' .secrets; then
  has_token=true
fi
if [ "$has_token" = false ] && command -v gh >/dev/null 2>&1; then
  if GH_TOKEN_VALUE="$(gh auth token 2>/dev/null)" && [ -n "$GH_TOKEN_VALUE" ]; then
    export GITHUB_TOKEN="$GH_TOKEN_VALUE"
    has_token=true
  fi
fi
if [ -n "${GITHUB_TOKEN:-}" ]; then
  ARGS+=(-s GITHUB_TOKEN)
fi

mkdir -p .act/artifacts .act/cache
exec "$ACT_BIN" "${ARGS[@]}" "$@"
