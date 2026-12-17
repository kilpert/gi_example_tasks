#!/usr/bin/env bash
## Check that tasks/fastq_qc/ is self-contained: copy it alone to a temporary directory, run QC there, verify.
##
## Usage: standalone.sh <run>
##   The run folder must already exist (tasks/sim_illumina_run/run.sh config/runs/<run>.yaml).
##   Conda envs of the repo's tasks/fastq_qc/ are reused (no rebuild), unless SNAKEMAKE_CONDA_PREFIX is set.

set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
run="${1:?usage: standalone.sh <run>}"

## run folder, from the repo's QC run config (or found by RunName)
run_dir=""
for sheet in "$repo"/device_output/*/SampleSheet.csv; do
    if grep -qE "^RunName[,	]$run([,	]|$)" "$sheet"; then
        run_dir="$(dirname "$sheet")"
    fi
done
if [[ -z "$run_dir" ]]; then
    echo "ERROR: no run folder with RunName $run in $repo/device_output" >&2
    exit 1
fi

copy="$(mktemp -d "${TMPDIR:-/tmp}/fastq_qc_standalone.XXXXXX")/fastq_qc"
mkdir -p "$copy"
(cd "$repo/tasks/fastq_qc" && tar --exclude=./.snakemake --exclude=./results --exclude='./config/runs/*.yaml' -cf - .) | (cd "$copy" && tar -xf -)
printf 'run: %s\ndevice_output_dir: %s\n' "$run" "$run_dir" > "$copy/config/runs/$run.yaml"
echo "standalone copy: $copy"

if grep -rn '\.\./' "$copy/run.sh" "$copy/workflow" | grep -v '"\.\./envs/' ; then
    echo "WARNING: references outside fastq_qc/ found (see above)"
fi

export SNAKEMAKE_CONDA_PREFIX="${SNAKEMAKE_CONDA_PREFIX:-$repo/tasks/fastq_qc/.snakemake/conda}"
"$copy/run.sh" "config/runs/$run.yaml"
"$repo/tests/verify.sh" "$run" --results "$copy/results/$run"
