

## Samples 

Original samples. Copied to /stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/data
`/stornext/snfs190/next-gen/ONT/PromethION/PCA100052_2025-06-25_Run1/CMMR-GCIDP3-p1825-CH-41/20250625_1200_1G_PBE42281_8ddbf2ee/fastq_new/CH41_control.unaligned.bam`
`/stornext/snfs190/next-gen/ONT/PromethION/PCA100052_2025-06-25_Run1/CMMR-GCIDP3-p1825-PCO-1271/20250625_1200_1H_PBE42052_fcb084c9/fastq_new/PCO1271_control.unaligned.bam`

## Installing software

conda create -y -n metaphlan -c conda-forge -c bioconda metaphlan bowtie2
metaphlan --install --db_dir "$PWD/metaphlan"


### Get las kraken2 version. In conda the last available is 2.1.3
conda create -y -n kraken2 -c conda-forge perl wget rsync tar coreutils
export K2_PREFIX=/stornext/snfs170/next-gen/scratch/adrian/software/kraken2-2.1.6
mkdir -p "$K2_PREFIX" /stornext/snfs170/next-gen/scratch/adrian/software/src
cd /stornext/snfs170/next-gen/scratch/adrian/software/src
git clone --branch v2.1.6 --depth 1 https://github.com/DerrickWood/kraken2.git kraken2-2.1.6-src
cd kraken2-2.1.6-src
./install_kraken2.sh "$K2_PREFIX"

kraken2-build --standard --db 


conda create -y -n bracken -c bioconda -c conda-forge bracken=3.1

conda create -y -n sylph -c bioconda sylph
wget http://faust.compbio.cs.cmu.edu/sylph-stuff/gtdb-r226-c200-dbv1.syldb


## Installing long QC software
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


Antes de correr nuestro fastq, hacemos un pequeño submuestreo, para asegurarnos que Metaphlan y Sylph funcionarán correctamente. Para asegurar un buen resultado, elegimos reads con un minimo de calidad (QScore 10) y longitud (1000). Of course the following command assumes  the 10% of your fastq reads is more than 100 000

cat CH41_control.fastq | seqkit sample -p 0.1 | seqkit seq --min-len 1000 --min-qual 10 | seqkit head -n 100000 -o CH41_control_test.fastq