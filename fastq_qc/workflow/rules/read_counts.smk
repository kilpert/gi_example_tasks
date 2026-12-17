## count read pairs per sample (fails if R1 and R2 differ)

rule count_reads:
    input:
        r1=lambda wildcards: fastq[wildcards.sample]["R1"],
        r2=lambda wildcards: fastq[wildcards.sample]["R2"],
    output:
        results + "/read_counts/per_sample/{sample}.read_counts.tsv"
    log:
        results + "/log/count_reads.{sample}.log"
    conda:
        "../envs/python.yaml"
    shell:
        "python " + SCRIPTS + "/count_reads.py "
        "{wildcards.sample} "
        "{input.r1} "
        "{input.r2} "
        "{output} "
        ">{log} 2>&1 "


## merge per-sample counts into one table (sample sheet order, Undetermined last)

rule merge_read_counts:
    input:
        [results + "/read_counts/per_sample/{}.read_counts.tsv".format(sample) for sample in fastq_samples]
    output:
        results + "/read_counts/read_counts.tsv"
    log:
        results + "/log/merge_read_counts.log"
    conda:
        "../envs/python.yaml"
    shell:
        "python " + SCRIPTS + "/merge_read_counts.py "
        "{input} "
        "{output} "
        ">{log} 2>&1 "
