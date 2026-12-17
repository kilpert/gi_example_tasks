## Run folder checks and sample discovery (at parse time, before any job runs).
##
## The sample sheet is authoritative. The workflow fails if:
##   - CopyComplete.txt or SampleSheet.csv is missing (run not finished)
##   - RunName in the sample sheet differs from 'run'
##   - a sample in the sample sheet has no R1/R2 fastq pair
##   - a fastq file exists that is not in the sample sheet (Undetermined excepted)

import glob
import os
import re


## required run settings (from config/runs/<run>.yaml)
missing = [key for key in ("run", "device_output_dir") if key not in config]
if missing:
    raise ValueError("Missing run settings {} - pass a run config: run.sh config/runs/<run>.yaml".format(missing))

verbose = config.get("verbose", False)

run = str(config["run"])
if not re.fullmatch(r"[A-Za-z0-9_-]+", run):
    raise ValueError("run must match [A-Za-z0-9_-]+, got: {!r}".format(run))

device_output_dir = os.path.abspath(str(config["device_output_dir"]))  # relative paths: relative to this workflow
fastq_dir = os.path.join(device_output_dir, "Analysis", "1", "Data", "BCLConvert", "fastq")
results = os.path.join(str(config["results"]).rstrip("/"), run)
threshold = int(config["threshold"])


## run folder complete?
if not os.path.isdir(device_output_dir):
    raise ValueError("device_output_dir does not exist: {}".format(device_output_dir))
for marker in ("CopyComplete.txt", "SampleSheet.csv"):
    if not os.path.isfile(os.path.join(device_output_dir, marker)):
        raise ValueError("{} not found in {} (run not complete?)".format(marker, device_output_dir))


def read_sample_sheet(path):
    """Parse an Illumina v2 sample sheet: {section: [rows]}; comma or tab separated, trailing empty cells removed."""
    sections = {}
    section = None
    with open(path, newline="") as f:
        for line in f:
            line = line.rstrip("\r\n")
            sep = "," if "," in line else "\t"
            cells = [c.strip() for c in line.split(sep)]
            while cells and cells[-1] == "":
                cells.pop()
            if not cells:
                continue
            m = re.fullmatch(r"\[(.+)\]", cells[0])
            if m:
                section = m.group(1)
                sections[section] = []
            elif section is not None:
                sections[section].append(cells)
    return sections


sheet = read_sample_sheet(os.path.join(device_output_dir, "SampleSheet.csv"))
for section in ("Header", "BCLConvert_Data"):
    if section not in sheet:
        raise ValueError("SampleSheet.csv: section [{}] missing".format(section))

header = {row[0]: (row[1] if len(row) > 1 else "") for row in sheet["Header"]}
if header.get("RunName") != run:
    raise ValueError("SampleSheet.csv RunName {!r} does not match run {!r}".format(header.get("RunName"), run))

data_columns = sheet["BCLConvert_Data"][0]
data_rows = [dict(zip(data_columns, row)) for row in sheet["BCLConvert_Data"][1:]]
if "Sample_ID" not in data_columns:
    raise ValueError("SampleSheet.csv: [BCLConvert_Data] has no Sample_ID column")

## samples in sample sheet order; S number = order of first appearance (like BCL Convert)
samples = []
for row in data_rows:
    if row.get("Lane", "1") != "1":
        raise ValueError("Only single-lane runs (Lane 1) are supported, got lane {!r} for {}".format(row["Lane"], row["Sample_ID"]))
    if row["Sample_ID"] not in samples:
        samples.append(row["Sample_ID"])
if not samples:
    raise ValueError("SampleSheet.csv: no samples in [BCLConvert_Data]")
for sample in samples:
    if not re.fullmatch(r"[A-Za-z0-9_-]+", sample) or sample == "Undetermined":
        raise ValueError("Invalid Sample_ID in SampleSheet.csv: {!r}".format(sample))


def fastq_name(sample, snum, read):
    return "{}_S{}_L001_{}_001".format(sample, snum, read)


## expected fastq files: {sample: {"R1": path, "R2": path}}
fastq = {sample: {read: os.path.join(fastq_dir, fastq_name(sample, i, read) + ".fastq.gz") for read in ("R1", "R2")}
         for i, sample in enumerate(samples, start=1)}

## Undetermined: counted and reported if present, never on the sample lists
undetermined = {read: os.path.join(fastq_dir, fastq_name("Undetermined", 0, read) + ".fastq.gz") for read in ("R1", "R2")}
if any(os.path.isfile(path) for path in undetermined.values()):
    fastq["Undetermined"] = undetermined

expected = {path for reads in fastq.values() for path in reads.values()}
missing_fastq = sorted(path for path in expected if not os.path.isfile(path))
if missing_fastq:
    raise ValueError("fastq files missing for samples in SampleSheet.csv:\n  " + "\n  ".join(missing_fastq))
unexpected = sorted(set(glob.glob(os.path.join(fastq_dir, "*.fastq.gz"))) - expected)
if unexpected:
    raise ValueError("fastq files not in SampleSheet.csv:\n  " + "\n  ".join(unexpected))

fastq_samples = list(fastq)                                     # samples (sheet order) + Undetermined (if present)
fastq_basenames = {os.path.basename(path)[:-len(".fastq.gz")]: path for path in sorted(expected)}
