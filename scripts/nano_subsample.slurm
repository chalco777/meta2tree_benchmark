#!/bin/bash
#SBATCH --job-name=lr_nanoplot_sub
#SBATCH --partition=medium
#SBATCH --cpus-per-task=16
#SBATCH --mem=48G
#SBATCH --output=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/scripts/nanoplot_sub_%j.out
#SBATCH --error=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/scripts/nanoplot_sub_%j.err
#SBATCH --account=proj-gm0001


DATADIR="/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/data"
RESULTS="/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/results"

OUTDIR="${RESULTS}/nanoplot_sub_max20k"
SUBN=500000   # reads to sample
p=0.1         
SEED=42

mkdir -p "$OUTDIR"/subs

source ~/.bashrc
# sample with SeqKit
conda activate /stornext/snfs170/next-gen/scratch/adrian/conda_envs/seqkit

FILES=("$DATADIR"/*.fastq)
[[ ${#FILES[@]} -gt 0 ]] || { echo "No FASTQ files found in $DATADIR"; exit 1; }

for f in "${FILES[@]}"; do
  base=$(basename "$f")
  sample="${base%.fastq}"
  out="${OUTDIR}/subs/${sample}.sub${SUBN}.fastq"
  echo "Here1"
  seqkit sample -p "$p" -s "$SEED" "$f" | seqkit head -n "$SUBN" -o $out
done
conda deactivate
echo "Here2"

# plot with NanoPlot
conda activate /stornext/snfs170/next-gen/scratch/adrian/conda_envs/nanoplot
for subf in "$OUTDIR"/subs/*.fastq; do
  sample=$(basename "$subf" .fastq)
  od="${OUTDIR}/${sample}"
  mkdir -p "$od"
  echo "[INFO] NanoPlot para $sample"
  NanoPlot --threads "$SLURM_CPUS_PER_TASK" --N50 \
           --fastq "$subf" \
           --outdir "$od" \
           --maxlength 20000
done


conda deactivate

echo "Done. See plots in: $OUTDIR"
