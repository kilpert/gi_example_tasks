#!/usr/bin/env python
"""Write an Illumina SampleSheet.csv (v2, BCL Convert, NovaSeq X Series), single lane.

Rows are padded with trailing commas to the width of the data section,
like a sample sheet exported from a spreadsheet.

Usage: write_sample_sheet.py --run-name R --read-length N --index-length N --output F name:index:index2 [...]
"""

import argparse


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--run-name", required=True)
    parser.add_argument("--read-length", type=int, required=True)
    parser.add_argument("--index-length", type=int, required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("samples", nargs="+", help="name:index:index2")
    args = parser.parse_args()

    n = args.read_length
    i = args.index_length
    rows = [
        ["[Header]"],
        ["FileFormatVersion", "2"],
        ["RunName", args.run_name],
        ["InstrumentPlatform", "NovaSeqXSeries"],
        ["IndexOrientation", "Forward"],
        ["AnalysisLocation", "Local"],
        [],
        ["[Reads]"],
        ["Read1Cycles", str(n)],
        ["Read2Cycles", str(n)],
        ["Index1Cycles", str(i)],
        ["Index2Cycles", str(i)],
        [],
        ["[BCLConvert_Settings]"],
        ["SoftwareVersion", "4.4.12"],
        ["OverrideCycles", "Y{n};I{i};I{i};Y{n}".format(n=n, i=i)],
        ["FastqCompressionFormat", "gzip"],
        ["AutoDetectDemuxMode", "None"],
        ["GenerateFastqcMetrics", "true"],
        [],
        ["[BCLConvert_Data]"],
        ["Lane", "Sample_ID", "Index", "Index2"],
    ]
    for sample in args.samples:
        name, index, index2 = sample.split(":")
        rows.append(["1", name, index, index2])

    width = 4
    with open(args.output, "w", newline="") as f:
        for row in rows:
            f.write(",".join(row + [""] * (width - len(row))) + "\r\n")

    print("run name:", args.run_name, "samples:", len(args.samples))
    print("written:", args.output)


if __name__ == "__main__":
    main()
