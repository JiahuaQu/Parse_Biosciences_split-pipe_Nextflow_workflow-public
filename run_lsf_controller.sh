#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

: "${LSF_PROJECT:?Set LSF_PROJECT to your authorized LSF billing/project code.}"
PARAMS_FILE="${1:-params/example.yaml}"
WORK_DIR="${2:-work_production}"
JOB_NAME="${3:-nf_splitpipe_controller}"
NEXTFLOW_MODULE="${NEXTFLOW_MODULE:-Nextflow/25.10.2}"
: "${LSF_QUEUE:?Set LSF_QUEUE to your authorized LSF queue.}"

bsub -P "$LSF_PROJECT" -J "$JOB_NAME" -q "$LSF_QUEUE" -n 1 \
  -R "rusage[mem=2000]" \
  -oo "${JOB_NAME}_%J.log" -eo "${JOB_NAME}_%J.error" \
  "module load '$NEXTFLOW_MODULE' && nextflow run main.nf -profile lsf -params-file '$PARAMS_FILE' -work-dir '$WORK_DIR'"
