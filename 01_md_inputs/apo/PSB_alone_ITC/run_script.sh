#!/bin/bash -l
#SBATCH --job-name=PSB3_Water_ITC
#SBATCH --partition=normal
#SBATCH --time=140:00:00      
#SBATCH --nodes=1
#SBATCH --ntasks=8
#SBATCH --cpus-per-task=8
#SBATCH --ntasks-per-node=8
#SBATCH --exclude=lehmus-cn6
#SBATCH --output=control_slurm_%j.out
#SBATCH --error=control_slurm_%j.err

set -e

echo "Job started on $(hostname) at $(date)"

# --- 1. Load Environment ---
module load gcc/15.2

source $HOME/gromacs_latest/bin/GMXRC

export OMP_NUM_THREADS=$SLURM_CPUS_PER_TASK

echo "--- 2. Building Topology and Box ---"
# Remove -his to allow automatic pH 7 protonation and prevent script freezing
gmx pdb2gmx -f psb3_start.pdb -o processed.gro -ff amber19sb -water opc -ignh

# Create the optimized dodecahedron box
gmx editconf -f processed.gro -o box.gro -c -d 1.0 -bt dodecahedron

# Flood with OPC water (using tip4p geometry)
gmx solvate -cp box.gro -cs tip4p.gro -o solvated.gro -p topol.top

echo "--- 3. Adding Ions ---"
cat << 'EOF' > ions.mdp
integrator  = steep
emtol       = 1000.0
emstep      = 0.01
nsteps      = 50000
nstlist     = 1
cutoff-scheme = Verlet
ns_type     = grid
coulombtype = cutoff
rcoulomb    = 1.0
rvdw        = 1.0
pbc         = xyz
EOF

gmx grompp -f ions.mdp -c solvated.gro -p topol.top -o ions.tpr

# The bash pipe automatically selects the "SOL" group to replace with salt!
echo "SOL" | gmx genion -s ions.tpr -o solvated_ions.gro -p topol.top -pname NA -nname CL -neutral -conc 0.019

echo "--- 4. Writing Physics Parameters (.mdp) ---"
cat << 'EOF' > minim.mdp
integrator      = steep
emtol           = 1000.0
emstep          = 0.01
nsteps          = 50000
cutoff-scheme   = Verlet
nstlist         = 20
coulombtype     = PME
rcoulomb        = 1.0
vdwtype         = Cut-off
rvdw            = 1.0
DispCorr        = EnerPres
pbc             = xyz
EOF

cat << 'EOF' > nvt.mdp
define          = -DPOSRES
integrator      = md
dt              = 0.002
nsteps          = 50000
nstxout-compressed = 0
nstenergy       = 5000
nstlog          = 5000
continuation    = no
constraint_algorithm = lincs
constraints     = h-bonds
cutoff-scheme   = Verlet
nstlist         = 20
coulombtype     = PME
rcoulomb        = 1.0
vdwtype         = Cut-off
rvdw            = 1.0
DispCorr        = EnerPres
tcoupl          = V-rescale
tc-grps         = System
tau_t           = 0.1
ref_t           = 310.15
pcoupl          = no
pbc             = xyz
gen_vel         = yes
gen_temp        = 298.15
gen_seed        = -1
EOF

cat << 'EOF' > npt.mdp
define          = -DPOSRES
integrator      = md
dt              = 0.002
nsteps          = 50000
nstxout-compressed = 0
nstenergy       = 5000
nstlog          = 5000
continuation    = yes
constraint_algorithm = lincs
constraints     = h-bonds
cutoff-scheme   = Verlet
nstlist         = 20
coulombtype     = PME
rcoulomb        = 1.0
vdwtype         = Cut-off
rvdw            = 1.0
DispCorr        = EnerPres
tcoupl          = V-rescale
tc-grps         = System
tau_t           = 0.1
ref_t           = 310.15
pcoupl          = C-rescale
pcoupltype      = isotropic
tau_p           = 5.0
ref_p           = 1.0
compressibility = 4.5e-5
refcoord_scaling = com
pbc             = xyz
gen_vel         = no
EOF

cat << 'EOF' > md.mdp
integrator      = md
dt              = 0.002
nsteps          = 200000000 ; 400 ns production!
nstxout-compressed = 50000
nstenergy       = 50000
nstlog          = 50000
continuation    = yes
constraint_algorithm = lincs
constraints     = h-bonds
cutoff-scheme   = Verlet
nstlist         = 20
coulombtype     = PME
rcoulomb        = 1.0
vdwtype         = Cut-off
rvdw            = 1.0
DispCorr        = EnerPres
tcoupl          = V-rescale
tc-grps         = System
tau_t           = 0.1
ref_t           = 298.15
pcoupl          = Parrinello-Rahman
pcoupltype      = isotropic
tau_p           = 5.0
ref_p           = 1.0
compressibility = 4.5e-5
pbc             = xyz
gen_vel         = no
EOF

echo "--- 5. Running Full Simulation Pipeline ---"
# Energy Minimization
gmx grompp -f minim.mdp -c solvated_ions.gro -p topol.top -o em.tpr
gmx mdrun -v -deffnm em -ntmpi $SLURM_NTASKS -ntomp $SLURM_CPUS_PER_TASK

# NVT Equilibration
gmx grompp -f nvt.mdp -c em.gro -r em.gro -p topol.top -o nvt.tpr
gmx mdrun -v -deffnm nvt -ntmpi $SLURM_NTASKS -ntomp $SLURM_CPUS_PER_TASK

# NPT Equilibration
gmx grompp -f npt.mdp -c nvt.gro -r nvt.gro -t nvt.cpt -p topol.top -o npt.tpr
gmx mdrun -v -deffnm npt -ntmpi $SLURM_NTASKS -ntomp $SLURM_CPUS_PER_TASK

# Production MD
gmx grompp -f md.mdp -c npt.gro -t npt.cpt -p topol.top -o md_0_1.tpr
gmx mdrun -v -deffnm md_0_1 -ntmpi $SLURM_NTASKS -ntomp $SLURM_CPUS_PER_TASK -maxh 139.5

echo "Job perfectly finished or paused at $(date)"
