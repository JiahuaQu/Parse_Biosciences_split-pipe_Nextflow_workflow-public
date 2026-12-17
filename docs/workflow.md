# Nextflow production workflow

## Data flow

![Workflow architecture](assets/workflow_architecture.svg)

```text
input_dirs
   ↓
discover samples + top-offs
   ↓
WRITE_SAMPLE_MANIFEST
   ↓
MERGE_FASTQ
   │  gzip -t source FASTQs
   │  concatenate gzip members
   │  gzip -t merged FASTQs
   ↓
PREPARSE_QC
   │  non-empty I1/I2/R1/R2
   │  merge record has 4 PASS rows
   │  no repeated full gzip scan
   ↓
GLOBAL QC BARRIER
   ↓
SPLITPIPE_ALL (parallel per sublibrary)
   ↓
VALIDATE_PARSE
   ↓
COMBINE_SUBLIBRARIES
```

## Configuration model

Project-specific inputs belong in `params/my_project.yaml`. Cluster-specific execution settings belong in `conf/lsf.config`. Workflow logic belongs in `main.nf`.

For a new project, start from `params/template.yaml`.

## Top-off behavior

A sample found under more than one configured sequencing-delivery directory is classified as `CROSS_DELIVERY`. All matching lanes from all deliveries are merged. `expected_topoff_ids` can optionally turn the known experimental design into a hard assertion.

## PRE-PARSE QC

The production design deliberately avoids doing the same expensive gzip integrity scan twice. Integrity is established during `MERGE_FASTQ`; PRE-PARSE QC is a fast structural gate. If any PRE-PARSE QC task fails, the global barrier prevents all Parse tasks from starting.

## split-pipe invocation

Per-sublibrary Parse is equivalent to:

```bash
split-pipe -m all \
  -c "$CHEMISTRY" \
  -k "$KIT" \
  -g "$GENOME" \
  -f "$R1" \
  -o "$OUT" \
  --samp_sltab "$SAMPLE_LOADING_TABLE" \
  --nthreads "$ALLOCATED_CPUS"
```

The I1/I2/R2 companion files are staged into the same task directory with the merged R1.

Combine is equivalent to:

```bash
split-pipe --mode comb \
  --sublib_list sublibs_list.txt \
  --output_dir combined \
  --nthreads "$ALLOCATED_CPUS"
```

## Reference

When `build_reference: false`, `genome` points to an existing split-pipe reference. When `build_reference: true`, `fasta`, `genes`, and `genome_name` are required and MKREF supplies the generated reference downstream.

## Resume

The workflow uses `errorStrategy = 'terminate'`, explicit input/QC checks and per-sublibrary output validation. Inspect the Nextflow log, execution trace and failed task logs before correcting the cause of a failure. Restart with `-resume` from the same launch directory, preserving `.nextflow/` and the original work directory. Nextflow reuses eligible cached tasks when task hashes and required outputs match; changed or missing outputs may require recomputation. Automatic retries are not configured. See the README for launch examples and controller-helper limitations.

## HPC deployment and compatibility

The LSF profile captures runtime troubleshooting for the separately installed split-pipe dependency: Conda executable discovery, PATH propagation, Bash hook activation, child-shell `conda list` checks, scheduler-aware threads and configurable per-slot memory. These are environment and orchestration adaptations, not modifications to split-pipe source code. Other sites may require different installation and configuration steps.


## Conditional finalization

`split-pipe --mode comb` requires at least two sublibraries. The workflow therefore uses the discovery count to select the final path:

- **1 sublibrary:** run through `VALIDATE_PARSE`, skip `COMBINE_SUBLIBRARIES`, and treat `<outdir>/parsed_count/<sample>_<sublibrary>` as the final Parse output.
- **2 or more sublibraries:** collect all validated Parse directories and run `COMBINE_SUBLIBRARIES`.

This branch is intentional workflow semantics, not a smoke-test exception.
