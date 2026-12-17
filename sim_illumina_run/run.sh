#!/usr/bin/env bash
## Simulate one Illumina sequencing run (NovaSeq X style run folder).
##
## Usage: run.sh <run.yaml> [extra snakemake args]
##   run.sh config/runs/run012.yaml
##   run.sh config/runs/run012.yaml --config output_root=/mnt/fake_sequencer
##
## Environment:
##   CORES                    number of cores (default: 4)
##   SNAKEMAKE_CONDA_PREFIX   shared directory for conda envs (optional)
##   SNAKEMAKE_VERSION_CHECK  set to 0 to skip the snakemake version check

set -euo pipefail

workflow_dir="$(cd "$(dirname "$0")" && pwd)"

if [[ $# -lt 1 ]]; then
    sed -n '2,/^$/p' "$0" | sed 's/^## \{0,1\}//'
    exit 2
fi

## run yaml: relative to the caller's directory, else relative to the workflow directory
run_yaml="$1"; shift
if [[ -f "$run_yaml" ]]; then
    run_yaml="$(realpath "$run_yaml")"
elif [[ -f "$workflow_dir/$run_yaml" ]]; then
    run_yaml="$workflow_dir/$run_yaml"
else
    echo "ERROR: run config not found: $run_yaml" >&2
    exit 2
fi

cd "$workflow_dir"

## snakemake version must match the pinned driver environment
pinned="$(sed -n 's/^ *- *snakemake *=\{1,2\} *\([0-9.]*\).*/\1/p' environment.yaml)"
found="$(snakemake --version)"
echo "snakemake: $found (pinned: $pinned)"
if [[ "${SNAKEMAKE_VERSION_CHECK:-1}" != "0" && "$found" != "$pinned" ]]; then
    echo "ERROR: snakemake $found does not match pinned version $pinned (see environment.yaml)" >&2
    exit 2
fi

conda_prefix=()
if [[ -n "${SNAKEMAKE_CONDA_PREFIX:-}" ]]; then
    conda_prefix=(--conda-prefix "$SNAKEMAKE_CONDA_PREFIX")
fi

exec snakemake \
    --cores "${CORES:-4}" \
    --use-conda "${conda_prefix[@]}" \
    -p --rerun-incomplete \
    --configfile "$run_yaml" \
    "$@"
