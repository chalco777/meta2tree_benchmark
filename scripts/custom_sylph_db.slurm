#!/bin/bash
#SBATCH --job-name=sylph_protozoa
#SBATCH --partition=medium
#SBATCH --cpus-per-task=24
#SBATCH --mem=110G
#SBATCH --output=sylph_protozoa_%j.out
#SBATCH --error=sylph_protozoa_%j.err
#SBATCH --mail-type=END,FAIL

source ~/.bashrc
# --- Conda init (simple; conda ya en PATH) ---
eval "$(conda shell.bash hook)"

# --- Rutas ABSOLUTAS (nada de HOME/dirname) ---
DBROOT="/stornext/snfs170/next-gen/scratch/adrian/databases"
WORKDIR="$DBROOT/sylph/protozoa"
DBDIR="$DBROOT/sylph"
TAXDIR="$DBROOT/sylph-tax"
THREADS="${SLURM_CPUS_PER_TASK:-24}"

# --- Lista de protozoos ---
PROTOZOA_LIST="Cryptosporidium Giardia Plasmodium Toxoplasma Trypanosoma Leishmania Trichomonas Entamoeba Cyclospora Babesia Theileria Eimeria"

# --- Directorios necesarios ---
mkdir -p "$WORKDIR/protozoa_zips" "$WORKDIR/protozoa_unzip" "$WORKDIR/protozoa_fastas" "$DBDIR" "$TAXDIR"

############################
# ENV 1: ncbi-datasets
############################
conda activate ncbi-datasets311

# Checks mínimos
for x in datasets dataformat unzip find xargs python3; do
  command -v "$x" >/dev/null 2>&1 || { echo "Missing in ncbi-datasets env: $x"; exit 1; }
done

echo "==> Downloading protozoa genomes (RefSeq) with 'datasets'..."
for TX in $PROTOZOA_LIST; do
  ZIP="$WORKDIR/protozoa_zips/${TX// /_}.zip"
  if [[ ! -s "$ZIP" ]]; then
    echo "  - $TX"
    datasets download genome taxon "$TX" \
      --assembly-source RefSeq \
      --assembly-level complete,chromosome,scaffold \
      --include genome \
      --filename "$ZIP" || true
  fi
done

echo "==> Unzipping zips -> $WORKDIR/protozoa_unzip"
find "$WORKDIR/protozoa_zips" -maxdepth 1 -type f -name "*.zip" -print0 \
  | xargs -0 -n1 -P "$THREADS" sh -c '
      ZIP="$3"; OUTROOT="$2";
      BN=$(basename "$ZIP" .zip);
      D="$OUTROOT/$BN";
      mkdir -p "$D";
      unzip -o -q "$ZIP" -d "$D"
    ' _ {} "$WORKDIR/protozoa_unzip"

echo "==> Collecting FASTAs"
find "$WORKDIR/protozoa_unzip" -type f \( -name "*.fna" -o -name "*.fa" -o -name "*.fna.gz" -o -name "*.fa.gz" \) \
  | sort -u > "$WORKDIR/protozoa_fastas/protozoa_fna_list.txt"

[[ -s "$WORKDIR/protozoa_fastas/protozoa_fna_list.txt" ]] || { echo "[ERROR] No FASTA files found after unzip."; exit 1; }
echo "==> Building taxonomy.tsv (expects build_custom_sylph_taxonomy.py in submit dir)"
python3 build_custom_sylph_taxonomy.py \
  --reports-root "$WORKDIR/protozoa_unzip" \
  --out "$TAXDIR/protozoa_taxonomy.tsv" \
  --threads "$THREADS" \
  --cache "$TAXDIR/taxid_lineage_cache.tsv" \
  --verbose

############################
# ENV 2: sylph (sketch DB)
############################
conda activate sylph
command -v sylph >/dev/null 2>&1 || { echo "Missing 'sylph' in sylph env"; exit 1; }
echo "" This is the fna list: "$WORKDIR/protozoa_fastas/protozoa_fna_list.txt"
echo "==> sylph sketch -> $DBDIR/protozoa-c200.syldb"
sylph sketch -l "$WORKDIR/protozoa_fastas/protozoa_fna_list.txt" \
  -o "$DBDIR/protozoa-c200.syldb" -t "$THREADS"

echo "[OK] DB:  $DBDIR/protozoa-c200.syldb"
echo "[OK] TAX: $TAXDIR/protozoa_taxonomy.tsv"
