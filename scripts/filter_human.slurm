#!/bin/bash
#SBATCH --job-name=map2human
#SBATCH --partition=medium
#SBATCH --cpus-per-task=20
#SBATCH --mem=100G
#SBATCH --output=map2human_%j.out
#SBATCH --error=map2human_%j.err

# Uses minimap2 >=2.30 and samtools >=1.16


DATA_DIR="../data"
RESULTS_DIR="../results/human_filtering"
BAM_DIR="${RESULTS_DIR}/bam"
UNMAPPED_DIR="${RESULTS_DIR}/unmapped_fastq"
mkdir -p "$BAM_DIR" "$UNMAPPED_DIR"

REF_FA="${DATA_DIR}/human_t2t.fna"
REF_MMI="${DATA_DIR}/human_t2t.mmi"
[[ -s "$REF_FA" ]] || { echo "ERROR: Missing ${REF_FA}"; exit 1; }
[[ -s "$REF_MMI" ]] || minimap2 -d "$REF_MMI" "$REF_FA"

T="${SLURM_CPUS_PER_TASK:-4}"

# Process .fastq.gz first; skip .fastq if a .gz of the same name exists
for FQ in "${DATA_DIR}"/*_control.fastq; do
  [[ -e "$FQ" ]] || continue
  

  BN=$(basename "$FQ")
  SAMPLE="${BN%.fastq}"

  OUT_BAM="${BAM_DIR}/${SAMPLE}_vs_human.bam"
  OUT_UNMAPPED="${UNMAPPED_DIR}/${SAMPLE}_unmapped.fastq"
  OUT_FLAGSTAT="${OUT_BAM%.bam}.flagstat.txt"


  echo "[INFO] Mapping ${BN} -> ${OUT_BAM}"
  minimap2 -t "$T" -x map-ont -a "$REF_MMI" "$FQ" \
    | samtools view -@ "$T" -b -o "$OUT_BAM" -

  echo "[INFO] Extracting unmapped reads -> ${OUT_UNMAPPED}"
  samtools fastq -@ "$T" -f 4 "$OUT_BAM" > "$OUT_UNMAPPED"

  echo "[INFO] samtools flagstat -> ${OUT_FLAGSTAT}"
  samtools flagstat -@ "$T" "$OUT_BAM" > "$OUT_FLAGSTAT"

done
echo "Done"
#This uses versions 2.30-r1287 of minimap2 and 1.22.1 of samtools.
