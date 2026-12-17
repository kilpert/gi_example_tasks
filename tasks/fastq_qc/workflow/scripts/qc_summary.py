#!/usr/bin/env python
"""Write qc_summary.json: one machine-readable result per run.

Cross-check: FastQC 'Total Sequences' of every R1/R2 file must equal the read count of its sample.

Usage: qc_summary.py --run R --device-output-dir D --threshold N --read-counts F --whitelist F
                     --blacklist F --basic-stats F --output F sample:R1name:R2name [...]
"""

import argparse
import csv
import json
import os
import sys


def read_list(path):
    with open(path) as f:
        return [line.strip() for line in f if line.strip()]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--run", required=True)
    parser.add_argument("--device-output-dir", required=True)
    parser.add_argument("--threshold", type=int, required=True)
    parser.add_argument("--read-counts", required=True)
    parser.add_argument("--whitelist", required=True)
    parser.add_argument("--blacklist", required=True)
    parser.add_argument("--basic-stats", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("fastq", nargs="+", help="sample:R1name:R2name (fastq file names without .fastq.gz)")
    args = parser.parse_args()

    with open(args.read_counts) as f:
        pairs = {row["sample"]: int(row["pairs"]) for row in csv.DictReader(f, delimiter="\t")}

    total_sequences = {}
    fastqc_version = None
    with open(args.basic_stats) as f:
        for row in csv.DictReader(f, delimiter="\t"):
            if row["measure"] == "Total Sequences":
                total_sequences[row["fastq"]] = int(row["value"])
            elif row["measure"] == "FastQC version":
                fastqc_version = row["value"]

    errors = []
    for item in args.fastq:
        sample, r1, r2 = item.split(":")
        for name in (r1, r2):
            if total_sequences.get(name) != pairs[sample]:
                errors.append("{}: FastQC Total Sequences {} != read pairs {}".format(name, total_sequences.get(name), pairs[sample]))
    if errors:
        sys.exit("ERROR: FastQC and read counts disagree:\n  " + "\n  ".join(errors))

    samples = [s for s in pairs if s != "Undetermined"]
    summary = {
        "run": args.run,
        "run_folder": os.path.basename(os.path.normpath(args.device_output_dir)),
        "device_output_dir": args.device_output_dir,
        "threshold": args.threshold,
        "n_samples": len(samples),
        "samples": samples,
        "read_pairs": {s: pairs[s] for s in samples},
        "undetermined_pairs": pairs.get("Undetermined"),
        "whitelist": read_list(args.whitelist),
        "blacklist": read_list(args.blacklist),
        "fastqc_version": fastqc_version,
    }

    with open(args.output, "w") as f:
        json.dump(summary, f, indent=2, sort_keys=True)
        f.write("\n")

    print(json.dumps(summary, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
