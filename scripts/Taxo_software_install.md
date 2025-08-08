
# Fast Install of QC and taxonomic profiling softwares used in this repo 

Here I quickly review a series of commands for fast and safe software installing

## Taxonomic Profiling tools

### Get Metaphlan 4.2.2 and its database

```bash
conda create -y -n metaphlan -c conda-forge -c bioconda metaphlan bowtie2
metaphlan --install --db_dir "$PWD/metaphlan"
```

Metaphlan's database already includes protozoa: microbioal eukaryotes

### Get Kraken2 and Bracken.

In conda the last version of Kraken2 available for linux64 is 2.1.3. So we will better clone its repo

```bash
conda create -y -n kraken2 -c conda-forge perl wget rsync tar coreutils
export K2_PREFIX=/stornext/snfs170/next-gen/scratch/adrian/software/kraken2-2.1.6
mkdir -p "$K2_PREFIX" /stornext/snfs170/next-gen/scratch/adrian/software/src
cd /stornext/snfs170/next-gen/scratch/adrian/software/src
git clone --branch v2.1.6 --depth 1 https://github.com/DerrickWood/kraken2.git kraken2-2.1.6-src
cd kraken2-2.1.6-src
./install_kraken2.sh "$K2_PREFIX"
```

And then install and build in a single command the last standard version

```bash
kraken2-build --standard --db "$YOUR_DB_FOLDER_PATH"
```
Adding protozoa
```bash
kraken2-build --download-library protozoa --db "$YOUR_DB_FOLDER_PATH" --threads 24
kraken2-build --download-library fungi --db "$YOUR_DB_FOLDER_PATH" --threads 24
kraken2-build --build --db "$DB" --threads 24
```

Now, the last version of bracken is available on conda, which makes things easier

```bash
conda create -y -n bracken -c bioconda -c conda-forge bracken=3.1
```

### Get Sylph
```bash
conda create -y -n sylph -c bioconda sylph
cd $SYLPH_DB_DIR
wget http://faust.compbio.cs.cmu.edu/sylph-stuff/gtdb-r226-c200-dbv1.syldb

##Lets get fungi
wget http://faust.compbio.cs.cmu.edu/sylph-stuff/fungi-refseq-2024-07-25-c200-v0.3.syldb
##and the  Unified Human Gut Virome (UHGV) catalog
wget http://faust.compbio.cs.cmu.edu/sylph-stuff/uhgv_c200_dbv1.syldb 
## And the igmv viruses
wget http://faust.compbio.cs.cmu.edu/sylph-stuff/imgvr_c200_v0.3.0.syldb
# Better isntead of just GTDB, use GlobDB - massive prokaryotic catalogue encompassing many other genome sets (twice the size of GTDB). This is a larger download so better back it up with nohup and &
nohup wget 'https://fileshare.lisc.univie.ac.at/globdb/globdb_r226/taxonomic_profiling/globdb_r226_sylph_c200.syldb' > wget_globdb_r226.log 2>&1 & 

# (Optional) Also grab TARA eukaryotic MAGs/SAGs (broad protist coverage, mostly marine)
wget http://faust.compbio.cs.cmu.edu/sylph-stuff/tara-eukmags-c200-v0.3.syldb
```

Create custom database for Cryptosporidium
salloc --partition=medium --cpus-per-task=24 --mem=100G --job-name=kr_proto
conda activate ncbi-datasets
for TX in Cryptosporidium Giardia Plasmodium Toxoplasma Trypanosoma Leishmania Trichomonas; do
  datasets download genome taxon "$TX" \
    --assembly-source refseq \
    --annotated \
    --assembly-level complete,chromosome,scaffold \
    --include genome \
    --filename ${TX}.zip
  unzip -o ${TX}.zip -d ${TX}
done

 List all FASTA files (Sylph accepts .fna.gz / .fa.gz / .fa)
find . -type f -regex '.*\.\(fna\|fa\)\(\.gz\)?$' > protozoa_fna_list.txt
#Build Sylph database
sylph sketch -l protozoa_fna_list.txt -o protozoa-c200.syldb -t 32


# Using read sketches from A)
sylph profile imgvr_c200_v0.3.0.syldb \
             fungi-refseq-2024-07-25-c200-v0.3.syldb \
             protozoa-c200.syldb \
             sylsp/*.sylsp -t 32 -o sylph_raw.tsv

Also, let's download sylph's tool for adding taxnonomic information to our samples
```bash
conda install -c bioconda sylph-tax
```
Well, I had to download the binary
```bash
git clone https://github.com/bluenote-1577/sylph-tax
cd sylph-tax
pip install .
```
Next, we download the taxonomy files for sylph databases

```bash
# Already includes the complete taxon annotations for the global DB
sylph-tax download --download-to sylph-tax/

```


# 2) Annotate: pass the “identifiers” for the DBs you used,
#    plus your *custom* taxonomy file for the protozoa DB (see below).
sylph-tax taxprof sylph_raw.tsv \
  -t IMGVR_4.1 FungiRefSeq-2024-07-25 \
  taxonomy.tsv \
  -o taxprof_

# 3) Merge multiple samples if you produced >1 .sylphmpa
sylph-tax merge taxprof_*.sylphmpa --column relative_abundance -o merged_abundance.tsv


## Meta2tree

```bash

**Read2Tree**

```bash
## Create conda env
conda create -n r2t_meta python=3.10.8 -y 
conda activate r2t_meta

## Get required python packages
conda install -c conda-forge biopython numpy Cython ete3 lxml tqdm scipy pyparsing requests natsort pyyaml filelock -y
conda install -c bioconda dendropy pysam -y
conda config --set channel_priority strict
conda config --remove-key channels 2>/dev/null || true
conda config --add channels conda-forge
conda config --add channels bioconda
conda config --add channels defaults
conda install -n r2t_meta -c conda-forge -c bioconda "pysam>=0.22" dendropy libdeflate
#that fixed the issue with the libdefalte and pysam libraries
## Install required softwares
conda install -c bioconda mafft iqtree minimap2 samtools -y

## Clone minimap2 branch of read2tree
git clone --branch metagenomics https://github.com/DessimozLab/read2tree.git 
cd read2tree 
python setup.py install
## read2tree will be placed in the default bin folder of your Conda installation
```bash

```


## Installing long QC software

Here in a series of commands we install the last available versions of seqkit, nanoplot, filtlong, porechop_abi, nanostat and seqtk

```bash
conda create -y -n seqkit -c bioconda seqkit=2.10.0
conda create -y -n nanoplot python=3.11 pip
conda activate nanoplot
pip install nanoplot

conda create -y -n filtlong -c bioconda filtlong
conda create -y -n porechop_abi -c bioconda porechop_abi
git clone https://github.com/lh3/seqtk.git
cd seqtk
make -j"$(nproc)"
ln -s /download/path/seqtk/seqtk \
      /local/bin/seqtk

conda install -y -c bioconda -c conda-forge nanostat # On nanoplot env
```bash
conda create -y -n ncbi-datasets -c conda-forge ncbi-datasets-cli
```


