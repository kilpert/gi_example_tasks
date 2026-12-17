#!/usr/bin/env python
"""Merge per-sample read count TSVs into one table, in the order given.

Usage: merge_read_counts.py <sample1.tsv> [<sample2.tsv> ...] <output.tsv>
"""

import sys


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    tsv_files = sys.argv[1:-1]
    output_tsv = sys.argv[-1]

    header = None
    rows = []
    for tsv in tsv_files:
        with open(tsv) as f:
            lines = f.read().splitlines()
        if header is None:
            header = lines[0]
        elif lines[0] != header:
            sys.exit("ERROR: {}: header differs: {!r} != {!r}".format(tsv, lines[0], header))
        rows.extend(lines[1:])

    print("samples:", len(rows))

    with open(output_tsv, "w") as f:
        f.write(header + "\n")
        for row in rows:
            f.write(row + "\n")


if __name__ == "__main__":
    main()
