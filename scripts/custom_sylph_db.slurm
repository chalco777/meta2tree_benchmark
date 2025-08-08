#!/bin/bash
#SBATCH --job-name=sylph_protozoa
#SBATCH --partition=medium
#SBATCH --cpus-per-task=24
#SBATCH --mem=110G
#SBATCH --output=sylph_protozoa_%j.out
#SBATCH --error=sylph_protozoa_%j.err
#SBATCH --mail-type=END,FAIL

set -euo pipefail
source ~/.bashrc
# conda activate <tu_env_con_sylph_y_datasets>   # <-- activa tu env

# Rutas de destino (las que me mostraste en el tree)
export DBROOT="/stornext/snfs170/next-gen/scratch/adrian/databases"
export DBDIR="$DBROOT/sylph"
export TAXDIR="$DBROOT/sylph-tax"
export WORKDIR="$DBROOT/sylph/protozoa"
export THREADS="${SLURM_CPUS_PER_TASK:-24}"

# Ejecuta
bash "$(dirname "$0")/sylph_setup_protozoa.sh" -w "$WORKDIR" -t "$THREADS"
