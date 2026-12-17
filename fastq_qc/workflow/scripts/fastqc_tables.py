#!/usr/bin/env python
"""Extract deterministic tables from FastQC zip files.

summary:     fastq, module, status      (from summary.txt)
basic stats: fastq, measure, value      (from the Basic Statistics module of fastqc_data.txt)

The HTML report and the zip itself contain dates/timestamps; these tables do not.

Usage: fastqc_tables.py --summary <summary.tsv> --basic-stats <basic_stats.tsv> <x_fastqc.zip> [...]
"""

import argparse
import os
import zipfile


def read_member(zf, name):
    return zf.read(name).decode("utf-8").splitlines()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--summary", required=True)
    parser.add_argument("--basic-stats", required=True)
    parser.add_argument("zips", nargs="+")
    args = parser.parse_args()

    summary = []
    basic_stats = []
    for path in sorted(args.zips):
        prefix = os.path.basename(path)[:-len(".zip")]           # x_fastqc
        fastq = prefix[:-len("_fastqc")]
        with zipfile.ZipFile(path) as zf:
            for line in read_member(zf, prefix + "/summary.txt"):
                status, module, _filename = line.split("\t")
                summary.append((fastq, module, status))

            in_basic = False
            for line in read_member(zf, prefix + "/fastqc_data.txt"):
                if line.startswith("##FastQC"):
                    basic_stats.append((fastq, "FastQC version", line.split("\t")[1]))
                elif line.startswith(">>Basic Statistics"):
                    in_basic = True
                elif in_basic and line.startswith(">>END_MODULE"):
                    break
                elif in_basic and not line.startswith("#"):
                    measure, value = line.split("\t")
                    basic_stats.append((fastq, measure, value))
        print("read:", path)

    for output, header, rows in [(args.summary, ("fastq", "module", "status"), summary),
                                 (args.basic_stats, ("fastq", "measure", "value"), basic_stats)]:
        with open(output, "w") as f:
            for row in [header] + rows:
                f.write("\t".join(row) + "\n")
        print("written:", output, len(rows), "rows")


if __name__ == "__main__":
    main()
