#!/bin/bash
#SBATCH --job-name=metaphlan
#SBATCH --account=proj-gm0001
#SBATCH --partition=medium
#SBATCH --cpus-per-task=16
#SBATCH --mem=128G
#SBATCH --output=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/scripts/meta_%A_%a.out
#SBATCH --mail-type=END,FAIL
#SBATCH --mail-user=adrianalexandro777@gmail.com
#SBATCH --array=0-1


# ---- Paths ----
DATA_DIR=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/results/human_filtering/unmapped_fastq
OUT_DIR=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/results/metaphlan

mkdir -p "${OUT_DIR}"
DB_DIR=/stornext/snfs170/next-gen/scratch/adrian/databases/metaphlan
MPA_INDEX=mpa_vJan25_CHOCOPhlAnSGB_202503  # <-- change if you installed another index tag
METAPHLAN_ENV=/stornext/snfs170/next-gen/scratch/adrian/conda_envs/metaphlan
TIMECMD=/stornext/snfs170/next-gen/scratch/adrian/local/bin/time
METRICFILE="${OUT_DIR}/metaphlan_${SLURM_JOB_ID}_${SLURM_ARRAY_TASK_ID}.metrics"


# ---- Samples (single-end) ----
#SAMPLES=(CH41_control)
SAMPLES=(CH41_control_unmapped PCO1271_control_unmapped)

SAMPLE="${SAMPLES[$SLURM_ARRAY_TASK_ID]}"

# Prefer .fastq.gz if present, else .fastq
#READ="${DATA_DIR}/${SAMPLE}.fastq"
READ="${DATA_DIR}/${SAMPLE}.fastq"
[[ -f "$READ" ]] || { echo "Input not found for $SAMPLE"; exit 2; }

# ---- Env ----
eval "$(conda shell.bash hook)"
conda activate "$METAPHLAN_ENV"

# ---- Run ----
echo "[INFO] Running MetaPhlAn on ${SAMPLE}"
"${TIMECMD}" -v metaphlan "$READ" \
  --force \
  --input_type fastq \
  --db_dir "$DB_DIR" \
  --long_reads \
  --nproc "$SLURM_CPUS_PER_TASK" \
  --mapout "${OUT_DIR}/${SAMPLE}_map" \
  -s "${OUT_DIR}/${SAMPLE}.mm2.sam" \
  -o "${OUT_DIR}/${SAMPLE}.metaphlan.tsv" \
  2>>"${METRICFILE}"

echo "[OK] MetaPhlAn done: ${OUT_DIR}/${SAMPLE}.metaphlan.tsv"
# ---------- MÉTRICAS SLURM (post-job) ----------
sleep 30
sacct -j "${SLURM_JOB_ID}" \
      --format=JobIDRaw,JobName,State,ExitCode,Elapsed,TotalCPU,CPUTime,MaxRSS,MaxVMSize,AveRSS,AveCPU \
      >> "${METRICFILE}"

