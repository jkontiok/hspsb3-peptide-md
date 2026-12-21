#!/bin/bash

# ==========================================
# 0. THE PATH HIJACK & GMXLIB EXPORT
# Force the script to borrow GROMACS 2026 from your other environment,
# and tell the Python parser exactly where the forcefield files are hidden!
# ==========================================
export PATH="/wrk3/jkontiok/conda_data/envs/gmx_env/bin:$PATH"
export GMXLIB="/wrk3/jkontiok/conda_data/envs/gmx_env/share/gromacs/top"

# THE PARMED FIX: Drop a shortcut to the forcefield locally so Python can find it!
ln -sf "$GMXLIB/amber19sb.ff" ./amber19sb.ff

# ==========================================
# 1. DEFINE THE VARIABLES
# ==========================================
TPR="md_0_1.tpr" 
XTC="md_0_1.xtc"   
TOP="topol.top"

echo "======================================================="
echo "        STARTING STANDALONE MM-PBSA PIPELINE           "
echo "======================================================="

# ==========================================
# 2. REBUILD THE CENTERED WATER TRAJECTORY
# ==========================================
echo "--- A. Fixing the periodic flickering using clustering ---"
gmx trjconv -s $TPR -f $XTC -o movie_clustered.xtc -pbc cluster -n true_index.ndx << EOF
True_Complex
System
EOF

echo "--- B. Centering the clustered movie on the protein ---"
gmx trjconv -s $TPR -f movie_clustered.xtc -o final_movie_perfect.xtc -fit rot+trans -n true_index.ndx << EOF
True_Enzyme
System
EOF

echo "--- C. Cleaning up intermediate files to save space ---"
rm -f movie_clustered.xtc

# ==========================================
# 3. THE CMAP SANITIZER (Fixing ParmEd)
# ==========================================
echo "--- D. Sanitizing Topology (Removing CMAPs for ParmEd) ---"
# Backup original topologies safely into a dedicated folder
mkdir -p backups
cp *.top backups/

# Safely copy any .itp files if they exist, without using /dev/null
for f in *.itp; do
    [ -e "$f" ] && cp "$f" backups/
done

# Python script to safely comment out [ cmap ] sections in local topologies
python3 -c "
import glob
for file_name in glob.glob('*.top') + glob.glob('*.itp'):
    with open(file_name, 'r') as f:
        lines = f.readlines()
    with open(file_name, 'w') as f:
        in_cmap = False
        for line in lines:
            stripped = line.strip()
            # Detect section headers
            if stripped.startswith('[') and stripped.endswith(']'):
                if stripped[1:-1].strip() == 'cmap':
                    in_cmap = True
                else:
                    in_cmap = False
            
            # Comment out the line if we are in the cmap section
            if in_cmap:
                if stripped and not stripped.startswith(';'):
                    f.write('; ' + line)
                else:
                    f.write(line)
            else:
                f.write(line)
"
echo "Topologies sanitized! CMAP sections successfully hidden from ParmEd."

# ==========================================
# 4. RUN MM-PBSA THERMODYNAMICS & DECOMPOSITION
# ==========================================
echo "--- 16. True Binding Free Energy (MM-PBSA) ---"

# Create the MM-PBSA instruction file
# We added the &decomp block. idecomp=1 calculates total energy per residue.
cat << EOF > mmpbsa.in
&general
  sys_name="Enzyme-Peptide-Complex",
  interval=10, 
/
&pb
  istrng=0.15,      
  fillratio=4.0     
/
&decomp
  idecomp=1,
  dec_verbose=0,
/
EOF

# Run the calculation 
# ADDED: The -deo decomp_results.csv flag tells it to save the per-residue data!
echo "Running gmx_MMPBSA with Per-Residue Decomposition..."
gmx_MMPBSA -O -i mmpbsa.in -cs $TPR -ci true_index.ndx -cg 2 3 -ct final_movie_perfect.xtc -cp $TOP -eo mmpbsa_results.csv -deo decomp_results.csv -nogui

echo "======================================================="
echo "✅ MM-PBSA Complete! Binding energy data saved to mmpbsa_results.csv"
echo "======================================================="

echo "======================================================="
echo "✅ MM-PBSA Complete! Binding energy data saved to mmpbsa_results.csv"
echo "======================================================="
# Note on the -cg flag (Center Groups): 
# Group 3 is usually your Protein, Group 4 is your Peptide. Check your true_index.ndx 
# numbering and replace "3 4" with the exact numbers for True_Enzyme and True_Peptide!
#with gmx make_ndx -n true_index.ndx

