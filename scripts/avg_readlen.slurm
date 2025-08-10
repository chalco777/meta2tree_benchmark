#!/bin/bash
#SBATCH --job-name=avglen_groups
#SBATCH --partition=medium
#SBATCH --cpus-per-task=24
#SBATCH --mem=64G
#SBATCH --output=avglen_groups_%j.out
#SBATCH --error=avglen_groups_%j.err
#SBATCH --account=proj-gm0001


source ~/.bashrc
conda activate my_env

srun avg_readlen.sh

