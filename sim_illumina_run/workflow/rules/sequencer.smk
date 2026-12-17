## The simulated sequencer: sample sheet -> fastq files (BCL Convert) -> CopyComplete.txt (written last)


## sample sheet (in a real run: uploaded by the lab before the run starts)

rule sample_sheet:
    output:
        os.path.join(run_dir, "SampleSheet.csv")
    params:
        samples=" ".join("{}:{}:{}".format(s["name"], s["index"], s["index2"]) for s in samples),
        index_length=index_length,
    log:
        os.path.join(log_dir, "sample_sheet.log")
    conda:
        "../envs/python.yaml"
    shell:
        "python " + SCRIPTS + "/write_sample_sheet.py "
        "--run-name " + run_name + " "
        "--read-length " + str(read_length) + " "
        "--index-length {params.index_length} "
        "--output {output} "
        "{params.samples} "
        ">{log} 2>&1 "


## fake read pairs (in a real run: BCL Convert on the instrument)

rule simulate_fastq:
    output:
        r1=os.path.join(fastq_dir, "{sample}_S{snum}_L001_R1_001.fastq.gz"),
        r2=os.path.join(fastq_dir, "{sample}_S{snum}_L001_R2_001.fastq.gz"),
    params:
        reads=lambda wildcards: by_name[wildcards.sample]["reads"],
        seed=lambda wildcards: by_name[wildcards.sample]["seed"],
        index=lambda wildcards: "{}+{}".format(by_name[wildcards.sample]["index"], by_name[wildcards.sample]["index2"])
            if by_name[wildcards.sample]["index"] else "random",
    log:
        os.path.join(log_dir, "simulate_fastq.{sample}_S{snum}.log")
    conda:
        "../envs/python.yaml"
    shell:
        "python " + SCRIPTS + "/simulate_fastq.py "
        "--sample {wildcards.sample} "
        "--reads {params.reads} "
        "--read-length " + str(read_length) + " "
        "--index-length " + str(index_length) + " "
        "--index {params.index} "
        "--seed {params.seed} "
        "--instrument " + str(config["instrument"]) + " "
        "--run-number " + str(int(config["run_number"])) + " "
        "--flowcell " + str(config["flowcell"]) + " "
        "--lane 1 "
        "--r1 {output.r1} "
        "--r2 {output.r2} "
        ">{log} 2>&1 "


## completion marker: written last, after everything else is in place

rule copy_complete:
    input:
        os.path.join(run_dir, "SampleSheet.csv"),
        all_fastq,
    output:
        os.path.join(run_dir, "CopyComplete.txt")
    shell:
        ": > {output}"
