## Run plan: everything about the simulated run is decided here, deterministically from the config.
## Rules only execute the plan (write sample sheet, fastq files, completion marker).

import os
import random
import re


## required run settings (from config/runs/<run_name>.yaml)
required = ["run_name", "run_date", "instrument", "run_number", "flowcell", "seed"]
missing = [key for key in required if key not in config]
if missing:
    raise ValueError("Missing run settings {} - pass a run config: run.sh config/runs/<run_name>.yaml".format(missing))

verbose = config.get("verbose", False)

run_name = str(config["run_name"])
if not re.fullmatch(r"[A-Za-z0-9_-]+", run_name):
    raise ValueError("run_name must match [A-Za-z0-9_-]+, got: {!r}".format(run_name))

if not re.fullmatch(r"\d{8}", str(config["run_date"])):
    raise ValueError("run_date must be YYYYMMDD (quote it in yaml), got: {!r}".format(config["run_date"]))

seed = int(config["seed"])
read_length = int(config["read_length"])
index_length = int(config["index_length"])
if read_length <= 0:
    raise ValueError("read_length must be > 0, got: {}".format(read_length))


## run folder (named like the sequencer does it): <date>_<instrument>_<run number>_<flowcell>
run_folder = "{}_{}_{:04d}_{}".format(config["run_date"], config["instrument"], int(config["run_number"]), config["flowcell"])
output_root = os.path.abspath(str(config["output_root"]))
run_dir = os.path.join(output_root, run_folder)
fastq_dir = os.path.join(run_dir, "Analysis", "1", "Data", "BCLConvert", "fastq")
log_dir = os.path.join("logs", run_name)


## samples: explicit list or generated (n_samples + reads_min/reads_max)
if "samples" in config and "n_samples" in config:
    raise ValueError("Give either 'samples' (explicit list) or 'n_samples' (generated), not both")

if "samples" in config:
    samples = [{"name": str(s["name"]), "reads": int(s["reads"]), "index": s.get("index"), "index2": s.get("index2")}
               for s in config["samples"]]
elif "n_samples" in config:
    n_samples = int(config["n_samples"])
    if not 1 <= n_samples <= 999:
        raise ValueError("n_samples must be between 1 and 999, got: {}".format(n_samples))
    if config["reads_min"] > config["reads_max"]:
        raise ValueError("reads_min ({}) must be <= reads_max ({})".format(config["reads_min"], config["reads_max"]))
    rng_reads = random.Random("{}-reads".format(seed))
    samples = [{"name": "{}-{:03d}".format(config["sample_prefix"], i),
                "reads": rng_reads.randint(int(config["reads_min"]), int(config["reads_max"])),
                "index": None, "index2": None}
               for i in range(1, n_samples + 1)]
else:
    raise ValueError("Run config needs 'samples' (explicit list) or 'n_samples' (generated)")

names = [s["name"] for s in samples]
for name in names:
    if not re.fullmatch(r"[A-Za-z0-9_-]+", name) or name == "Undetermined":
        raise ValueError("Invalid sample name: {!r} (allowed: [A-Za-z0-9_-]+, not 'Undetermined')".format(name))
if len(set(names)) != len(names):
    raise ValueError("Duplicate sample names: {}".format(names))
for s in samples:
    if s["reads"] < 0:
        raise ValueError("{}: reads must be >= 0".format(s["name"]))


## indexes: given in config, else random (seeded, unique per run)
rng_index = random.Random("{}-index".format(seed))
used = set()
for s in samples:
    for key in ("index", "index2"):
        if s[key] is None:
            while True:
                s[key] = "".join(rng_index.choices("ACGT", k=index_length))
                if s[key] not in used:
                    break
        used.add(s[key])


## S number = position in sample sheet (1-based), like BCL Convert; Undetermined is S0
for i, s in enumerate(samples, start=1):
    s["snum"] = i
    s["seed"] = seed * 1000 + i

undetermined = {
    "name": "Undetermined",
    "snum": 0,
    "seed": seed * 1000,
    "reads": round(sum(s["reads"] for s in samples) * float(config["undetermined_fraction"])),
    "index": None,   # random index per read
    "index2": None,
}
fastq_samples = samples + [undetermined]
by_name = {s["name"]: s for s in fastq_samples}


def fastq_path(s, read):
    return os.path.join(fastq_dir, "{}_S{}_L001_{}_001.fastq.gz".format(s["name"], s["snum"], read))


all_fastq = [fastq_path(s, read) for s in fastq_samples for read in ("R1", "R2")]
