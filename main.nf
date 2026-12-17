nextflow.enable.dsl=2

/*
 * Parse Biosciences split-pipe Nextflow workflow v1.2.0
 * - discovers samples across one or more sequencing-delivery directories
 * - automatically treats samples present in >1 delivery as cross-delivery/top-off
 * - merges lanes/deliveries for I1/I2/R1/R2
 * - applies a fast structural pre-Parse QC gate (full gzip integrity is already checked during merge)
 * - optionally builds a reference
 * - runs split-pipe per sublibrary
 * - validates parse outputs exist
 * - combines all sublibraries
 */

params.input_dirs          = params.input_dirs ?: []
params.outdir              = params.outdir ?: 'results'
params.chemistry           = params.chemistry ?: 'v3'
params.kit                 = params.kit ?: 'WT_mega'
params.genome              = params.genome ?: null
params.sample_loading_table= params.sample_loading_table ?: null
params.build_reference     = params.build_reference ?: false
params.genome_name         = params.genome_name ?: null
params.fasta               = params.fasta ?: null
params.genes               = params.genes ?: null
params.expected_topoff_ids = params.expected_topoff_ids ?: []

// Expected source name:
// <SAMPLE_ID>_<SUBLIBRARY>_S<number>_L<number>_<I1|I2|R1|R2>_001.fastq.gz
// Directory immediately below each input_dir is expected to be SAMPLE_ID.
def discoverSamples(inputDirs) {
    if (!inputDirs || inputDirs.size() == 0) error "params.input_dirs is empty"

    def bySample = [:].withDefault { [sublib: null, dirs: [] as Set, reads: [I1:[], I2:[], R1:[], R2:[]]] }
    def re = /^([^_]+)_([^_]+)_S\d+_L\d+_(I1|I2|R1|R2)_001\.fastq\.gz$/

    inputDirs.each { rootString ->
        def root = file(rootString)
        if (!root.exists() || !root.isDirectory()) error "Input directory not found: ${rootString}"
        root.listFiles().findAll { it.isDirectory() }.sort { it.name }.each { sampleDir ->
            def fastqs = sampleDir.listFiles().findAll { it.name.endsWith('.fastq.gz') }.sort { it.name }
            if (!fastqs) return
            def sid = sampleDir.name
            def dirReadTypes = [] as Set
            fastqs.each { fq ->
                def m = (fq.name =~ re)
                if (!m.matches()) error "Unexpected FASTQ filename: ${fq}"
                def fileSid = m[0][1]
                def sublib = m[0][2]
                def readType = m[0][3]
                dirReadTypes << readType
                if (fileSid != sid) error "Directory/sample ID mismatch: directory=${sid}, file=${fq.name}"
                if (bySample[sid].sublib && bySample[sid].sublib != sublib)
                    error "Sample ${sid} maps to multiple sublibraries: ${bySample[sid].sublib}, ${sublib}"
                bySample[sid].sublib = sublib
                bySample[sid].dirs << sampleDir.toString()
                bySample[sid].reads[readType] << fq.toString()
            }
            def requiredReadTypes = ['I1','I2','R1','R2'] as Set
            if (dirReadTypes != requiredReadTypes)
                error "Sample ${sid} delivery ${sampleDir} has read types ${dirReadTypes.sort()}; expected I1,I2,R1,R2"
        }
    }

    if (!bySample) error "No FASTQ samples discovered"

    def observedTopoff = bySample.findAll { sid, rec -> rec.dirs.size() > 1 }.keySet().sort()
    def expected = (params.expected_topoff_ids ?: []).collect { it.toString() }.sort()
    if (expected && observedTopoff != expected)
        error "Detected cross-delivery samples ${observedTopoff} differ from expected_topoff_ids ${expected}"

    log.info "Discovered ${bySample.size()} unique samples"
    log.info "Cross-delivery/top-off candidates (${observedTopoff.size()}): ${observedTopoff ?: 'none'}"

    return bySample.keySet().sort().collect { sid ->
        def rec = bySample[sid]
        ['I1','I2','R1','R2'].each { rt ->
            if (!rec.reads[rt]) error "Sample ${sid} has no ${rt} FASTQ"
        }
        tuple(
            sid,
            rec.sublib,
            rec.dirs.size(),
            rec.dirs.sort().join(';'),
            rec.dirs.size() > 1 ? 'CROSS_DELIVERY' : 'SINGLE_DELIVERY',
            rec.reads.I1.sort().collect { file(it, checkIfExists: true) },
            rec.reads.I2.sort().collect { file(it, checkIfExists: true) },
            rec.reads.R1.sort().collect { file(it, checkIfExists: true) },
            rec.reads.R2.sort().collect { file(it, checkIfExists: true) }
        )
    }
}

process WRITE_SAMPLE_MANIFEST {
    tag 'sample manifest'
    publishDir "${params.outdir}/manifests", mode: 'copy', overwrite: true

    input:
    val rows

    output:
    path 'sample_manifest.tsv', emit: manifest

    script:
    def rowArgs = rows.collect { r -> "'${r[0]}\t${r[1]}\t${r[2]}\t${r[3]}\t${r[4]}'" }.join(' ')
    """
    set -euo pipefail
    printf '%s\n' 'sample_id\tsublibrary\tn_deliveries\tdelivery_dirs\tmerge_type' ${rowArgs} > sample_manifest.tsv
    test "\$(awk -F '\t' 'NR>1{n++} END{print n+0}' sample_manifest.tsv)" -eq ${rows.size()}
    """
}

process MERGE_FASTQ {
    tag "${sample_id}:${sublib}"
    publishDir "${params.outdir}/fastq", mode: 'copy', overwrite: true
    publishDir "${params.outdir}/manifests/merge_records", mode: 'copy', pattern: '*.merge.tsv', overwrite: true

    input:
    tuple val(sample_id), val(sublib), val(n_deliveries), val(delivery_dirs), val(merge_type),
          path(i1s, name: 'I1/input??/*'), path(i2s, name: 'I2/input??/*'),
          path(r1s, name: 'R1/input??/*'), path(r2s, name: 'R2/input??/*')

    output:
    tuple val(sample_id), val(sublib), val(n_deliveries), val(merge_type),
          path("${sample_id}_${sublib}_I1.fastq.gz"),
          path("${sample_id}_${sublib}_I2.fastq.gz"),
          path("${sample_id}_${sublib}_R1.fastq.gz"),
          path("${sample_id}_${sublib}_R2.fastq.gz"),
          path("${sample_id}.merge.tsv"), emit: merged

    script:
    def mergeCmd = { files, rt ->
        def names = files.collect { it.toString() }.join(' ')
        "gzip -t ${names}\ncat ${names} > ${sample_id}_${sublib}_${rt}.fastq.gz\ngzip -t ${sample_id}_${sublib}_${rt}.fastq.gz"
    }
    def rec = [
        ['I1', i1s], ['I2', i2s], ['R1', r1s], ['R2', r2s]
    ].collect { rt, fs -> "${sample_id}\t${sublib}\t${merge_type}\t${rt}\t${fs.size()}\t${fs.collect{it.toString()}.join(';')}\t${sample_id}_${sublib}_${rt}.fastq.gz\tPASS" }.join('\n')

    """
    set -euo pipefail
    ${mergeCmd(i1s, 'I1')}
    ${mergeCmd(i2s, 'I2')}
    ${mergeCmd(r1s, 'R1')}
    ${mergeCmd(r2s, 'R2')}

    printf '%s\n' 'sample_id\tsublibrary\tmerge_type\tread_type\tn_input_fastqs\tinput_fastqs\toutput_fastq\tstatus' > ${sample_id}.merge.tsv
    printf '%s\n' '${rec}' >> ${sample_id}.merge.tsv
    """

    stub:
    """
    set -euo pipefail
    for rt in I1 I2 R1 R2; do
      printf 'stub\n' > ${sample_id}_${sublib}_\${rt}.fastq.gz
    done
    printf '%s\n' 'sample_id\tsublibrary\tmerge_type\tread_type\tn_input_fastqs\tinput_fastqs\toutput_fastq\tstatus' > ${sample_id}.merge.tsv
    printf '%s\n' \
      '${sample_id}\t${sublib}\t${merge_type}\tI1\t${i1s.size()}\tSTUB\t${sample_id}_${sublib}_I1.fastq.gz\tPASS' \
      '${sample_id}\t${sublib}\t${merge_type}\tI2\t${i2s.size()}\tSTUB\t${sample_id}_${sublib}_I2.fastq.gz\tPASS' \
      '${sample_id}\t${sublib}\t${merge_type}\tR1\t${r1s.size()}\tSTUB\t${sample_id}_${sublib}_R1.fastq.gz\tPASS' \
      '${sample_id}\t${sublib}\t${merge_type}\tR2\t${r2s.size()}\tSTUB\t${sample_id}_${sublib}_R2.fastq.gz\tPASS' >> ${sample_id}.merge.tsv
    """
}

process PREPARSE_QC {
    tag "QC:${sample_id}:${sublib}"
    publishDir "${params.outdir}/qc", mode: 'copy', overwrite: true

    input:
    tuple val(sample_id), val(sublib), val(n_deliveries), val(merge_type), path(i1), path(i2), path(r1), path(r2), path(merge_record)

    output:
    tuple val(sample_id), val(sublib), path(i1), path(i2), path(r1), path(r2), path("${sample_id}.qc.tsv"), emit: passed

    script:
    """
    set -euo pipefail
    for fq in ${i1} ${i2} ${r1} ${r2}; do
        test -s "\$fq"
    done
    awk -F '\t' '
      BEGIN {
        expected_header="sample_id\tsublibrary\tmerge_type\tread_type\tn_input_fastqs\tinput_fastqs\toutput_fastq\tstatus"
      }
      NR==1 {
        if (\$0 != expected_header) {
          print "ERROR: invalid merge-record header: " \$0 > "/dev/stderr"
          exit 1
        }
        next
      }
      {
        if (NF != 8) {
          print "ERROR: merge-record row " NR " has " NF " columns; expected 8: " \$0 > "/dev/stderr"
          exit 1
        }
        if (\$1 != "${sample_id}" || \$2 != "${sublib}" || \$3 != "${merge_type}") {
          print "ERROR: merge-record identity mismatch on row " NR ": " \$0 > "/dev/stderr"
          exit 1
        }
        if (\$4 !~ /^(I1|I2|R1|R2)\$/) {
          print "ERROR: unexpected read_type on row " NR ": " \$4 > "/dev/stderr"
          exit 1
        }
        if (seen[\$4]++) {
          print "ERROR: duplicate read_type in merge record: " \$4 > "/dev/stderr"
          exit 1
        }
        if (\$5 !~ /^[1-9][0-9]*\$/) {
          print "ERROR: invalid n_input_fastqs on row " NR ": " \$5 > "/dev/stderr"
          exit 1
        }
        if (\$8 != "PASS") {
          print "ERROR: merge-record status is not PASS on row " NR ": " \$8 > "/dev/stderr"
          exit 1
        }
        n++
      }
      END {
        if (n != 4) {
          print "ERROR: merge record has " n " data rows; expected 4" > "/dev/stderr"
          exit 1
        }
        if (!("I1" in seen) || !("I2" in seen) || !("R1" in seen) || !("R2" in seen)) {
          print "ERROR: merge record must contain exactly I1, I2, R1, and R2" > "/dev/stderr"
          exit 1
        }
      }
    ' ${merge_record}
    printf 'sample_id\tsublibrary\tmerge_type\tn_deliveries\tstatus\n%s\t%s\t%s\t%s\tPASS\n' \
      '${sample_id}' '${sublib}' '${merge_type}' '${n_deliveries}' > ${sample_id}.qc.tsv
    """

    stub:
    """
    printf 'sample_id\tsublibrary\tmerge_type\tn_deliveries\tstatus\n%s\t%s\t%s\t%s\tPASS\n' \
      '${sample_id}' '${sublib}' '${merge_type}' '${n_deliveries}' > ${sample_id}.qc.tsv
    """
}

process MKREF {
    label 'splitpipe'
    tag "mkref:${params.genome_name}"
    // Publish the directory itself as <outdir>/reference, not reference/reference.
    publishDir "${params.outdir}", mode: 'copy', pattern: 'reference', overwrite: true

    input:
    path fasta
    path genes

    output:
    path 'reference', emit: reference

    script:
    """
    set -euo pipefail
    split-pipe --mode mkref \
      --genome_name '${params.genome_name}' \
      --fasta '${fasta}' \
      --genes '${genes}' \
      --output_dir reference \
      --nthreads ${task.cpus}
    test -d reference
    test -n "\$(find reference -mindepth 1 -print -quit)"
    """

    stub:
    """
    set -euo pipefail
    mkdir -p reference
    printf 'stub\n' > reference/STUB_SUCCESS.txt
    """
}

process SPLITPIPE_ALL {
    label 'splitpipe'
    tag "parse:${sample_id}:${sublib}"
    publishDir "${params.outdir}/parsed_count", mode: 'copy', overwrite: true

    input:
    tuple val(sample_id), val(sublib), path(i1), path(i2), path(r1), path(r2), path(qc)
    path genome
    path loading_table

    output:
    tuple val(sample_id), val(sublib), path("${sample_id}_${sublib}"), emit: parsed

    script:
    """
    set -euo pipefail
    # All four merged FASTQs are staged into this task. split-pipe is invoked with R1,
    # matching the tested Bash workflow; companion reads remain available in the same directory.
    split-pipe \
      -m all \
      -c '${params.chemistry}' \
      -k '${params.kit}' \
      -g '${genome}' \
      -f '${r1}' \
      -o '${sample_id}_${sublib}' \
      --samp_sltab '${loading_table}' \
      --nthreads ${task.cpus}
    # Fail in this process, rather than downstream, if split-pipe exits 0 without
    # producing the core completion artifacts observed in validated runs.
    test -s '${sample_id}_${sublib}/split-pipe_v1_9_0.log'
    test -s '${sample_id}_${sublib}/agg_sample_summary.csv'
    test -d '${sample_id}_${sublib}/process'
    """

    stub:
    """
    mkdir -p ${sample_id}_${sublib}
    printf 'stub\n' > ${sample_id}_${sublib}/STUB_SUCCESS.txt
    """
}

process VALIDATE_PARSE {
    tag "validate:${sample_id}:${sublib}"

    input:
    tuple val(sample_id), val(sublib), path(parsed_dir)

    output:
    tuple val(sample_id), val(sublib), path(parsed_dir), emit: validated

    script:
    """
    set -euo pipefail
    # Nextflow stages directory inputs as symlinks. Validate named completion
    # artifacts through the symlink rather than using find on the symlink itself.
    test -d '${parsed_dir}'
    test -s '${parsed_dir}/split-pipe_v1_9_0.log'
    test -s '${parsed_dir}/agg_sample_summary.csv'
    test -d '${parsed_dir}/process'
    """

    // During -stub-run, validate only the staged directory contract.
    // The real run above still requires split-pipe output to be non-empty.
    stub:
    """
    set -euo pipefail
    test -d '${parsed_dir}'
    """
}

process COMBINE_SUBLIBRARIES {
    label 'splitpipe'
    tag 'combine sublibraries'
    // Keep the final Parse result at <outdir>/combined and the generated list
    // with the other manifests; avoid <outdir>/combined/combined nesting.
    publishDir "${params.outdir}", mode: 'copy', pattern: 'combined', overwrite: true
    publishDir "${params.outdir}/manifests", mode: 'copy', pattern: 'sublibs_list.txt', overwrite: true

    input:
    path parsed_dirs

    output:
    path 'combined', emit: combined
    path 'sublibs_list.txt', emit: sublib_list

    script:
    // A path input containing one item is exposed by Nextflow as a single Path,
    // whereas multiple collected items are exposed as a collection. Never call
    // parsed_dirs.size() directly: for a single Path that is the filesystem size
    // (commonly 4096 bytes for a directory), not the number of sublibraries.
    // Normalize both cases to a List<Path> first.
    def parsedDirList = (parsed_dirs instanceof Collection) ? parsed_dirs.toList() : [parsed_dirs]
    def dirNames = parsedDirList.collect { it.getName() }.sort()
    def dirArgs = dirNames.collect { "'${it}'" }.join(' ')
    def expectedCount = dirNames.size()
    """
    set -euo pipefail
    printf '%s\n' ${dirArgs} > sublibs_list.txt

    actual_count=\$(awk 'NF{n++} END{print n+0}' sublibs_list.txt)
    unique_count=\$(sort -u sublibs_list.txt | awk 'NF{n++} END{print n+0}')
    test "\$actual_count" -eq ${expectedCount}
    test "\$unique_count" -eq ${expectedCount}
    test "\$actual_count" -gt 0

    while IFS= read -r d; do
        test -n "\$d"
        test -d "\$d"
        test -s "\$d/split-pipe_v1_9_0.log"
        test -s "\$d/agg_sample_summary.csv"
        test -d "\$d/process"
    done < sublibs_list.txt

    split-pipe --mode comb --sublib_list sublibs_list.txt --output_dir combined --nthreads ${task.cpus}

    test -d combined
    test -s combined/agg_sample_summary.csv
    test -d combined/all-sample/DGE_filtered
    test -s combined/all-sample/DGE_filtered/cell_metadata.csv
    test -s combined/all-sample/DGE_filtered/all_genes.csv
    """

    stub:
    def stubParsedDirList = (parsed_dirs instanceof Collection) ? parsed_dirs.toList() : [parsed_dirs]
    def stubDirNames = stubParsedDirList.collect { it.getName() }.sort()
    def stubDirArgs = stubDirNames.collect { "'${it}'" }.join(' ')
    def stubExpectedCount = stubDirNames.size()
    """
    set -euo pipefail
    printf '%s\n' ${stubDirArgs} > sublibs_list.txt
    test "\$(awk 'NF{n++} END{print n+0}' sublibs_list.txt)" -eq ${stubExpectedCount}
    test "\$(sort -u sublibs_list.txt | awk 'NF{n++} END{print n+0}')" -eq ${stubExpectedCount}
    mkdir -p combined/all-sample/DGE_filtered
    printf 'stub\n' > combined/STUB_SUCCESS.txt
    printf 'sample\n' > combined/agg_sample_summary.csv
    printf 'cell\n' > combined/all-sample/DGE_filtered/cell_metadata.csv
    printf 'gene\n' > combined/all-sample/DGE_filtered/all_genes.csv
    """
}

workflow {
    if (!params.sample_loading_table) error "params.sample_loading_table is required"
    if (!params.build_reference && !params.genome) error "Set params.genome or params.build_reference=true"
    if (params.build_reference && (!params.fasta || !params.genes || !params.genome_name))
        error "build_reference=true requires params.fasta, params.genes, and params.genome_name"

    def rows = discoverSamples(params.input_dirs)
    WRITE_SAMPLE_MANIFEST(Channel.value(rows))

    sample_ch = Channel.fromList(rows)
    MERGE_FASTQ(sample_ch)
    PREPARSE_QC(MERGE_FASTQ.out.merged)

    def loadingPath = params.sample_loading_table.toString().startsWith('/') ? params.sample_loading_table : "${projectDir}/${params.sample_loading_table}"
    loading_ch = Channel.value(file(loadingPath, checkIfExists: true))

    if (params.build_reference) {
        fasta_ch = Channel.value(file(params.fasta, checkIfExists: true))
        genes_ch = Channel.value(file(params.genes, checkIfExists: true))
        MKREF(fasta_ch, genes_ch)
        genome_ch = MKREF.out.reference
    } else {
        genome_ch = Channel.value(file(params.genome, checkIfExists: true))
    }

    // collect()+flatMap() creates a GLOBAL QC BARRIER: no Parse task starts until
    // every sample has completed PREPARSE_QC successfully.
    // IMPORTANT: collect() flattens tuple/list items by default. That would turn
    // [sample_id, sublib, I1, I2, R1, R2, qc] tuples into scalar channel items,
    // breaking the SPLITPIPE_ALL tuple contract. Preserve tuple boundaries while
    // still creating a global QC barrier, then re-emit one complete tuple at a time.
    parse_ready_ch = PREPARSE_QC.out.passed.collect(flat: false).flatMap { batch -> batch }
    SPLITPIPE_ALL(parse_ready_ch, genome_ch, loading_ch)
    VALIDATE_PARSE(SPLITPIPE_ALL.out.parsed)

    // split-pipe combine mode requires at least two sublibraries. The number of
    // discovered rows is known before execution and maps 1:1 to Parse tasks.
    // For a one-sublibrary smoke/project run, the validated SPLITPIPE_ALL output
    // is already the final result and is published under <outdir>/parsed_count.
    // For two or more sublibraries, preserve the global validation barrier and
    // combine all validated Parse directories.
    if (rows.size() >= 2) {
        parsed_dirs_ch = VALIDATE_PARSE.out.validated.map { sid, sublib, d -> d }.collect()
        COMBINE_SUBLIBRARIES(parsed_dirs_ch)
    } else {
        log.info "Single-sublibrary run detected; skipping COMBINE_SUBLIBRARIES because split-pipe combine mode requires >= 2 sublibraries. Final Parse output is published under ${params.outdir}/parsed_count."
    }
}
