#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_BIN="${TF_BIN:-tofu}"

if ! command -v "${TF_BIN}" >/dev/null 2>&1; then
  echo "Error: '${TF_BIN}' binary not found in PATH." >&2
  exit 1
fi

# Point provider plugin cache outside the repository so repeated init calls
# share provider binaries without polluting the workspace.
DEFAULT_CACHE_DIR="${TMPDIR:-/tmp}/tofu-plugin-cache"
export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-${DEFAULT_CACHE_DIR}}"

case "${TF_PLUGIN_CACHE_DIR}" in
  "${REPO_ROOT}"|"${REPO_ROOT}"/*)
    echo "Error: TF_PLUGIN_CACHE_DIR (${TF_PLUGIN_CACHE_DIR}) must point outside the repository." >&2
    exit 1
    ;;
esac

mkdir -p "${TF_PLUGIN_CACHE_DIR}"

cleanup() {
  find "${REPO_ROOT}" -type d -name ".terraform" -prune -exec rm -rf {} +
  find "${REPO_ROOT}" -type f -name ".terraform.lock.hcl" -delete
}
trap cleanup EXIT

targets=("${REPO_ROOT}")

if [[ -d "${REPO_ROOT}/modules" ]]; then
  for dir in "${REPO_ROOT}"/modules/*/; do
    [[ -d "${dir}" ]] && targets+=("${dir%/}")
  done
fi

if [[ -d "${REPO_ROOT}/examples" ]]; then
  for dir in "${REPO_ROOT}"/examples/*/; do
    [[ -d "${dir}" ]] && targets+=("${dir%/}")
  done
fi

for dir in "${targets[@]}"; do
  rel_path="${dir#"${REPO_ROOT}"}"
  rel_path="${rel_path#/}"
  label="${rel_path:-.}"

  echo "==> Validating ${label}"
  "${TF_BIN}" -chdir="${dir}" init -backend=false -input=false -no-color >/dev/null
  "${TF_BIN}" -chdir="${dir}" validate -no-color
  "${TF_BIN}" -chdir="${dir}" test -no-color
done

echo "All ${#targets[@]} configurations validated successfully."
