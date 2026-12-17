#!/usr/bin/env bash
## Compare the QC results of a run (and its run folder) with the shipped reference in tests/expected/<run>/.
##
## Usage: verify.sh <run> [--results DIR] [--strict] [--update]
##   --results DIR   QC results of the run (default: tasks/fastq_qc/results/<run>)
##   --strict        fail if there is no reference for <run> (default: skip with exit 0)
##   --update        write the observed values as new reference (review the git diff afterwards!)
##
## Compared (deterministic):
##   SampleSheet.csv, md5 of the uncompressed fastq content, read_counts.tsv, whitelist.txt, blacklist.txt,
##   fastqc_summary.tsv, fastqc_basic_stats.tsv, qc_summary.json (without the absolute device_output_dir)
## Informational only (warning on difference): md5 of the .fastq.gz bytes (depends on the zlib build)
## Not compared: logs, FastQC html/zip (contain dates), .snakemake/
##
## Exit code: 0 = match (or skipped), 1 = difference, 2 = usage/input error

set -euo pipefail

repo="$(cd "$(dirname "$0")/.." && pwd)"

run=""
results=""
strict=0
update=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --results) results="$(realpath "$2")"; shift 2 ;;
        --strict) strict=1; shift ;;
        --update) update=1; shift ;;
        -h|--help) sed -n '2,/^$/p' "$0" | sed 's/^## \{0,1\}//'; exit 0 ;;
        -*) echo "ERROR: unknown option: $1" >&2; exit 2 ;;
        *) run="$1"; shift ;;
    esac
done
if [[ -z "$run" ]]; then
    sed -n '2,/^$/p' "$0" | sed 's/^## \{0,1\}//'
    exit 2
fi
results="${results:-$repo/tasks/fastq_qc/results/$run}"
expected="$repo/tests/expected/$run"

if [[ ! -d "$expected" && $update -eq 0 ]]; then
    if [[ $strict -eq 1 ]]; then
        echo "FAIL: no reference for run $run ($expected)"
        exit 1
    fi
    echo "SKIP: no reference for run $run"
    exit 0
fi

summary="$results/qc_summary.json"
if [[ ! -f "$summary" ]]; then
    echo "ERROR: $summary not found (QC not run or not finished?)" >&2
    exit 2
fi
device_output_dir="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["device_output_dir"])' "$summary")"
fastq_dir="$device_output_dir/Analysis/1/Data/BCLConvert/fastq"

## collect observed values
observed="$(mktemp -d "${TMPDIR:-/tmp}/verify_${run}.XXXXXX")"
trap 'rm -rf "$observed"' EXIT

cp "$device_output_dir/SampleSheet.csv" "$observed/"
(
    cd "$fastq_dir"
    for f in *.fastq.gz; do
        printf '%s  %s\n' "$(gzip -dc "$f" | md5sum | cut -d' ' -f1)" "${f%.gz}"
    done
) | LC_ALL=C sort -k2 > "$observed/fastq_md5.txt"
(cd "$fastq_dir" && md5sum *.fastq.gz) | LC_ALL=C sort -k2 > "$observed/fastq_gz_md5.txt"
cp "$results/read_counts/read_counts.tsv" \
   "$results/sample_lists/whitelist.txt" \
   "$results/sample_lists/blacklist.txt" \
   "$results/fastqc/fastqc_summary.tsv" \
   "$results/fastqc/fastqc_basic_stats.tsv" \
   "$observed/"
python3 - "$summary" "$observed/qc_summary.json" <<'EOF'
import json, sys
summary = json.load(open(sys.argv[1]))
summary.pop("device_output_dir")             # absolute path, differs between setups
with open(sys.argv[2], "w") as f:
    json.dump(summary, f, indent=2, sort_keys=True)
    f.write("\n")
EOF

if [[ $update -eq 1 ]]; then
    rm -rf "$expected"
    mkdir -p "$expected"
    cp "$observed"/* "$expected/"
    echo "UPDATED: $expected"
    exit 0
fi

## compare
status=0
for f in "$expected"/*; do
    name="$(basename "$f")"
    if [[ ! -f "$observed/$name" ]]; then
        echo "FAIL: $name: not observed"
        status=1
    elif cmp -s "$f" "$observed/$name"; then
        echo "ok    $name"
    elif [[ "$name" == "fastq_gz_md5.txt" ]]; then
        echo "WARN  $name: compressed bytes differ (different zlib build?); uncompressed content is authoritative"
    else
        echo "FAIL  $name"
        diff "$f" "$observed/$name" | sed 's/^/      /' || true
        status=1
    fi
done

if [[ $status -eq 0 ]]; then
    echo "PASS: run $run matches the reference"
else
    echo "FAIL: run $run differs from the reference"
fi
exit $status
