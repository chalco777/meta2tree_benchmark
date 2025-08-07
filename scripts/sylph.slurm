#!/bin/bash
#SBATCH --job-name=sylph
#SBATCH --account=proj-gm0001
#SBATCH --partition=medium
#SBATCH --cpus-per-task=16
#SBATCH --mem=64G
#SBATCH --output=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/scripts/sylph_%A.out
#SBATCH --mail-type=END,FAIL
#SBATCH --mail-user=adrianalexandro777@gmail.com
#SBATCH --array=0-1


# ---- Paths ----
DATA_DIR=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/data
OUT_DIR=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/results/sylph
mkdir -p "${OUT_DIR}"

SYLPH_DB=/stornext/snfs170/next-gen/scratch/adrian/databases/sylph/gtdb-r226-c200-dbv1.syldb
SYLPH_ENV=/stornext/snfs170/next-gen/scratch/adrian/conda_envs/sylph
TIMECMD=/stornext/snfs170/next-gen/scratch/adrian/local/bin/time
METRICFILE="${OUT_DIR}/sylph_${SLURM_JOB_ID}_${SLURM_ARRAY_TASK_ID}.metrics"


# ---- Samples ----
#SAMPLES=(CH41_control)
SAMPLES=(CH41_control PCO1271_control)

SAMPLE="${SAMPLES[$SLURM_ARRAY_TASK_ID]}"

READ="${DATA_DIR}/${SAMPLE}.fastq"
[[ -f "$READ" ]] || { echo "Input not found for $SAMPLE"; exit 2; }

# ---- Env ----
eval "$(conda shell.bash hook)"
conda activate "$SYLPH_ENV"

# ---- Run (single-end mode: -U) ----
echo "[INFO] Sylph on ${SAMPLE}"
"${TIMECMD}" -v sylph profile "$SYLPH_DB" \
  -r "$READ" \
  -t "$SLURM_CPUS_PER_TASK" \
  -o "${OUT_DIR}/${SAMPLE}_results.tsv" \
  2>>"${METRICFILE}"

echo "[INFO] Sylph with unknown on ${SAMPLE}"

"${TIMECMD}" -v sylph profile "$SYLPH_DB" -u \
  -r "$READ" \
  -t "$SLURM_CPUS_PER_TASK" \
  -o "${OUT_DIR}/${SAMPLE}_results_with_unknown.tsv" \
  2>>"${METRICFILE}"

echo "[OK] Sylph done: ${OUT_DIR}/${SAMPLE}.sylph.tsv"
sleep 30
sacct -j "${SLURM_JOB_ID}" \
      --format=JobIDRaw,JobName,State,ExitCode,Elapsed,TotalCPU,CPUTime,MaxRSS,MaxVMSize,AveRSS,AveCPU \
      >> "${METRICFILE}"