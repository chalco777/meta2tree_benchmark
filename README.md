

# Benchmarking of Meta2tree

In this repository you can find the scripts and results of the benchmarking of meta2tree against other taxonomic profiling tools in 2 human gut microbiome samples. The objective is to evaluate the rate of species recovery.

## Software installation

To download all the necessary softwares for this analysis, please click [here](scripts/Taxo_software_install.md)

## Samples 

Original samples. Copied to `r2t_meta/data`

```text
/stornext/snfs190/next-gen/ONT/PromethION/PCA100052_2025-06-25_Run1/CMMR-GCIDP3-p1825-CH-41/20250625_1200_1G_PBE42281_8ddbf2ee/fastq_new/CH41_control.fastq
/stornext/snfs190/next-gen/ONT/PromethION/PCA100052_2025-06-25_Run1/CMMR-GCIDP3-p1825-PCO-1271/20250625_1200_1H_PBE42052_fcb084c9/fastq_new/PCO1271_control.fastq
```

Download complete human genome T2T-CHM13v2.0 for filtering 
```bash
datasets download genome accession GCA_009914755.4 --include ge
nome --assembly-source genbank
```

Filtering of the human reads was done with the following script `scripts/filter_human.slurm`
```bash
sbatch scripts/filter_human.slurm
```

Also, the average length of the mapped and unmapped reads can be obtain with
```bash
sbatch scripts/avg_readlen.sh
```
However take into acount that the average count for secondary/supplementary reads will be equal to that of supplementary reads, as secundary reads have in their seq field an "*", which this script excludes. If you want to check for that, then do
```bash
srun samtools view -f 0x100 CH41_control_vs_human.bam \
| head -n 100000 \
| awk '{n++; if($10=="*"||$10=="") m++} END{print n, m}'
```
If n equals m, then all the secondary reads have an "*" in their seq field and won't be considered by `scripts/avg_readlen.sh`


## Runing Metaphlan+Sylph

Antes de correr nuestro fastq, hacemos un pequeño submuestreo, para asegurarnos que Metaphlan y Sylph funcionarán correctamente. Para asegurar un buen resultado, elegimos reads con un minimo de calidad (QScore 10) y longitud (1000). Of course the following command assumes  the 10% of your fastq reads is more than 100 000

cat CH41_control.fastq | seqkit sample -p 0.1 | seqkit seq --min-len 1000 --min-qual 10 | seqkit head -n 100000 -o CH41_control_test.fastq

When running Metaphlan4 I got the following warning repeteadly, and no species was detected (UNKNOWN 100%)

```text
Thu Aug  7 08:49:46 2025: [Warning] Small minimap index found at: /stornext/snfs170/next-gen/scratch/adrian/databases/metaphlan/mpa_vJan25_CHOCOPhlAnSGB_202503_xasm20_B3_O3_12.mmi, please check and remove if needed
Thu Aug  7 09:07:43 2025: [Warning] Warning: No species were detected.

```
As it turned out, it was a problem of the limited memory when creating hte minimap2 index, because I had assigned a maximum of 16G to the SLURM job. This command creates the minimap index, and, take into account requires significantly more memory

```bash
salloc --partition=medium --cpus-per-task=8 --mem=100G
minimap2 -x asm20 -B 3 -O 3,12 -d mpa_vJan
25_CHOCOPhlAnSGB_202503_xasm20_B3_O3_12.mmi mpa_vJan25_CHOCOPhlAnSGB_202503.fna
```
Then, I ran successfully metaphlan and sylph on the human gut microbiome samples

```bash
sbatch sylph.slurm
sbatch metaphlan.slurm
```
Now let's combine metaphlan results across samples with their handy script
```bash
cd results/metaphlan
merge_metaphlan_tables.py *.metaphlan.tsv > merged_abundance_metaphlan.txt
```
subsection
For the sylph.slurm script the helper sylhp tool `sylph-tax` should be present in the PATH, to incorporate the taxonomy information to the sylph abundance profile and generate the files ending in `.sylphmpa`
end of subsection

## Running Kraken2

For running Bracken on our readset we'll need to define the read length parameter. That is usually done in short reads by setting it (it is recommended) to the [minimun] (https://github.com/jenniferlu717/Bracken/issues/201?utm) read length. However, specific analysis for the effect of read length in Nanopore reads, which are highly variable in size, haven't been done, so pipelines as [taxprofiler] (https://github.com/nf-core/taxprofiler/pull/181) do not run Bracken on them. If you are more interested in latest updates on that, this paper from  [Šikić et al.] (https://bmcbioinformatics.biomedcentral.com/articles/10.1186/s12859-024-05634-8) states that Bracken length-aware correction significantly helps for PacBio reads, which have less size variability than Nanopore reads. However the results for Nanopore reads showed that Bracken actually didn't help. Indeed, for the ONT-Zymo Mock Community, Kraken2’s genome-count error was 18.9 %, while Bracken increased it to 27.1 %. Šikić et al. settled the read length parameter to the average read length of their samples. You can see the values they used in their github [repository] (https://github.com/lbcb-sci/MetagenomicsBenchmark/blob/master/all_commands.txt)

If you would like to use bracken, first you should build its database separately for every sample, specifying the read length parameter `-l`, like this:

```bash
bracken-build -d . -t 24 -k -35 -l 1000
```

Howver for our case, as we only want the basic taxonomic detection for the benchmark of read2tree, we won't need the specific higher-level abundances that Bracken provides.

```SECCION how does kraken works?
Kraken classifies each read by extracting its k-mers and, based on the combined prediction of all its k-mers, assigns the read to the most specific taxon. So it gives you the number of reads classified per taxon. However, if genomes share many sequences, Kraken will assign those reads to a higher taxonomic level and won’t give you species-level resolution. What Bracken does, using a Bayesian model, is redistribute those ambiguous reads back to their original species. In that way it gives you more specific abundances.
```

So after commenting the Bracken section, I executed Kraken2 on the PulsPF database with
```bash
sbatch kraken2_bracken.slurm

```

## Running meta2tree

First, a small subset of bacteria species, the clade o_enterobacterales, was downlaoded, using a minimum fraction of covered species of 0.8 and 1000 gene markers. Also, reads were downsampled to a test set of 100kb using

```bash
cat CH41_control_unmapped.fastq | seqkit sample -p 0.1 | seqkit seq --min-len 1000 --min-qual 10 | seqkit head -n 100000 -o CH41_control_test.fastq
```
The tree was generated running iqtree with

```bash
sbatch r2t_meta_test.slurm
cd r2t_test #output r2t dir
iqtree -T 16 -s concat_*_aa.phy  -bb 1000 
```

However no consensus was generated for any species in the reference, so I tried again with a bigger subsample and selecting just 4 species from OMA to build the reference. These 4 species were chosen because of their high relative abundance based on Kraken2 results. Also, added the python profiling tools line_profiler and py-spy to the script to see the progress and spot any possible slow step that could affect performance.

```bash

cat PCO1271_control_unmapped.fastq | seqkit sample -p 0.1 | seqkit seq --min-len 1000 --min-qual 10 | seqkit head -n 200000 -o PCO1271_control_test2.fastq
sbatch r2t_meta.slurm

```
