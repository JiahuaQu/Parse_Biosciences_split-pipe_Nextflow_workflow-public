# v1.2.0 — validated public release

This is the first publication-ready release of the Parse Biosciences split-pipe Nextflow workflow.

## Highlights

- Nextflow DSL2 workflow for Parse Biosciences Evercode WT processing with split-pipe v1.9.0.
- LSF execution profile optimized and validated with LSF.
- Explicit support for chemistry and kit selection (validated with `v3` and `WT_mega`).
- Multiple sequencing deliveries/top-off handling with collision-safe FASTQ staging and merging.
- Pre-Parse QC barrier before parallel split-pipe processing.
- Per-sublibrary validation and multi-sublibrary combine.
- HPC deployment and runtime troubleshooting captured in the LSF profile, including Conda executable discovery, non-interactive activation and child-shell checks.
- Task-level failure detection, execution reporting and cache-aware restart with Nextflow `-resume` after correcting failures; automatic retries are not configured.
- Privacy-safe public configuration examples; no production sample IDs, paths, billing codes, logs, or raw reports are included.

## Reproducibility validation

A full 14-sublibrary production run was compared with an independently executed Bash/LSF workflow using the same inputs and analysis configuration. The final `agg_sample_summary.csv` and `all-sample_analysis_summary.html` were byte-identical, including matching SHA-256 digests.

## Software environment used for validation

- split-pipe: v1.9.0
- chemistry: v3
- kit: `WT_mega`
- scheduler: LSF
- workflow engine: Nextflow DSL2

## Reuse status

MIT License for the original workflow code and documentation; see `LICENSE` and `COPYRIGHT.md`. The workflow invokes the official Parse Biosciences split-pipe software as a separately installed dependency. It is not an official Parse Biosciences product and does not distribute or relicense split-pipe. Users must comply with the applicable third-party terms.
