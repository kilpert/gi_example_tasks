# fastq_qc

Quality control of the FASTQ files of one Illumina sequencing run (NovaSeq X style run folder):
read pairs per sample, FastQC per FASTQ file, and a whitelist/blacklist of samples by read pairs.

## Run config

One YAML per run in `config/runs/<run>.yaml`, with exactly two keys:

```yaml
run: run012                                                      # RunName from the run's SampleSheet.csv
device_output_dir: ../../device_output/20261214_AB01234_0123_C50DE9FGT5   # the run folder
```

- `run` is the run name chosen by the lab. It must equal `RunName` in `[Header]` of the run's `SampleSheet.csv`.
- `device_output_dir` is the run folder the sequencer created. A relative path is relative to this `tasks/fastq_qc/` directory.

Lab-wide settings (e.g. `threshold`) are in `config/config.yaml`. Do not put them into run configs.

## Usage

```bash
./run.sh config/runs/run012.yaml
```

- Exit code 0: QC finished. Calling it again on the same run does nothing and exits 0.
- Exit code != 0: QC failed (see the output).

The workflow refuses to start if the run folder is not complete or not consistent:
`CopyComplete.txt` or `SampleSheet.csv` missing, `RunName` differs from `run`, a sample in the
sample sheet has no `R1`/`R2` FASTQ pair, or a FASTQ file is not in the sample sheet.
The run folder is only read, never written.

## Input (run folder)

```
<device_output_dir>/
    CopyComplete.txt
    SampleSheet.csv                                   # v2, [BCLConvert_Data]: Lane, Sample_ID, Index, Index2
    Analysis/1/Data/BCLConvert/fastq/
        <Sample_ID>_S<n>_L001_R1_001.fastq.gz         # n = position of the sample in the sample sheet
        <Sample_ID>_S<n>_L001_R2_001.fastq.gz
        Undetermined_S0_L001_R{1,2}_001.fastq.gz      # optional
```

## Output

```
results/<run>/
    qc_summary.json                  # machine-readable result, written last
    read_counts/read_counts.tsv      # sample, R1, R2, pairs (sample sheet order, Undetermined last)
    sample_lists/whitelist.txt       # samples with pairs >= threshold
    sample_lists/blacklist.txt       # samples with pairs <  threshold (Undetermined is never listed)
    fastqc/                          # FastQC html/zip per FASTQ, fastqc_summary.tsv, fastqc_basic_stats.tsv
    log/
```

## Software

- `environment.yaml`: snakemake (pinned; `run.sh` checks the version)
- `workflow/envs/python.yaml`, `workflow/envs/fastqc.yaml`: per-rule conda envs (`--use-conda`)
- `SNAKEMAKE_CONDA_PREFIX=/shared/conda ./run.sh ...` reuses pre-built conda envs.
