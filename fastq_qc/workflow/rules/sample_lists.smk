## split samples by read pairs: >= threshold -> whitelist, else blacklist (Undetermined excluded)

rule sample_lists:
    input:
        results + "/read_counts/read_counts.tsv"
    output:
        whitelist=results + "/sample_lists/whitelist.txt",
        blacklist=results + "/sample_lists/blacklist.txt",
    params:
        threshold=threshold
    log:
        results + "/log/sample_lists.log"
    conda:
        "../envs/python.yaml"
    shell:
        "python " + SCRIPTS + "/split_by_threshold.py "
        "{input} "
        "{params.threshold} "
        "{output.whitelist} "
        "{output.blacklist} "
        ">{log} 2>&1 "


## one machine-readable result per run (written last); cross-checks FastQC Total Sequences against read counts

rule qc_summary:
    input:
        read_counts=results + "/read_counts/read_counts.tsv",
        whitelist=results + "/sample_lists/whitelist.txt",
        blacklist=results + "/sample_lists/blacklist.txt",
        basic_stats=results + "/fastqc/fastqc_basic_stats.tsv",
        fastqc_html=[results + "/fastqc/{}_fastqc.html".format(name) for name in fastq_basenames],
    output:
        results + "/qc_summary.json"
    params:
        fastq=" ".join("{}:{}:{}".format(sample, *(os.path.basename(fastq[sample][r])[:-len(".fastq.gz")] for r in ("R1", "R2")))
                       for sample in fastq_samples),
    log:
        results + "/log/qc_summary.log"
    conda:
        "../envs/python.yaml"
    shell:
        "python " + SCRIPTS + "/qc_summary.py "
        "--run " + run + " "
        "--device-output-dir " + device_output_dir + " "
        "--threshold " + str(threshold) + " "
        "--read-counts {input.read_counts} "
        "--whitelist {input.whitelist} "
        "--blacklist {input.blacklist} "
        "--basic-stats {input.basic_stats} "
        "--output {output} "
        "{params.fastq} "
        ">{log} 2>&1 "
