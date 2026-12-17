# Parse Biosciences split-pipe Nextflow workflow

An independently developed **Nextflow DSL2** workflow that integrates the official Parse Biosciences **split-pipe** software as its core single-cell RNA-seq data processing engine. Designed for automated, scalable and reproducible processing of Evercode WT data on HPC, the original workflow was validated with LSF using **split-pipe v1.9.0**.

> **Validated release: v1.2.0**  
> The full 14-sublibrary production workflow was successfully run with LSF and compared with an independently executed Bash/LSF implementation. The final Parse aggregate CSV and HTML report were **byte-identical (matching SHA-256 digests)** between the two implementations. This describes the tested environment and does not imply institutional endorsement. See [Validation](docs/validation.md).

## Motivation and innovation

This workflow addresses practical production challenges beyond wrapping `split-pipe` in Nextflow. Sequencing may arrive in multiple deliveries, including top-off runs, while large FASTQ files, parallel jobs and cluster-specific environments require careful orchestration.

| Production challenge | Technical contribution |
|---|---|
| Fragmented sequencing deliveries | Automated sublibrary discovery, cross-delivery detection and collision-safe merging of I1/I2/R1/R2 FASTQs across lanes and deliveries. |
| Expensive integrity checks | Source and merged gzip integrity checks during merging, followed by lightweight structural and provenance QC without a redundant full gzip scan. |
| Premature downstream processing | A global QC barrier preserves complete sublibrary tuples and prevents split-pipe tasks from starting before all pre-Parse QC tasks pass. |
| HPC deployment and compatibility | Troubleshooting split-pipe installation and runtime environment setup; explicit Conda executable discovery, non-interactive activation and child-shell checks. |
| Failure detection and recovery | Explicit QC and output validation, task-level failure reporting, execution trace and cache-aware restart with Nextflow `-resume`. |
| Large-scale processing | Parallel per-sublibrary split-pipe execution with configurable LSF resources and non-interactive Conda initialization. |
| Different project sizes | Validated per-sublibrary outputs; conditional combine for two or more sublibraries, with a direct final output for single-sublibrary runs. |
| Reproducibility and reuse | Separation of workflow logic, project parameters and scheduler configuration; Nextflow resume support; comparison against an independent Bash/LSF implementation. |

The contribution is workflow engineering and reproducible integration of existing tools, not a new single-cell quantification algorithm or a modification of split-pipe itself. The official split-pipe software performs the core data processing; this workflow automates input preparation, quality-control gates, execution orchestration and output validation around it.

### HPC deployment and runtime troubleshooting

Integrating the official split-pipe software into an HPC batch workflow required troubleshooting installation/environment setup and runtime behavior. The supplied LSF profile captures practical solutions: explicit Conda executable discovery, PATH propagation, non-interactive Bash activation, child-shell checks, scheduler-aware thread counts and configurable per-slot memory requests. A controller-job launcher also supports long-running orchestration. These adaptations address deployment and execution compatibility rather than changing the vendor's software or algorithms. Installation remains a separate prerequisite; other HPC sites may require different settings.

### Reliability compared with manual step-by-step execution

Instead of manually coordinating individual split-pipe commands and intermediate outputs, the workflow expresses dependencies in Nextflow DSL2. It combines explicit QC gates and output checks with parallel scheduling, task-level failure reporting, execution reports, traces and cache-aware recovery. The configured error strategy is `terminate`: a failed task stops the workflow rather than silently proceeding. After diagnosing and correcting a failure, users can restart with `-resume` to reuse eligible successful tasks, provided the cache and required work outputs remain available. This reduces manual bookkeeping and unnecessary recomputation and supports reproducibility; it does not guarantee success or identical results across all environments. Caching, scheduling and execution reporting are Nextflow capabilities integrated into this workflow, not newly invented mechanisms.

## Workflow architecture

![Workflow architecture showing FASTQ discovery, merging, global QC barrier, parallel processing and conditional finalization](docs/assets/workflow_architecture.svg)

See [workflow details](docs/workflow.md) for process names, reference preparation and execution semantics.

## Validation and reproducibility

![Validation summary](docs/assets/validation_summary.svg)

The original v1.2.0 workflow was validated with LSF across 14 sublibraries. Two final aggregate artifacts matched the independent Bash/LSF implementation byte for byte. This is evidence for reproducibility of those artifacts in the tested dataset, not a guarantee of equivalence for every dataset or environment. The public configuration cleanup has not been independently revalidated on LSF. See [validation details](docs/validation.md).

## Validated software/environment

The validated production run used:

- **Parse Biosciences split-pipe:** v1.9.0
- **Chemistry:** v3
- **Kit:** `WT_mega`
- **Workflow engine:** Nextflow DSL2
- **Scheduler:** LSF
- **Validation:** validated with LSF
- **Conda:** an existing cluster Conda installation with a pre-created `spipe-1.9.0` environment

This repository **does not install split-pipe or Conda for you**. Before running the workflow, install or load Nextflow and Conda according to your institution, install split-pipe v1.9.0 in a Conda environment, and make that environment available to compute jobs. The supplied LSF profile defaults to `conda3/202402` and `spipe-1.9.0`, but both can be overridden with environment variables.

## Repository layout

```text
.
├── main.nf                    # workflow logic
├── nextflow.config            # global Nextflow configuration/profiles
├── VERSION
├── CITATION.cff               # GitHub citation metadata
├── CHANGELOG.md
├── LICENSE                   # MIT License
├── COPYRIGHT.md              # attribution and third-party notices
├── RELEASE_NOTES_v1.2.0.md  # text for the GitHub v1.2.0 release
├── run.sh                     # direct Nextflow launcher
├── run_lsf_controller.sh      # optional LSF controller-job launcher
├── conf/
│   └── lsf.config          # validated LSF profile template
├── params/
│   ├── template.yaml          # copy for a new project
│   └── example.yaml           # sanitized example
└── docs/
    ├── workflow.md
    ├── validation.md
    ├── PUBLISHING.md         # GitHub release + Zenodo DOI checklist
    └── assets/
        ├── workflow_architecture.svg
        └── validation_summary.svg
```

Project-specific data, raw logs, work directories, sample-loading workbooks, and generated reports are intentionally excluded from the public repository.

## Requirements

You need **Nextflow**, an HPC/local execution environment, **Conda**, and a working **split-pipe v1.9.0** Conda environment. You also need a Parse Biosciences sample-loading table and either an existing split-pipe reference or FASTA/GTF files from which to build one.

For the validated LSF profile, users should load/install the required software themselves. For example, your site may use commands conceptually similar to:

```bash
module load Nextflow/<VERSION>
module load conda3/<VERSION>
conda activate spipe-1.9.0
split-pipe -V
```

Module names and paths vary by institution; adjust them for your cluster.

## Configure a project

Copy the template rather than editing workflow code:

```bash
cp params/template.yaml params/my_project.yaml
```

Then edit the new file:

```yaml
input_dirs:
  - /path/to/sequencing_delivery_1
  # - /path/to/topoff_delivery_2

outdir: /path/to/project/results
chemistry: v3
kit: WT_mega
sample_loading_table: /path/to/Parse_Sample_Loading_Table.xlsm

build_reference: false
genome: /path/to/existing/splitpipe/reference

# Required only when build_reference: true
genome_name: GRCm39
fasta: /path/to/genome.fa.gz
genes: /path/to/genes.gtf.gz

# Optional assertion for expected cross-delivery/top-off sublibraries
expected_topoff_ids: []
```

The public repository intentionally contains no real sample IDs, project paths, reference paths, or sample-loading workbook.

## Run on LSF

The LSF profile is the configuration used for production validation, but the billing/project code is deliberately not stored in the repository.

Set your authorized LSF project and, if necessary, override the module/environment names:

```bash
export LSF_PROJECT="YOUR_LSF_PROJECT"
export LSF_QUEUE="YOUR_LSF_QUEUE"
export CONDA_MODULE="conda3/202402"
export SPLITPIPE_ENV="spipe-1.9.0"
```

Then run:

```bash
nextflow run main.nf \
  -profile lsf \
  -params-file params/my_project.yaml
```

On the validated LSF setup, a long-lived Nextflow controller was more robust when submitted as an LSF job rather than detached from an interactive shell. The helper launcher provides that pattern:

```bash
./run_lsf_controller.sh params/my_project.yaml work_my_project nf_my_project
```

Resume an interrupted workflow after correcting the failure, using the same launch directory, parameters and work directory as the original run:

```bash
nextflow run main.nf -profile lsf -params-file params/my_project.yaml -resume
```

If the original run used `-work-dir work_my_project`, include that same option when resuming. The direct `run.sh` launcher also accepts `-resume` (and `-work-dir`); the controller helper does not currently forward extra arguments, so submit the equivalent Nextflow command with `-resume` in a controller job if needed. Preserve `.nextflow/` and the actual work directory. Cache reuse depends on task hashes and the availability of required task outputs. Inspect the Nextflow log, task `.command.err`/`.command.log` and execution trace to diagnose failures; automatic retries are not configured.

## LSF resource model

The validated profile uses explicit LSF per-slot `rusage[mem=...]` requests because that reproduced the resource semantics of the independently validated Bash/LSF workflow on this cluster.

| Process | CPUs | LSF `rusage[mem=...]` per slot |
|---|---:|---:|
| `WRITE_SAMPLE_MANIFEST` | 1 | 1 GB |
| `MERGE_FASTQ` | 1 | 2 GB |
| `PREPARSE_QC` | 1 | 2 GB |
| `MKREF` | 10 | 10 GB |
| `SPLITPIPE_ALL` | 10 | 10 GB |
| `VALIDATE_PARSE` | 1 | 2 GB |
| `COMBINE_SUBLIBRARIES` | 4 | 10 GB |

These settings are **site-specific starting points, not universal recommendations**. Users on other clusters should create or modify an execution profile for their scheduler and memory semantics.

## Conda and split-pipe handling

For processes labeled `splitpipe`, the LSF profile:

1. loads the configured Conda module;
2. resolves the real Conda executable;
3. places its directory on `PATH`;
4. initializes the Bash Conda hook;
5. activates the configured split-pipe environment;
6. verifies `conda` and `split-pipe`;
7. verifies that a child `/bin/sh` can execute `conda list`.

The last check is intentional: split-pipe v1.9.0 can invoke Conda from a child shell, which exposed environment-initialization differences between interactive shells and LSF compute jobs during development.

## QC strategy

`MERGE_FASTQ` performs the expensive gzip integrity validation on source FASTQs and on the merged FASTQs. `PREPARSE_QC` deliberately does **not** repeat a full `gzip -t` scan; instead it performs fast structural and provenance checks. A global barrier prevents any `SPLITPIPE_ALL` task from starting until all sublibraries pass PRE-PARSE QC.

split-pipe is given `--nthreads ${task.cpus}` so that it follows the scheduler allocation rather than choosing threads from all CPUs visible on a large shared-memory node.

See [workflow details](docs/workflow.md) for additional details.

## Outputs

Typical output structure:

```text
<outdir>/
├── fastq/                  # merged FASTQs
├── manifests/
│   ├── sample_manifest.tsv
│   ├── merge_records/
│   └── sublibs_list.txt    # multi-sublibrary runs
├── qc/
├── parsed_count/           # per-sublibrary split-pipe outputs
├── combined/               # multi-sublibrary combined output
└── reference/              # when build_reference=true
```

Nextflow execution metadata (report, timeline, trace, DAG) is written to `pipeline_info/` and is ignored by Git because it can contain environment-specific paths and execution metadata.

## Validation

Version 1.2.0 completed a real **14-sublibrary** production run with LSF using **split-pipe v1.9.0, chemistry v3, and `WT_mega`**. The final outputs were compared against an independently executed Bash/LSF workflow using the same input data and analysis configuration.

### Independent workflow reproducibility

The following final artifacts were byte-identical between the Nextflow/LSF run and the independently executed Bash/LSF workflow:

- `agg_sample_summary.csv`
- `all-sample_analysis_summary.html`

Both comparisons produced matching SHA-256 digests. This validates the final aggregate output for the tested dataset while keeping the private dataset and internal filesystem details out of this repository. See [docs/validation.md](docs/validation.md).

![Validation overview](docs/assets/validation_summary.svg)

## Data privacy

No real sequencing data, sample identifiers, internal project names, billing/project codes, sample-loading workbooks, raw execution logs, or institution-internal filesystem paths are included in this public repository.

If you publish screenshots from your own Parse HTML reports, inspect them carefully for sample IDs, filenames, usernames, paths, project identifiers, and other metadata before committing them. Prefer a cropped/redacted image or a synthetic example over uploading the complete HTML report.

## Citation

If this workflow contributes to your analysis, **please cite this GitHub repository and acknowledge the workflow development and validation work by Jia-Hua (George) Qu**. GitHub can display a **“Cite this repository”** button from the included `CITATION.cff` file.

Suggested citation before a DOI is available:

> Qu, J.-H. (George). *Parse Biosciences split-pipe Nextflow workflow for HPC/LSF*, version 1.2.0. GitHub repository. https://github.com/YOUR_GITHUB_USERNAME/Parse_Biosciences_split-pipe_Nextflow_workflow-public

For a stable scholarly citation, create a GitHub release and archive it with Zenodo to obtain a DOI; then update `CITATION.cff` and this README with the DOI. See [docs/PUBLISHING.md](docs/PUBLISHING.md) for the publication checklist.

Please also cite Parse Biosciences/split-pipe and other scientific software used in your analysis as appropriate.

## Reuse and adaptation

This workflow was optimized around the validated LSF environment. Other institutions may need to modify the scheduler profile, module names, Conda initialization, queue/project settings, and memory requests. Validate the workflow on your own system before production use.

## License

The original workflow code and documentation are prepared for release under the [MIT License](LICENSE). The official Parse Biosciences split-pipe software is a separately installed dependency and remains subject to its own applicable license and terms of use, as do other third-party dependencies. This repository does not distribute or relicense split-pipe.

This is an independently developed integration, not an official Parse Biosciences product. References to Parse Biosciences identify the technology used and do not imply affiliation, sponsorship or endorsement. No trademark rights are granted. See [COPYRIGHT.md](COPYRIGHT.md) for attribution and third-party notices.
