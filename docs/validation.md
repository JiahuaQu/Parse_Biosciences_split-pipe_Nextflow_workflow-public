# Validation of v1.2.0

Version 1.2.0 was validated with LSF and Parse Biosciences split-pipe v1.9.0 in a pre-installed Conda environment. This statement identifies the tested computing environment and does not imply institutional endorsement or sponsorship of this repository.

## Production validation

![Privacy-safe validation summary](assets/validation_summary.svg)


The production validation used 14 sublibraries with Evercode WT Mega chemistry v3. The Nextflow run completed the full workflow, including discovery, FASTQ merging, pre-Parse QC, per-sublibrary split-pipe processing, validation, and multi-sublibrary combine.

The final Nextflow outputs were compared against an independently executed Bash/LSF workflow using the same split-pipe version, chemistry, kit, reference, and input data.

Two final artifacts were byte-identical between the implementations:

| Artifact | Validation |
|---|---|
| `agg_sample_summary.csv` | identical file size and SHA-256 digest |
| `all-sample_analysis_summary.html` | identical file size and SHA-256 digest |

This provides a strong reproducibility check that changing workflow orchestration from direct Bash/LSF submission to Nextflow/LSF did not alter the final Parse Biosciences aggregate results in the validated dataset.

## Privacy note

The public repository intentionally does not include the validation dataset, sample identifiers, sample-loading workbook, internal filesystem paths, billing/project identifiers, raw execution logs, or the original HTML report. Users should validate the workflow on their own data and computing environment.

The schematic above summarizes the validation without distributing report-derived figures or underlying data.
