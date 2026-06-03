#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONTRACT="${ROOT_DIR}/VersionedRegistry.sol"
OUT_DIR="${ROOT_DIR}/build"

if ! command -v solc >/dev/null 2>&1; then
  echo "solc is required" >&2
  exit 1
fi

mkdir -p "${OUT_DIR}"
solc --bin --abi "${CONTRACT}" -o "${OUT_DIR}" --overwrite
echo "artifacts written to ${OUT_DIR}"
