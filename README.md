# gi_example_tasks

Reference example jobs for testing automated bioinformatics setups (e.g. Windmill, AI-invoked jobs).

**These are not real data.** The workflows use the same mechanisms as real ones (Snakemake, conda envs,
Illumina run folder layout, FastQC) to produce files like their real counterparts. They are proofs of
concept for the software stack: calling them from an automation must give the same results as calling
them manually in a terminal.

## Quickstart

Requires conda (e.g. [Miniforge](https://github.com/conda-forge/miniforge)); the first run downloads the
per-rule conda envs (Python, FastQC) and takes a few minutes.

```bash
git clone https://github.com/kilpert/gi_example_tasks.git
cd gi_example_tasks
conda env create -n gi_example_tasks -f tasks/fastq_qc/environment.yaml
conda activate gi_example_tasks
tests/e2e.sh
```

`tests/e2e.sh` simulates the example runs run012 and run013, writes their QC run configs, runs QC and compares
the results with the references in `tests/expected/`. Each run ends with `PASS: run <run> matches the reference`.

## Layout

```
gi_example_tasks/
    device_output/            # the "sequencer share": simulated run folders (gitignored)
    tasks/
        sim_illumina_run/     # workflow 1: simulate an Illumina sequencing run   (run by you)
        fastq_qc/             # workflow 2: QC on the fastq files of one run      (run by the automation)
    tests/                    # reference results + verification                  (for you only)
```

Only `tasks/fastq_qc/` and `device_output/` should be visible to the automation. `tasks/fastq_qc/` is self-contained
(no references outside its directory) and knows nothing about `tests/`.

## Setup

```bash
conda env create -n gi_example_tasks -f tasks/fastq_qc/environment.yaml    # snakemake 9.10.1
conda activate gi_example_tasks
```

Both workflows ship the same pinned `environment.yaml`; `run.sh` fails if the active snakemake version differs
(`SNAKEMAKE_VERSION_CHECK=0` skips the check). Rule software comes from per-rule conda envs (`--use-conda`);
`SNAKEMAKE_CONDA_PREFIX=/shared/conda` lets several setups share pre-built envs.

## 1. Simulate a sequencing run (`tasks/sim_illumina_run/`)

```bash
tasks/sim_illumina_run/run.sh config/runs/run012.yaml
```

Creates a NovaSeq X style run folder:

```
device_output/20261214_AB01234_0123_C50DE9FGT5/
    SampleSheet.csv                                    # v2, RunName = run012
    CopyComplete.txt                                   # written last: run finished
    Analysis/1/Data/BCLConvert/fastq/
        sample-001_S1_L001_R1_001.fastq.gz, ..._R2_001.fastq.gz
        ...
        Undetermined_S0_L001_R1_001.fastq.gz, ..._R2_001.fastq.gz
```

Config: `config/config.yaml` (defaults) + `config/runs/<run_name>.yaml` (per run). The run folder name is built
from `run_date`, `instrument`, `run_number` and `flowcell`. Samples are either an explicit list
(`samples: [{name, reads}]`) or generated (`n_samples` + `reads_min`/`reads_max` -> `sample-001`, ...).
The `seed` makes everything reproducible: the same config gives the same reads and the same `.fastq.gz` bytes.

Write the run folder somewhere else (e.g. a share watched by the automation):

```bash
tasks/sim_illumina_run/run.sh config/runs/run012.yaml --config output_root=/mnt/fake_sequencer
```

Example runs (shipped with expected QC results, threshold 50000):

| run    | run folder                          | samples | blacklist                  |
|--------|-------------------------------------|---------|----------------------------|
| run012 | 20261214_AB01234_0123_C50DE9FGT5    | 3       | sample-002                 |
| run013 | 20261216_AB01234_0124_C51AB3XYT5    | 7       | sample-002, sample-005     |

run013 also has `sample-004` with exactly 50000 read pairs (on the whitelist: `>=` threshold).

## 2. QC (`tasks/fastq_qc/`)

Write a run config (this is what the automation does), then run QC:

```bash
cat > tasks/fastq_qc/config/runs/run012.yaml <<EOF
run: run012
device_output_dir: ../../device_output/20261214_AB01234_0123_C50DE9FGT5
EOF
tasks/fastq_qc/run.sh config/runs/run012.yaml
```

Results: `tasks/fastq_qc/results/run012/` (`qc_summary.json`, read counts, whitelist/blacklist, FastQC).
See [tasks/fastq_qc/README.md](tasks/fastq_qc/README.md).

## 3. Verify (`tests/`)

```bash
tests/e2e.sh                  # run012 + run013: simulate -> QC run config -> QC -> verify
tests/verify.sh run012        # compare tasks/fastq_qc/results/run012 with tests/expected/run012
tests/standalone.sh run012    # copy tasks/fastq_qc/ alone to a temp dir, run QC there, verify
```

`verify.sh` compares only deterministic outputs: the sample sheet, md5 of the uncompressed FASTQ content,
read counts, sample lists, FastQC module status and Basic Statistics, and `qc_summary.json` (without the absolute
path). Runs without a reference are skipped (`--strict` makes that a failure), so the same check can follow any run.
`--update` rewrites a reference from the current results.

## License

MIT, see [LICENSE](LICENSE).
