#!/usr/bin/env python
"""Simulate one pair of fake fastq.gz files (R1/R2) like BCL Convert writes them.

Read headers follow the Illumina format:
    @<instrument>:<run number>:<flowcell>:<lane>:<tile>:<x>:<y> <read>:N:0:<index>+<index2>
Bases are random ACGT, qualities random Phred 30-40.

Reproducible: same seed -> same reads, and the same .fastq.gz bytes
(gzip header without timestamp or file name; same zlib version assumed).
"""

import argparse
import gzip
import io
import random


BASES = "ACGT"
QUALS = [chr(33 + q) for q in range(30, 41)] # Phred+33, Q30-Q40


def open_gzip(path):
    """Text handle to a gzip file with a reproducible header (mtime=0, no file name)."""
    raw = open(path, "wb")
    gz = gzip.GzipFile(filename="", mode="wb", compresslevel=6, fileobj=raw, mtime=0)
    return raw, gz, io.TextIOWrapper(gz, encoding="ascii", newline="\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--sample", required=True)
    parser.add_argument("--reads", type=int, required=True, help="number of read pairs")
    parser.add_argument("--read-length", type=int, required=True)
    parser.add_argument("--index-length", type=int, required=True)
    parser.add_argument("--index", required=True, help="'<index>+<index2>', or 'random' (Undetermined)")
    parser.add_argument("--seed", type=int, required=True)
    parser.add_argument("--instrument", required=True)
    parser.add_argument("--run-number", type=int, required=True)
    parser.add_argument("--flowcell", required=True)
    parser.add_argument("--lane", type=int, required=True)
    parser.add_argument("--r1", required=True)
    parser.add_argument("--r2", required=True)
    args = parser.parse_args()

    rng = random.Random(args.seed)
    k = args.index_length
    print("sample:", args.sample, "seed:", args.seed, "read pairs:", args.reads, "read length:", args.read_length)

    handles = [open_gzip(args.r1), open_gzip(args.r2)]
    f1, f2 = handles[0][2], handles[1][2]
    for i in range(args.reads):
        tile = 1101 + i // 100000
        x = rng.randint(1000, 30000)
        y = rng.randint(1000, 30000)
        if args.index == "random":
            index = "".join(rng.choices(BASES, k=k)) + "+" + "".join(rng.choices(BASES, k=k))
        else:
            index = args.index
        read_id = "{}:{}:{}:{}:{}:{}:{}".format(args.instrument, args.run_number, args.flowcell, args.lane, tile, x, y)
        for mate, f in ((1, f1), (2, f2)):
            seq = "".join(rng.choices(BASES, k=args.read_length))
            qual = "".join(rng.choices(QUALS, k=args.read_length))
            f.write("@{} {}:N:0:{}\n{}\n+\n{}\n".format(read_id, mate, index, seq, qual))

    for raw, gz, text in handles:
        text.close() # closes gz
        raw.close()

    print("written:", args.r1, args.r2)


if __name__ == "__main__":
    main()
