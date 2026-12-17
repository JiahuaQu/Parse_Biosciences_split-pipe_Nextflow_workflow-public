# Changelog

## 1.2.0 - 2026-09-30

- Production-validated Nextflow DSL2 workflow for Parse Biosciences split-pipe v1.9.0.
- Explicit chemistry and kit handling (`v3`, `WT_mega` defaults).
- Robust cross-delivery/top-off FASTQ staging and merging.
- Source and merged gzip integrity validation in the merge task without repeating full gzip scans at PRE-PARSE QC.
- Global QC barrier before per-sublibrary Parse tasks.
- Explicit `--nthreads ${task.cpus}` for split-pipe resource control.
- Hardened Conda initialization for split-pipe child-shell checks.
- Validated handling of one-sublibrary runs (skip combine) and multi-sublibrary runs (combine).
- LSF resource semantics reproduced with explicit per-slot `rusage[mem=...]` requests.
- Full 14-sublibrary production validation against an independent Bash/LSF implementation; final aggregate CSV and HTML report were byte-identical.
