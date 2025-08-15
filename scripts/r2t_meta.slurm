#!/bin/bash
#SBATCH --job-name=r2t_3test
#SBATCH --account=proj-gm0001
#SBATCH --partition=long
#SBATCH --cpus-per-task=24
#SBATCH --mem=96G
#SBATCH --output=r2t_meta_test_%j.out
#SBATCH --error=r2t_meta_test_%j.err

# -------- Env --------
source ~/.bashrc
conda activate r2t_meta

PROJECT="/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta"
R2T_TEST_DIR="${PROJECT}/results/r2t_test3"
MARKER_DIR="${R2T_TEST_DIR}/marker_genes"
DNA_REF="${R2T_TEST_DIR}/dna_ref.fa"
OUT_DIR="${R2T_TEST_DIR}/r2t_test3"
LOGDIR=${R2T_TEST_DIR}

READS_DIR="${PROJECT}/results/human_filtering/unmapped_fastq"
READS="${READS_DIR}/PCO1271_control_test2.fastq"

# -------- Parameters for ONT --------
T="${SLURM_CPUS_PER_TASK}"

METRICFILE=${LOGDIR}/r2t_%A.metrics
TIMECMD=/stornext/snfs170/next-gen/scratch/adrian/local/bin/time
METRICFILE_RESOLVED="${METRICFILE//%A/${SLURM_ARRAY_JOB_ID:-$SLURM_JOB_ID}}"


echo "[INFO] Running Read2Tree (ONT) on ${READS}"
export CP=1
export LP=1
export LP_ADD_MODULE="read2tree.Mapper"

# -------- Single-sample run (your current test) --------
python ${PROJECT}/scripts/profile_r2t.py -v read2tree \
  --tree \
  --standalone_path "${MARKER_DIR}" \
  --reads "${READS}" \
  --output_path "${OUT_DIR}" \
  --dna_reference "${DNA_REF}" \
  --read_type "-ax map-ont" \
  --threads "${T}"

echo "[OK] Finished. Tree(s) and concatenated alignments are in: ${OUT_DIR}"

sleep 30
sacct -j "${SLURM_JOB_ID}" \
      --format=JobIDRaw,JobName,State,ExitCode,Elapsed,TotalCPU,CPUTime,MaxRSS,MaxVMSize,AveRSS,AveCPU \
      >> "${METRICFILE_RESOLVED}"