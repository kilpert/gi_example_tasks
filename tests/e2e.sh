#!/usr/bin/env bash
## End-to-end test on the example runs: simulate -> write QC run config -> QC -> verify.
##
## Usage: e2e.sh [run ...]        (default: run012 run013)
##
## The QC run config is written the way an automation would do it: find the finished run folder
## (CopyComplete.txt) in device_output/ whose SampleSheet.csv has RunName == <run>.
## An existing tasks/fastq_qc/config/runs/<run>.yaml is left untouched.

set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"
runs=("$@")
[[ ${#runs[@]} -eq 0 ]] && runs=(run012 run013)

for run in "${runs[@]}"; do
    echo "########## $run: simulate"
    "$repo/tasks/sim_illumina_run/run.sh" "config/runs/$run.yaml"

    echo "########## $run: QC run config"
    qc_yaml="$repo/tasks/fastq_qc/config/runs/$run.yaml"
    if [[ -f "$qc_yaml" ]]; then
        echo "exists, not touched: $qc_yaml"
    else
        run_folder=""
        for sheet in "$repo"/device_output/*/SampleSheet.csv; do
            dir="$(dirname "$sheet")"
            if [[ -f "$dir/CopyComplete.txt" ]] && grep -qE "^RunName[,	]$run([,	]|$)" "$sheet"; then
                run_folder="$(basename "$dir")"
            fi
        done
        if [[ -z "$run_folder" ]]; then
            echo "ERROR: no finished run folder with RunName $run in $repo/device_output" >&2
            exit 1
        fi
        printf 'run: %s\ndevice_output_dir: ../../device_output/%s\n' "$run" "$run_folder" > "$qc_yaml"
        echo "written: $qc_yaml"
    fi
    cat "$qc_yaml"

    echo "########## $run: QC"
    "$repo/tasks/fastq_qc/run.sh" "config/runs/$run.yaml"

    echo "########## $run: verify"
    "$repo/tests/verify.sh" "$run"
done
