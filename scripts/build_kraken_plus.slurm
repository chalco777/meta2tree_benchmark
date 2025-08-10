#!/bin/bash
#SBATCH --job-name=kraken2_pluspf_dl
#SBATCH --partition=medium
#SBATCH --cpus-per-task=20
#SBATCH --mem=100G
#SBATCH --output=kraken2_pluspf_%j.out
#SBATCH --error=kraken2_pluspf_%j.err
#SBATCH --account=proj-gm0001


# --------- PARAMETERS ----------
DB="/stornext/snfs170/next-gen/scratch/adrian/databases/kraken2_pluspf_20250714"
TAR_URL="https://genome-idx.s3.amazonaws.com/kraken/k2_pluspf_20250714.tar.gz"
MD5_URL="https://genome-idx.s3.amazonaws.com/kraken/pluspf_20250714/pluspf.md5"
THREADS="${SLURM_CPUS_PER_TASK:-8}"

# (Optional) Activate your environment with kraken2 to use kraken2-inspect at the end
# source ~/.bashrc
# conda activate /stornext/snfs170/next-gen/scratch/adrian/conda_envs/kraken2 || true

# --------- UTILITIES ----------
retry_wget () {
    local url="$1" out="$2"
    wget -c --tries=10 --waitretry=30 --retry-connrefused --timeout=30 -O "$out" "$url"
}

trap 'echo "[ERROR] Failed in line $LINENO"; exit 1' ERR

# --------- 1) Prepare folder ----------
mkdir -p "$DB"
cd "$DB"

# --------- 2) Download tarball and checksums ----------
TAR_FILE="$(basename "$TAR_URL")"      # k2_pluspf_20250714.tar.gz
MD5_FILE="pluspf.md5"

echo "[INFO] Downloading: $TAR_URL"
retry_wget "$TAR_URL" "$TAR_FILE"

echo "[INFO] Downloading MD5: $MD5_URL"
retry_wget "$MD5_URL" "$MD5_FILE"

# --------- 3) Check integrity (MD5) ----------
echo "[INFO] Checking MD5…"
if ! md5sum -c "$MD5_FILE" 2>/dev/null | grep -q "${TAR_FILE}: OK"; then
    echo "[WARN] md5sum -c did not find an exact line; comparing manually…"
    expected_hash="$(awk -v f="$TAR_FILE" '$0 ~ f {print $1}' "$MD5_FILE" | head
  if [[ -z "${expected_hash:-}" ]]; then
    echo "[ERROR] No hash found for $TAR_FILE in $MD5_FILE"; exit 1
  fi
  got_hash="$(md5sum "$TAR_FILE" | awk '{print $1}')"
  [[ "$expected_hash" == "$got_hash" ]] || { echo "[ERROR] MD5 does not match"; exit 1; }
fi
echo "[INFO] MD5 verified."

# --------- 4) Extract (use pigz if available) ----------
echo "[INFO] Extracting the tarball…"
first=$(tar -tzf "$TAR_FILE" | head -n1)
if [[ "$first" == */* ]]; then
  # there is a container folder -> you can flatten
  tar -xzf "$TAR_FILE" --strip-components=1
else
  # files in root -> NO strip
  tar -xzf "$TAR_FILE"
fi


# Minimal verification that there is an index
if [[ ! -f "hash.k2d" || ! -f "database.k2d" || ! -f "taxo.k2d" ]]; then
  echo "[ERROR] Missing index files after extraction."; exit 1
fi

# --------- 5) Check for Fungi and Protozoa (if kraken2-inspect is available) ----------
if command -v kraken2-inspect >/dev/null 2>&1; then
  echo "[INFO] Checking for presence of Fungi/Protozoa with kraken2-inspect…"
  kraken2-inspect --db "$DB" | egrep -i 'Fungi|Protozoa' | head || true
else
  echo "[WARN] kraken2-inspect is not in PATH; skipping content verification."
fi

echo "[OK] PlusPF downloaded and ready in: $DB"

