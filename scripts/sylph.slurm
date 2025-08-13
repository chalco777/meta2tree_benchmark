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
UNMAP_DIR=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/results/human_filtering/unmapped_fastq

OUT_DIR=/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/results/sylph
mkdir -p "${OUT_DIR}"

DBROOT=/stornext/snfs170/next-gen/scratch/adrian/databases/sylph
TAXROOT=/stornext/snfs170/next-gen/scratch/adrian/databases/sylph-tax

DBS=()
for f in \
  "$DBROOT/fungi-refseq-2024-07-25-c200-v0.3.syldb" \
  "$DBROOT/imgvr_c200_v0.3.0.syldb" \
  "$DBROOT/uhgv_c200_dbv1.syldb" \
  "$DBROOT/globdb_r226_sylph_c200.syldb" \
  "$DBROOT/protozoa-c200.syldb.syldb"
do
  [[ -s "$f" ]] && DBS+=("$f")
done


SYLPH_ENV=/stornext/snfs170/next-gen/scratch/adrian/conda_envs/sylph
TIMECMD=/stornext/snfs170/next-gen/scratch/adrian/local/bin/time
METRICFILE="${OUT_DIR}/sylph_${SLURM_JOB_ID}_${SLURM_ARRAY_TASK_ID}.metrics"


# ---- Samples ----
#SAMPLES=(CH41_control)
SAMPLES=(CH41_control_unmapped PCO1271_control_unmapped)

SAMPLE="${SAMPLES[$SLURM_ARRAY_TASK_ID]}"

READ="${UNMAP_DIR}/${SAMPLE}.fastq"
[[ -f "$READ" ]] || { echo "Input not found for $SAMPLE"; exit 2; }

# ---- Env ----
source ~/.bashrc
eval "$(conda shell.bash hook)"
conda activate "$SYLPH_ENV"

# ---- Run (single-end mode: -U) ----
echo "[INFO] Sylph on ${SAMPLE}"

"${TIMECMD}" -v sylph profile "${DBS[@]}" \
  "$READ" \
  -t "$SLURM_CPUS_PER_TASK" \
  -o "${OUT_DIR}/${SAMPLE}_results.tsv" \
  2>>"${METRICFILE}"

echo "[INFO] Sylph with unknown on ${SAMPLE}"

"${TIMECMD}" -v sylph profile "${DBS[@]}" \
  "$READ" \
  -u \
  -t "$SLURM_CPUS_PER_TASK" \
  -o "${OUT_DIR}/${SAMPLE}_results_with_unknown.tsv" \
  2>>"${METRICFILE}"

echo "[OK] Sylph done: ${OUT_DIR}/${SAMPLE}_results.tsv"

TAX_ARGS=(
  "${TAXROOT}/fungi_refseq_2024-07-25_metadata.tsv.gz"
  "${TAXROOT}/IMGVR_4.1_metadata.tsv.gz"
  "${TAXROOT}/uhgv_default_metadata.tsv.gz"
  "${TAXROOT}/globdb_r226_sylph_tax.tsv.gz"
)
[[ -s "${TAXROOT}/protozoa_taxonomy.tsv" ]] && TAX_ARGS+=("${TAXROOT}/protozoa_taxonomy.tsv")

echo "[INFO] sylph-tax (main) on ${SAMPLE}"
sylph-tax taxprof "${OUT_DIR}/${SAMPLE}_results.tsv" \
  -t "${TAX_ARGS[@]}" \
  -o "${OUT_DIR}/${SAMPLE}_"

echo "[INFO] sylph-tax (with_unknown) on ${SAMPLE}"
sylph-tax taxprof "${OUT_DIR}/${SAMPLE}_results_with_unknown.tsv" \
  -t "${TAX_ARGS[@]}" \
  -o "${OUT_DIR}/${SAMPLE}_with_unknown_"

echo "[OK] Done: ${OUT_DIR}/${SAMPLE}.sylph.tsv"
sleep 30

sacct -j "${SLURM_JOB_ID}" \
      --format=JobIDRaw,JobName,State,ExitCode,Elapsed,TotalCPU,CPUTime,MaxRSS,MaxVMSize,AveRSS,AveCPU \
      >> "${METRICFILE}"