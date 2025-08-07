#!/bin/bash
#SBATCH --job-name=qc_stats
#SBATCH --partition=medium
#SBATCH --cpus-per-task=16
#SBATCH --output=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/scripts/qc_stats_%j.out
#SBATCH --error=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/scripts/qc_stats_%j.err
#SBATCH --mem=32G
#SBATCH --account=proj-gm0001


DATADIR="/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/data"
RESULTS="/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/results"

OUTDIR="${RESULTS}/qc_stats"
mkdir -p "$OUTDIR" "$OUTDIR/nanostat"

# ---- SeqKit stats (aggregated TSV) ----
source ~/.bashrc
conda activate /stornext/snfs170/next-gen/scratch/adrian/conda_envs/seqkit

# Find fastq() files
FILES=("$DATADIR"/*.fastq)
[[ ${#FILES[@]} -gt 0 ]] || { echo "No FASTQ files found in $DATADIR"; exit 1; }

seqkit stats -a -j "$SLURM_CPUS_PER_TASK" "${FILES[@]}" > "$OUTDIR/seqkit_stats.tsv"

conda deactivate

# ---- NanoStat (per-file text QC) ----
conda activate /stornext/snfs170/next-gen/scratch/adrian/conda_envs/nanoplot
## This is for running NanoStat on each whole FASTQ file
for f in "${FILES[@]}"; do
  base=$(basename "$f")
  sample="${base%.fastq}"
  NanoStat --fastq "$f" --threads "$SLURM_CPUS_PER_TASK" \
           --outdir "$OUTDIR/nanostat/${sample}"\
           --name "nanostat_${sample}.txt"
done

conda deactivate
echo "Done. See: $OUTDIR/seqkit_stats.tsv and $OUTDIR/nanostat/*"
