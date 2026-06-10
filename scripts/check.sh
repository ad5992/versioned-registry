#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONTRACT="${ROOT_DIR}/VersionedRegistry.sol"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

solc --bin --abi "${CONTRACT}" -o "${TMP_DIR}" --overwrite >/dev/null
test -s "${TMP_DIR}/VersionedRegistry.bin"
test -s "${TMP_DIR}/VersionedRegistry.abi"
echo "VersionedRegistry compiled and ABI produced"
