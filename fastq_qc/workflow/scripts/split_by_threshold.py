#!/usr/bin/env python
"""Split samples by read pairs: pairs >= threshold -> whitelist, else blacklist.

Undetermined is never put on a list. Writes one sample name per line, sorted.
Both files are always written (possibly empty).

Usage: split_by_threshold.py <read_counts.tsv> <threshold> <whitelist.txt> <blacklist.txt>
"""

import csv
import sys


def main():
    if len(sys.argv) != 5:
        sys.exit(__doc__)
    read_counts_tsv, threshold, whitelist_txt, blacklist_txt = sys.argv[1:]
    threshold = int(threshold)

    whitelist = []
    blacklist = []
    with open(read_counts_tsv) as f:
        for row in csv.DictReader(f, delimiter="\t"):
            if row["sample"] == "Undetermined":
                continue
            if int(row["pairs"]) >= threshold:
                whitelist.append(row["sample"])
            else:
                blacklist.append(row["sample"])

    print("threshold:", threshold)
    print("whitelist:", sorted(whitelist), len(whitelist))
    print("blacklist:", sorted(blacklist), len(blacklist))

    for path, names in [(whitelist_txt, whitelist), (blacklist_txt, blacklist)]:
        with open(path, "w") as f:
            f.writelines(name + "\n" for name in sorted(names))


if __name__ == "__main__":
    main()
