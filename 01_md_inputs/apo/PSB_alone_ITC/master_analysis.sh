#!/bin/bash
set -e  # SAFETY NET: Aborts the script immediately if any command fails.

# ==========================================
# GROMACS APO-STATE (STANDALONE) PIPELINE
# ==========================================
# 1. DEFINE YOUR FILES 
# ------------------------------------------
TPR="md_0_1.tpr" 
XTC="md_0_1.xtc" 
TOP="topol.top" 

# ------------------------------------------
# 2. DEFINE YOUR ATOM & RESIDUE RANGES 
# ------------------------------------------
ENZ_ATOMS="1 to 1614"          # Total atoms in standalone Apo PSB
POCK_RES="172 173 178 213 216 250 251 253" # Pocket Residues (Shifted +158

# ==========================================
# AUTOMATION
# ==========================================

echo "Removal for all of the files created by earlier use of this script"
rm -f final_movie_perfect.xtc viewable_movie_nowater.xtc true_*.xvg true_eigen* movie_clustered.xtc first_frame.pdb

echo "--- 1. Building index ---"
gmx select -s $TPR -on true_index.ndx -select \
"\"System\" all;" \
"\"Protein\" atomnr $ENZ_ATOMS;" \
"\"True_Pocket\" resid $POCK_RES and atomnr $ENZ_ATOMS;"

echo "--- 2. Fixing the periodic flickering using clustering ---"
gmx trjconv -s $TPR -f $XTC -o movie_clustered.xtc -pbc cluster -n true_index.ndx << EOF
Protein
System
EOF

echo "--- 3. Centering the clustered movie on the protein ---"
gmx trjconv -s $TPR -f movie_clustered.xtc -o final_movie_perfect.xtc -fit rot+trans -n true_index.ndx << EOF
Protein
System
EOF

echo "--- 4. Creating lightweight PyMOL Movie by removing water ---"
gmx trjconv -s $TPR -f final_movie_perfect.xtc -o viewable_movie_nowater.xtc -n true_index.ndx << EOF
Protein
EOF

echo "--- 4b. Creating the starting frame to view movie ---"
gmx trjconv -s $TPR -f final_movie_perfect.xtc -o first_frame.pdb -dump 0 -n true_index.ndx << EOF
Protein
EOF

# Clean up the intermediate clustered file to save a little space
rm -f movie_clustered.xtc

echo "--- 5. Global Stability of the Protein (RMSD) ---"
gmx rms -s $TPR -f final_movie_perfect.xtc -o true_rmsd.xvg -n true_index.ndx << EOF
Protein
Protein
EOF

echo "--- 6. Stability of the Binding Pocket (RMSD) ---"
gmx rms -s $TPR -f final_movie_perfect.xtc -o true_rmsd_pocket.xvg -n true_index.ndx << EOF
Protein
True_Pocket
EOF

echo "--- 7. PCA: Covariance matrix and eigenvectors ---"
gmx covar -s $TPR -f final_movie_perfect.xtc -n true_index.ndx -o true_eigenval.xvg -v true_eigenvec.trr << EOF
Protein
Protein
EOF

echo "--- 7b. PCA: Projecting movie to 2D graph ---"
gmx anaeig -s $TPR -f final_movie_perfect.xtc -v true_eigenvec.trr -n true_index.ndx -proj true_pca_proj.xvg -first 1 -last 2 << EOF
Protein
Protein
EOF

echo "--- 7c. PCA: Extracting Major Motion Movie (PC1) ---"
gmx anaeig -s $TPR -f final_movie_perfect.xtc -v true_eigenvec.trr -n true_index.ndx -extr true_pc1_movie.pdb -first 1 -last 1 -nframes 30 << EOF
Protein
Protein
EOF

echo "--- 7d. PCA: Residue Contribution to Major Motion (PC1 RMSF) ---"
gmx anaeig -s $TPR -f final_movie_perfect.xtc -v true_eigenvec.trr -n true_index.ndx -rmsf true_pc1_rmsf.xvg -first 1 -last 1 << EOF
Protein
Protein
EOF

echo "--- 7e. PCA: Extracting Secondary Motion Movie (PC2) ---"
gmx anaeig -s $TPR -f final_movie_perfect.xtc -v true_eigenvec.trr -n true_index.ndx -extr true_pc2_movie.pdb -first 2 -last 2 -nframes 30 << EOF
Protein
Protein
EOF

echo "--- 8. Surface accessible solvent area for protein (SASA) ---"
gmx sasa -s $TPR -f final_movie_perfect.xtc -n true_index.ndx -o true_sasa.xvg -tu ns << EOF
Protein
EOF

echo "--- 9. Root mean square fluctuations per residue (RMSF) ---"
gmx rmsf -s $TPR -f final_movie_perfect.xtc -o true_rmsf_enzyme.xvg -res -n true_index.ndx << EOF
Protein
EOF

echo "======================================================="
echo "🎉 APO PIPELINE COMPLETE! ALL DATA EXTRACTION FINISHED! 🎉"
echo "======================================================="
