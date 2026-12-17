#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"
PARAMS_FILE="${1:-params/example.yaml}"
shift || true
command -v nextflow >/dev/null 2>&1 || {
  echo "ERROR: nextflow is not in PATH. Install/load Nextflow first." >&2
  exit 1
}
exec nextflow run main.nf -profile lsf -params-file "$PARAMS_FILE" "$@"
