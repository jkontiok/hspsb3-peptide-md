#!/bin/bash
set -e  # SAFETY NET: Aborts the script immediately if any command fails.

# ==========================================
# GROMACS MASTER ANALYSIS PIPELINE
# ==========================================
#      .========.
#    // A ---- T \\
#   || G ------ C ||
#    \\ T ---- A //
#      >========<
#    // C ---- G \\
#   || A ------ T ||
#    \\ G ---- C //
#      >========<
#    // T ---- A \\
#   || C ------ G ||
#    \\ A ---- T //
#      '========'
# ------------------------------------------
# 1. DEFINE YOUR FILES 
# ------------------------------------------
TPR="md_0_1.tpr" # coordinates, topology, simulation parameters (.top, .gro + .mdp combined)
XTC="md_0_1.xtc" # atom trajectories in x, y, z over time
TOP="topol.top" #topology (list of atoms, masses, charges, angles, bonds, dihedralds + link to ff)

# ------------------------------------------
# 2. DEFINE YOUR ATOM & RESIDUE RANGES # use gmx make_ndx -f md_0_1.tpr > splitch 1
# ------------------------------------------
ENZ_ATOMS="1 to 1597"          # Total atoms in PSB-III
PEP_ATOMS="1598 to 1693"       # Total atoms in PAGPAGPAG
COM_ATOMS="1 to 1693"          # Total atoms of both combined

# Adiponectin Folder Pocket (Renumbered -177) # or POCK_RES="191 192 197 232 235 269 270 272" 
 POCK_RES="191 192 197 232 235 269 270 272"

# ==========================================
# AUTOMATION
# ==========================================

echo "Removal for all of the files created by earlier use of this script"
rm -f final_movie_perfect.xtc viewable_movie_nowater.xtc true_*.xvg motif_rmsd.xvg peptide_ss.dat clean_salt.ndx rerun_energy.* true_eigen* movie_clustered.xtc

echo "--- 1. Building index---"
gmx select -s $TPR -on true_index.ndx -select \
"\"System\" all;" \
"\"Protein\" atomnr $COM_ATOMS;" \
"\"True_Enzyme\" atomnr $ENZ_ATOMS;" \
"\"True_Peptide\" atomnr $PEP_ATOMS;" \
"\"True_Complex\" atomnr $COM_ATOMS;" \
"\"True_Pocket\" resid $POCK_RES and atomnr $ENZ_ATOMS;" \
"\"Motif_Target\" atomnr $PEP_ATOMS;"

echo "--- 2. Fixing the periodic flickering using clustering ---"
gmx trjconv -s $TPR -f $XTC -o movie_clustered.xtc -pbc cluster -n true_index.ndx << EOF
True_Complex
System
EOF

echo "--- 3. Centering the clustered movie on the protein ---"
gmx trjconv -s $TPR -f movie_clustered.xtc -o final_movie_perfect.xtc -fit rot+trans -n true_index.ndx << EOF
True_Enzyme
System
EOF

echo "--- 4. Creating lightweight PyMOL Movie by removing everything else than the complex ---"
gmx trjconv -s $TPR -f final_movie_perfect.xtc -o viewable_movie_nowater.xtc -n true_index.ndx << EOF
True_Complex
EOF

echo "--- 4b. Creating the starting frame to view movie---"
gmx trjconv -s $TPR -f final_movie_perfect.xtc -o first_frame.pdb -dump 0 -n true_index.ndx << EOF
True_Complex
EOF

# Clean up the intermediate clustered file to save a little space
rm -f movie_clustered.xtc

echo "--- 5. Stability of the protein and distance of protein vs. peptide ---"
gmx rms -s $TPR -f final_movie_perfect.xtc -o true_rmsd.xvg -n true_index.ndx << EOF
True_Enzyme
True_Enzyme
EOF

gmx mindist -s $TPR -f final_movie_perfect.xtc -od true_mindist.xvg -n true_index.ndx << EOF
True_Pocket
True_Peptide
EOF

echo "--- 6. Stability measurements (pocket shape, protein vs. peptide) ---"
gmx rms -s $TPR -f final_movie_perfect.xtc -o true_rmsd_pocket.xvg -n true_index.ndx << EOF
True_Enzyme
True_Pocket
EOF

gmx rms -s $TPR -f final_movie_perfect.xtc -o true_rmsd_peptide.xvg -n true_index.ndx << EOF
True_Enzyme
True_Peptide
EOF

echo "--- 7. this is same as RMSD for protein and peptide, if motif is not defined otherwise ---"
gmx rms -s $TPR -f final_movie_perfect.xtc -o motif_rmsd.xvg -n true_index.ndx << EOF
True_Enzyme
Motif_Target
EOF

echo "--- 8. PCA for for covariance matrix, eigenvectors, projection of movie to 2D graph, extraction of the 3D movie ---"
gmx covar -s $TPR -f final_movie_perfect.xtc -n true_index.ndx -o true_eigenval.xvg -v true_eigenvec.trr << EOF
True_Enzyme
True_Enzyme
EOF

gmx anaeig -s $TPR -f final_movie_perfect.xtc -v true_eigenvec.trr -n true_index.ndx -proj true_pca_proj.xvg -first 1 -last 2 << EOF
True_Enzyme
True_Enzyme
EOF

gmx anaeig -s $TPR -f final_movie_perfect.xtc -v true_eigenvec.trr -n true_index.ndx -extr true_pc1_movie.pdb -first 1 -last 1 -nframes 30 << EOF
True_Enzyme
True_Enzyme
EOF

echo "--- 8b. Residue Contribution to Major Motion (PC1) ---"
gmx anaeig -s $TPR -f final_movie_perfect.xtc -v true_eigenvec.trr -n true_index.ndx -rmsf true_pc1_rmsf.xvg -first 1 -last 1 << EOF
True_Enzyme
True_Enzyme
EOF

echo "--- 8c. Extracting Secondary Motion Movie (PC2) ---"
gmx anaeig -s $TPR -f final_movie_perfect.xtc -v true_eigenvec.trr -n true_index.ndx -extr true_pc2_movie.pdb -first 2 -last 2 -nframes 30 << EOF
True_Enzyme
True_Enzyme
EOF

echo "--- 9. Secondary structure of the peptide over time (DSSP) ---"
gmx dssp -s $TPR -f final_movie_perfect.xtc -n true_index.ndx -o peptide_ss.dat -tu ns << EOF
True_Peptide
EOF

echo "--- 10. Surface accessible solvent area for protein (SASA) ---"
gmx sasa -s $TPR -f final_movie_perfect.xtc -n true_index.ndx -o true_sasa.xvg -tu ns << EOF
True_Enzyme
EOF

echo "--- 11. Exact Salt Bridge Tracking (Protonation-Proof) ---"
# The '|| true' prevents set -e from killing the script if it finds zero atoms!
gmx select -s $TPR -n true_index.ndx -on clean_salt.ndx -select '"Real_His" group "True_Enzyme" and resname HIS HIE HID HIP HSD HSE HSP; "Real_Acid" group "True_Peptide" and resname ASP GLU ASH GLH' || true

# We also check if the file was actually created (-f clean_salt.ndx) before checking inside it
if [ -f clean_salt.ndx ] && grep -q "Real_His" clean_salt.ndx && grep -q "Real_Acid" clean_salt.ndx; then
    gmx mindist -s $TPR -f final_movie_perfect.xtc -n clean_salt.ndx -od true_saltbridge_dist.xvg -on true_saltbridge_num.xvg -d 0.4 << EOF
Real_His
Real_Acid
EOF
else
    echo "⚠️ Skipping Salt Bridge Analysis: One of the specific protonation groups is empty in this folder."
fi

echo "--- 12. Hydrogen bonds (Existence Matrix) ---"
# We must use gmx hbond-legacy to get the -hbm matrix output!
gmx hbond-legacy -s $TPR -f final_movie_perfect.xtc -num true_hbonds.xvg -hbm true_hbonds.xpm -n true_index.ndx << EOF
True_Enzyme
True_Peptide
EOF

echo "--- 13. Root mean square fluctuations per residue ---"
gmx rmsf -s $TPR -f final_movie_perfect.xtc -o true_rmsf_enzyme.xvg -res -n true_index.ndx << EOF
True_Enzyme
EOF

gmx rmsf -s $TPR -f final_movie_perfect.xtc -o true_rmsf_peptide.xvg -res -n true_index.ndx << EOF
True_Peptide
EOF

echo "--- 14. Interaction Energy (Rerun), Coulomb and Lennard-jones interactions between the enzyme and the peptide ---"
cat << EOF > rerun.mdp
integrator      = md
nsteps          = 0
nstenergy       = 500  
cutoff-scheme   = Verlet
coulombtype     = PME
rcoulomb        = 1.0
vdwtype         = Cut-off
rvdw            = 1.0
energygrps      = True_Enzyme True_Peptide
EOF

gmx grompp -f rerun.mdp -c $TPR -n true_index.ndx -p $TOP -o rerun_energy.tpr -maxwarn 2
gmx mdrun -deffnm rerun_energy -rerun final_movie_perfect.xtc -nb cpu

gmx energy -f rerun_energy.edr -o true_ie.xvg << EOF
Coul-SR:True_Enzyme-True_Peptide
LJ-SR:True_Enzyme-True_Peptide
0
EOF

echo "======================================================="
echo "🎉 PIPELINE COMPLETE! ALL DATA EXTRACTION FINISHED! 🎉"
echo "======================================================="
