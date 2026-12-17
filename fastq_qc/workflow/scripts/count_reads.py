#!/usr/bin/env python
"""Count reads in a fastq.gz pair and write one TSV row: sample, R1, R2, pairs.

Exits with an error if R1 and R2 have different read counts (broken pair).

Usage: count_reads.py <sample> <R1.fastq.gz> <R2.fastq.gz> <output.tsv>
"""

import gzip
import sys


def count_reads(fastq_gz):
    with gzip.open(fastq_gz, "rt") as f:
        n_lines = sum(1 for _ in f)
    if n_lines % 4 != 0:
        sys.exit("ERROR: {} has {} lines, not a multiple of 4 (truncated fastq?)".format(fastq_gz, n_lines))
    return n_lines // 4


def main():
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    sample, r1, r2, output_tsv = sys.argv[1:]

    n_r1 = count_reads(r1)
    n_r2 = count_reads(r2)
    print("sample:", sample, "R1:", n_r1, "R2:", n_r2)

    if n_r1 != n_r2:
        sys.exit("ERROR: {}: R1 ({}) and R2 ({}) read counts differ".format(sample, n_r1, n_r2))

    with open(output_tsv, "w") as f:
        f.write("sample\tR1\tR2\tpairs\n")
        f.write("{}\t{}\t{}\t{}\n".format(sample, n_r1, n_r2, n_r1))


if __name__ == "__main__":
    main()
