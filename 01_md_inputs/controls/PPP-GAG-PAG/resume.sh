#!/bin/bash -l
#SBATCH --job-name=mut_clump

#SBATCH --partition=normal
#SBATCH --time=220:00:00      
#SBATCH --nodes=1
#SBATCH --nodelist=lehmus-cn2508  
#SBATCH --ntasks=8
#SBATCH --cpus-per-task=8
#SBATCH --mem=64G                 
#SBATCH --output=resume_%j.out
#SBATCH --error=resume_%j.err

set -e
module load gcc/15.2
source $HOME/gromacs_latest/bin/GMXRC
export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK

echo "Resuming from checkpoint..."
gmx mdrun -v -deffnm md_0_1 -cpi md_0_1.cpt -append -ntmpi $SLURM_NTASKS -ntomp $SLURM_CPUS_PER_TASK -maxh 219.5
