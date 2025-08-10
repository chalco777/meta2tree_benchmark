#!/usr/bin/env bash
set -euo pipefail

# Defaults (override with flags)
DBROOT="${DBROOT:-/stornext/snfs170/next-gen/scratch/adrian/databases}"
WORKDIR="${WORKDIR:-$DBROOT/sylph/protozoa}"
DBDIR="${DBDIR:-$DBROOT/sylph}"
TAXDIR="${TAXDIR:-$DBROOT/sylph-tax}"
THREADS="${THREADS:-16}"
INCLUDE_TARA="${INCLUDE_TARA:-0}"   # reservado (no usado aquí)




source ~/.bashrc
eval "$(conda shell.bash hook)"
conda activate ncbi-datasets


# Protozoa genera (edit as desired)
PROTOZOA_LIST=${PROTOZOA_LIST:-"Cryptosporidium Giardia Plasmodium Toxoplasma Trypanosoma Leishmania Trichomonas Entamoeba Cyclospora Babesia Theileria Eimeria"}
usage() {
  cat <<EOF
Usage: $(basename "$0") [-w WORKDIR] [-t THREADS]
  -w  Working directory (default: ${WORKDIR})
  -t  Threads (default: ${THREADS})
Env overrides:
  DBROOT=/stornext/.../adrian/databases
  DBDIR=\$DBROOT/sylph
  TAXDIR=\$DBROOT/sylph-tax
  PROTOZOA_LIST="Cryptosporidium Giardia ..."
EOF
}

# Parse flags
while [[ $# -gt 0 ]]; do
  case "$1" in
    -w|--workdir) WORKDIR="$2"; shift 2;;
    -t|--threads) THREADS="$2"; shift 2;;
    -h|--help) usage; exit 0;;
    *) echo "Unknown arg: $1"; usage; exit 1;;
  esac
done

mkdir -p "$WORKDIR" "$DBDIR" "$TAXDIR" \
         "$WORKDIR/protozoa_zips" "$WORKDIR/protozoa_unzip" "$WORKDIR/protozoa_fastas"

echo "==> Checking required tools..."
for x in datasets dataformat unzip find xargs sylph-tax; do
  command -v "$x" >/dev/null 2>&1 || { echo "Missing: $x"; exit 1; }
done

echo "==> Downloading protozoa genomes (RefSeq) with 'datasets'..."
pushd "$WORKDIR/protozoa_zips" >/dev/null
for TX in $PROTOZOA_LIST; do
  OUTZIP="${TX// /_}.zip"
  if [[ ! -s "$OUTZIP" ]]; then
    echo "  - $TX"
    datasets download genome taxon "$TX" \
      --assembly-source RefSeq \
      --assembly-level complete,chromosome,scaffold \
      --include genome \
      --filename "$OUTZIP"
  fi
done
popd >/dev/null

echo "==> Unzipping protozoa packages and collecting FASTAs..."
pushd "$WORKDIR/protozoa_unzip" >/dev/null
# Descomprime en paralelo con xargs, dejando cada ZIP en su subcarpeta dentro de protozoa_unzip
find "$WORKDIR/protozoa_zips" -maxdepth 1 -type f -name "*.zip" -print0 \
  | xargs -0 -n1 -P "${THREADS}" -I{} bash -lc 'bn=$(basename "{}" .zip); d="./$bn"; mkdir -p "$d"; unzip -o -q "{}" -d "$d"'

# Lista FASTA (*.fna|*.fa[.gz]) dentro de protozoa_unzip
find . -type f \( -name "*.fna" -o -name "*.fa" -o -name "*.fna.gz" -o -name "*.fa.gz" \) \
  | sort -u > "$WORKDIR/protozoa_fastas/protozoa_fna_list.txt"
popd >/dev/null

if [[ ! -s "$WORKDIR/protozoa_fastas/protozoa_fna_list.txt" ]]; then
  echo "[ERROR] No FASTA files found after unzip."; exit 1
fi

conda activate sylph
echo "==> Building Sylph DB from protozoa FASTAs..."
sylph sketch -l "$WORKDIR/protozoa_fastas/protozoa_fna_list.txt" \
  -o "$DBDIR/protozoa-c200.syldb" -t "${THREADS}"

echo "==> Creating taxonomy.tsv for protozoa..."
python3 "build_custom_sylph_taxonomy.py" \
  --reports-root "$WORKDIR/protozoa_unzip" \
  --out "$TAXDIR/protozoa_taxonomy.tsv" \
  --threads "${THREADS}" \
  --cache "$TAXDIR/taxid_lineage_cache.tsv" \
  --verbose

echo "[OK] DB:  $DBDIR/protozoa-c200.syldb"
echo "[OK] TAX: $TAXDIR/protozoa_taxonomy.tsv"
