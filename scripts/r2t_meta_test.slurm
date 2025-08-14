#!/bin/bash
#SBATCH --job-name=r2t_meta_test
#SBATCH --account=proj-gm0001
#SBATCH --partition=medium
#SBATCH --cpus-per-task=20
#SBATCH --mem=84G
#SBATCH --output=r2t_test2_%j.out
#SBATCH --error=r2t_test2_%j.err

# -------- Env --------
source ~/.bashrc
conda activate r2t_meta

PROJECT="/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta"
r2t_test2_DIR="${PROJECT}/results/r2t_test2"
MARKER_DIR="${r2t_test2_DIR}/marker_genes"
DNA_REF="${r2t_test2_DIR}/dna_ref.fa"
OUT_DIR="${r2t_test2_DIR}/r2t_test2"
LOGDIR=${r2t_test2_DIR}

READS_DIR="${PROJECT}/results/human_filtering/unmapped_fastq"
READS="${READS_DIR}/CH41_control_test.fastq"

# -------- Parameters for ONT --------
T="${SLURM_CPUS_PER_TASK:-8}"

METRICFILE=${LOGDIR}/r2t_test2_%A.metrics
TIMECMD=/stornext/snfs170/next-gen/scratch/adrian/local/bin/time
METRICFILE_RESOLVED="${METRICFILE//%A/${SLURM_ARRAY_JOB_ID:-$SLURM_JOB_ID}}"

# Read2Tree long-read mode (ONT uses NGMLR backend per current docs)

echo "[INFO] Running Read2Tree (ONT) on ${READS}"

# -------- Single-sample run (your current test) --------
"${TIMECMD}" -v read2tree \
  --tree \
  --standalone_path "${MARKER_DIR}" \
  --reads "${READS}" \
  --output_path "${OUT_DIR}" \
  --dna_reference "${DNA_REF}" \
  --read_type "-ax map-ont" \
  --threads "${T}"

echo "[OK] Finished. Tree(s) and concatenated alignments are in: ${OUT_DIR}"

echo "Running iqtree..."
iqtree -T 20 -s ${OUT_DIR}/concat_*_aa.phy -bb 1000 
echo "[OK] IQ-TREE finished."


sleep 30
sacct -j "${SLURM_JOB_ID}" \
      --format=JobIDRaw,JobName,State,ExitCode,Elapsed,TotalCPU,CPUTime,MaxRSS,MaxVMSize,AveRSS,AveCPU \
      >> "${METRICFILE_RESOLVED}"