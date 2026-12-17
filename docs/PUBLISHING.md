# Publication checklist: GitHub release v1.2.0 and Zenodo DOI

## 1. Final local checks

Before making the repository public:

- Confirm public-release permission and separately confirm licensing authority and any third-party promotional use. Review all Git history, branches, tags, releases and attachments before changing repository visibility.
- Search the full repository for usernames, internal project/billing codes, sample IDs, patient identifiers, internal paths, hostnames, emails, tokens, and credentials.
- Do not commit the original Parse HTML report, sample-loading workbook, `.nextflow/`, `work/`, raw LSF logs, or production parameter files.
- Replace `YOUR_GITHUB_USERNAME` in `README.md` and `CITATION.cff`.
- Optionally add your ORCID to `CITATION.cff` before the release.
- Review `LICENSE` and `COPYRIGHT.md`. Confirm authority to grant MIT and the copyright-holder name before publication.

## 2. Recommended GitHub metadata

**Repository name**

`Parse_Biosciences_split-pipe_Nextflow_workflow-public`

**Description**

`Validated Nextflow DSL2 workflow for Parse Biosciences split-pipe v1.9.0 on HPC/LSF, with FASTQ merging, QC, per-sublibrary processing, and combine.`

**Topics**

`nextflow`, `bioinformatics`, `single-cell-rna-seq`, `scrna-seq`, `parse-biosciences`, `split-pipe`, `hpc`, `lsf`, `reproducible-research`, `workflow`

## 3. Initialize and push

Create a new empty GitHub repository (not a fork or import). Extract this release into a fresh directory with no `.git` folder. Do not copy the old repository history. Initially keep the new repository private until final review. Check that your Git author name and email are suitable for public display (a GitHub noreply email is an option).

```bash
git init
git branch -M main
git add .
git status
git commit -m "Release v1.2.0: validated Parse split-pipe Nextflow workflow"
git remote add origin https://github.com/YOUR_GITHUB_USERNAME/Parse_Biosciences_split-pipe_Nextflow_workflow-public.git
git push -u origin main
```

Before committing, inspect `git status` and `git diff --cached` carefully. Verify the remote URL and commit history before changing visibility.

## 4. Create the GitHub release

1. On GitHub, open **Releases** → **Draft a new release**.
2. Create tag `v1.2.0` targeting `main`.
3. Release title: `v1.2.0 — validated public release`.
4. Paste the contents of `RELEASE_NOTES_v1.2.0.md` into the release notes.
5. Do not attach production reports or private data.
6. Publish the release only after the repository and metadata are final.

## 5. Zenodo: connect before creating the archival release when possible

1. Sign in to Zenodo and connect your GitHub account.
2. Open the Zenodo GitHub integration page, sync repositories, and enable `Parse_Biosciences_split-pipe_Nextflow_workflow-public`.
3. Zenodo can use `CITATION.cff` metadata for GitHub software releases. This repository intentionally does not include `.zenodo.json`, so there is one metadata source to maintain.
4. Create/publish the GitHub `v1.2.0` release. Zenodo should ingest the enabled release and create a software record/DOI.
5. Verify the Zenodo record title, creator name, version, publication date, description, and repository link before treating the DOI as final.

### License metadata

After confirming licensing authority and the copyright-holder notice, select MIT in Zenodo to match `LICENSE` and `CITATION.cff`. Delay publication if these rights are unresolved.

## 6. Add the DOI back to GitHub

After Zenodo assigns the DOI:

1. Add the DOI to the README citation section.
2. Add the DOI to `CITATION.cff` using its `doi:` field.
3. Add a Zenodo DOI badge near the top of `README.md` if desired.
4. Commit these metadata-only changes to `main`.

Do **not** move or recreate the `v1.2.0` tag after publication just to add the DOI. The archived release should remain immutable. The DOI can point to the archived release while `main` contains the later metadata update.

## 7. Future releases

For code changes, update `VERSION` and `CHANGELOG.md`, create a new Git tag/release (for example `v1.2.1` or `v1.3.0`), and allow Zenodo to archive the new version. Cite the version-specific DOI when exact reproducibility matters.
