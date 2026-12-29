#!/usr/bin/env bash
set -euo pipefail

echo "[NEURAL.IDE] Checking core CLI tools..."
missing=0
for cmd in nvim git rg fd jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "  MISSING: $cmd (install before continuing)"
    missing=1
  else
    echo "  OK: $cmd"
  fi
done

if [ "$missing" -ne 0 ]; then
  echo "[NEURAL.IDE] Warning: some optional CLI tools are missing above."
fi

echo "[NEURAL.IDE] Restoring pinned plugins from lazy-lock.json..."
nvim --headless "+Lazy! restore" +qa

echo "[NEURAL.IDE] Verifying headless boot..."
nvim --headless -c "lua vim.cmd('doautocmd User VeryLazy'); vim.cmd('qa!')"

echo "[NEURAL.IDE] Bootstrap complete."
