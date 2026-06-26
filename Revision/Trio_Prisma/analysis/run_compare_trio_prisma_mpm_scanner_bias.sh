#!/usr/bin/env bash
# Local launcher for compare_trio_prisma_mpm_scanner_bias.m
# - activates conda env workenv (shell only; not hard-coded in MATLAB)
# - sources FreeSurfer 8.2.0
# - sets LD_PRELOAD so ANTs works when called from MATLAB unix()
#
# Usage:
#   ./run_compare_trio_prisma_mpm_scanner_bias.sh
#   ./run_compare_trio_prisma_mpm_scanner_bias.sh --debug-only
#   ./run_compare_trio_prisma_mpm_scanner_bias.sh --overwrite

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
ANALYSIS_DIR="$SCRIPT_DIR"
LOG_FILE="$ANALYSIS_DIR/trio_prisma_comparison_run.log"

DEBUG_ONLY=false
OVERWRITE=false
for arg in "$@"; do
    case "$arg" in
        --debug-only) DEBUG_ONLY=true ;;
        --overwrite) OVERWRITE=true ;;
        -h|--help)
            sed -n '1,12p' "$0"
            exit 0
            ;;
        *)
            echo "Unknown argument: $arg" >&2
            exit 2
            ;;
    esac
done

if [[ -f "$HOME/anaconda3/etc/profile.d/conda.sh" ]]; then
    CONDA_BASE="$HOME/anaconda3"
elif [[ -f "$HOME/miniconda3/etc/profile.d/conda.sh" ]]; then
    CONDA_BASE="$HOME/miniconda3"
else
    echo "Could not find conda.sh under ~/anaconda3 or ~/miniconda3" >&2
    exit 1
fi
export PATH="$CONDA_BASE/bin:$PATH"
# shellcheck source=/dev/null
source "$CONDA_BASE/etc/profile.d/conda.sh"
set +e
conda activate workenv
activate_status=$?
set -e
if [[ $activate_status -ne 0 ]]; then
    echo "Failed to activate conda environment: workenv" >&2
    exit 1
fi

export FREESURFER_HOME="${FREESURFER_HOME:-/usr/local/freesurfer/8.2.0}"
if [[ ! -f "$FREESURFER_HOME/SetUpFreeSurfer.sh" ]]; then
    echo "FreeSurfer setup script not found: $FREESURFER_HOME/SetUpFreeSurfer.sh" >&2
    exit 1
fi
# shellcheck source=/dev/null
set +e
source "$FREESURFER_HOME/SetUpFreeSurfer.sh"
set -e

if ! command -v matlab >/dev/null 2>&1; then
    echo "matlab not found on PATH" >&2
    exit 1
fi
if ! command -v mri_synthseg >/dev/null 2>&1; then
    echo "mri_synthseg not found on PATH after sourcing FreeSurfer" >&2
    exit 1
fi
if ! command -v antsRegistration >/dev/null 2>&1; then
    echo "antsRegistration not found on PATH" >&2
    exit 1
fi

MATLAB_CMD="cd('$ANALYSIS_DIR'); cfg=struct();"
if [[ "$DEBUG_ONLY" == true ]]; then
    MATLAB_CMD="${MATLAB_CMD} cfg.debug_only=true;"
fi
if [[ "$OVERWRITE" == true ]]; then
    MATLAB_CMD="${MATLAB_CMD} cfg.overwrite=true;"
fi
# ANTs from MATLAB needs system libstdc++; do not set LD_PRELOAD globally (breaks SynthSeg).
MATLAB_CMD="${MATLAB_CMD} cfg.ants_registration_cmd='env LD_LIBRARY_PATH= antsRegistration';"
MATLAB_CMD="${MATLAB_CMD} cfg.ants_apply_cmd='env LD_LIBRARY_PATH= antsApplyTransforms';"
MATLAB_CMD="${MATLAB_CMD} compare_trio_prisma_mpm_scanner_bias(cfg);"

echo "=== Trio/Prisma comparison launcher ===" | tee "$LOG_FILE"
echo "CONDA_DEFAULT_ENV=${CONDA_DEFAULT_ENV:-}" | tee -a "$LOG_FILE"
echo "FREESURFER_HOME=$FREESURFER_HOME" | tee -a "$LOG_FILE"
echo "ANTS wrapper=env LD_LIBRARY_PATH= ..." | tee -a "$LOG_FILE"
echo "SynthSeg flags=--noaddctab --cpu (set in compare_trio_prisma_mpm_scanner_bias.m)" | tee -a "$LOG_FILE"
echo "MATLAB command: $MATLAB_CMD" | tee -a "$LOG_FILE"

cd "$REPO_ROOT"
matlab -batch "$MATLAB_CMD" 2>&1 | tee -a "$LOG_FILE"
