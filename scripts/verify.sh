#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.blood/bin:$PATH"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

echo "==> Blood version: $(blood --version)"
echo "==> Checking Blood workspace..."
blood check
echo "==> Linting Blood workspace..."
blood lint blood/core/ blood/ffi/
echo "==> Running Blood tests..."
blood test
echo "==> All Blood checks, lints, and tests passed!"
