#!/usr/bin/env bash
#SBATCH --job-name=build_kraken2db
#SBATCH --partition=medium
#SBATCH --cpus-per-task=24
#SBATCH --mem=180G 
#SBATCH --time=2-00:00:00

LOGFILE="/stornext/snfs170/next-gen/scratch/adrian/projects/r2t_meta/scripts/kraken2_bracken_build_${SLURM_JOB_ID:-$$}.log"
exec >"$LOGFILE" 2>&1

echo "[$(date)] Starting Kraken2 + Bracken DB build"
echo "Log file  : $LOGFILE"
echo

# --- paths / variables ---
DB="/stornext/snfs170/next-gen/scratch/adrian/databases/kraken2"
mkdir -p "$DB"

source ~/.bashrc
# sample with SeqKit
conda activate kraken2


# --- build Kraken2 Standard DB ---
echo "let's download the standard DB"
kraken2-build --standard --db "$DB" --threads 24

missing=()
for f in hash.k2d taxo.k2d opts.k2d; do
  [[ -s "$DB/$f" ]] || missing+=("$f")
done

if (( ${#missing[@]} > 0 )); then
  echo "[WARN] Missing after --standard: ${missing[*]}"
  echo "[*] Retrying build-only using existing downloads..."
  echo "let's build hash!!! the standard DB"
  kraken2-build --build --db "$DB" --threads 24
fi

#echo "let's clean!!"
for f in hash.k2d taxo.k2d opts.k2d; do
  [[ -s "$DB/$f" ]] || { echo "[ERR] DB incompleto: falta $f"; exit 1; }
done
#kraken2-build --clean    --db "$DB"

# --- quick inspect ---
echo "let's inspect"
kraken2-inspect --db "$DB" | head -n 40
ls -lh "$DB"

# --- activate Bracken env ---
# (ensure conda is available in batch jobs)
conda deactivate
conda activate bracken

# --- build Bracken k-mer distributions ---
KMER=35
for R in 100 150; do
  bracken-build -d "$DB" -t 24 -k "$KMER" -l "$R"
done

# --- list Bracken artifacts ---
ls -lh "$DB" | egrep 'bracken|kmer_distrib'

echo
echo "[$(date)] Done."
echo "Log saved to: $LOGFILE"
