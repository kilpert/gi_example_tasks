## FastQC per fastq file (incl. Undetermined)

rule fastqc:
    input:
        lambda wildcards: fastq_basenames[wildcards.fastq]
    output:
        html=results + "/fastqc/{fastq}_fastqc.html",
        zip=results + "/fastqc/{fastq}_fastqc.zip",
    log:
        results + "/log/fastqc.{fastq}.log"
    conda:
        "../envs/fastqc.yaml"
    threads: 1
    shell:
        "fastqc "
        "--outdir $(dirname {output.zip}) "
        "--threads {threads} "
        "--dir {resources.tmpdir} "      # temp files ($TMPDIR), not /tmp
        "{input} "
        ">{log} 2>&1 "


## deterministic tables from the FastQC zips: module status (summary.txt) and Basic Statistics

rule fastqc_tables:
    input:
        [results + "/fastqc/{}_fastqc.zip".format(name) for name in fastq_basenames]
    output:
        summary=results + "/fastqc/fastqc_summary.tsv",
        basic_stats=results + "/fastqc/fastqc_basic_stats.tsv",
    log:
        results + "/log/fastqc_tables.log"
    conda:
        "../envs/python.yaml"
    shell:
        "python " + SCRIPTS + "/fastqc_tables.py "
        "--summary {output.summary} "
        "--basic-stats {output.basic_stats} "
        "{input} "
        ">{log} 2>&1 "
