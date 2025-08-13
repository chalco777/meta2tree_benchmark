#!/bin/bash
#SBATCH --job-name=k2_bracken
#SBATCH --partition=medium
#SBATCH --cpus-per-task=24
#SBATCH --account=proj-gm0001
#SBATCH --mem=174G
#SBATCH --output=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/results/kraken2_bracken/%x_%A_%a.out
#SBATCH --array=0-1


# ---- Paths ----
DATA_DIR=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/results/human_filtering/unmapped_fastq
OUT_DIR=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/results/kraken2_bracken
DB_DIR=/stornext/snfs170/next-gen/scratch/adrian/databases/kraken2_pluspf_20250714
KRAKEN_ENV=/stornext/snfs170/next-gen/scratch/adrian/conda_envs/kraken2   # or .../kraken2_bracken if you made one
BRACKEN_ENV=/stornext/snfs170/next-gen/scratch/adrian/conda_envs/bracken
TIMECMD=/stornext/snfs170/next-gen/scratch/adrian/local/bin/time
METRICFILE="${OUT_DIR}/k2_br_${SLURM_JOB_ID}_${SLURM_ARRAY_TASK_ID}.metrics"

mkdir -p "${OUT_DIR}"

# ---- Samples ----
SAMPLES=(CH41_control_unmapped PCO1271_control_unmapped)
SAMPLE="${SAMPLES[$SLURM_ARRAY_TASK_ID]}"

READ="${DATA_DIR}/${SAMPLE}.fastq"
[[ -f "$READ" ]] || { echo "Input not found for $SAMPLE"; exit 2; }

# ---- Env ----
eval "$(conda shell.bash hook)"
conda activate "$KRAKEN_ENV"


# ---- Run Kraken2 ----
echo "[INFO] Kraken2 on ${SAMPLE}"
"${TIMECMD}" -v kraken2 \
  --db "$DB_DIR" \
  --threads "$SLURM_CPUS_PER_TASK" \
  --report "${OUT_DIR}/${SAMPLE}_kraken_report.tsv" \
  --output "${OUT_DIR}/${SAMPLE}_kraken_classification.tsv" \
  $READ \
  2>>"${METRICFILE}"

# ---- Run Bracken (species level) ----
# For Kraken2 default DBs, k=35 is typical; adjust KMER_LEN if your DB was built differently.
# : "${KMER_LEN:=35}"
# conda deactivate
# conda activate "$BRACKEN_ENV"

# echo "[INFO] Bracken on ${SAMPLE}"
# "${TIMECMD}" -v bracken \
#   -d "$DB_DIR" \
#   -i "${OUT_DIR}/${SAMPLE}_kraken_report.tsv" \
#   -o "${OUT_DIR}/${SAMPLE}_bracken.tsv" \
#   -w "${OUT_DIR}/${SAMPLE}_outreport_bracken.tsv" \
#   -r 1000 \
#   -l S \
#   -t "$SLURM_CPUS_PER_TASK" \
#   2>>"${METRICFILE}"
#echo "[OK] Kraken2+Bracken done: ${OUT_DIR}/${SAMPLE}.bracken.S.tsv"

echo "[OK] Kraken2 done"
sleep 30
sacct -j "${SLURM_JOB_ID}" \
      --format=JobIDRaw,JobName,State,ExitCode,Elapsed,TotalCPU,CPUTime,MaxRSS,MaxVMSize,AveRSS,AveCPU \
      >> "${METRICFILE}"