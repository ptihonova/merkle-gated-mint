#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
out="${1:-$root/build}"
mkdir -p "$out"
solc --version
solc --bin --abi --optimize --optimize-runs 200 -o "$out" "$root/MerkleGatedMint.sol"
printf 'artifacts written to %s' "$out"
