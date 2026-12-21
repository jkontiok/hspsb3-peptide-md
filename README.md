# HsPSB-III Simulation-Guided Peptide Screening (Dataset 1)

Computational input files, force-field topologies, ROSIE FlexPepDock scouting tables, UniProt motif-screening code, and Python/R analysis scripts supporting the human collagen prolyl 4-hydroxylase alpha(III) peptide-substrate-binding domain (**HsPSB-III**, UniProt: `Q7Z4N8`, PDB: `[XXXX]`) manuscript.

> **Archival Data (Zenodo):** Heavy trajectory files (solvent-stripped `.xtc`, `.tpr`), full `gmx_MMPBSA` outputs, ROSIE PDB models, and AlphaFold 3 JSONs are archived at Zenodo: `https://doi.org/10.5281/zenodo.[XXXXXXX]`.

## Repository Layout
- `01_md_inputs/` — GROMACS 2026.2 `.mdp` files, topologies (`topol.top`, `.itp`), index files, SLURM scripts, and starting coordinates for all 16 unique systems (2 apo controls, 6 ITC-panel 9-mers, 2 negative controls, 3 engineered PEG-core probes, 3 pre-order peptides).
- `02_rosie_flexpepdock/` — ROSIE FlexPepDock top-10 and filtered score tables (`11 June 2026`).
- `03_uniprot_motif_screen/` — `suspect_hunter.py` motif scanner (paired with reviewed human Swiss-Prot ECM/secreted FASTA downloaded `12 June 2026`, 2,143 entries).
- `04_analysis_and_figures/` — `Full_Analysis_v2.ipynb`, harvested trajectory/MM-PBSA summary tables, R plotting scripts (`plot_FigS1_MD_retention_v3.R`, `plot_FigS2_MMPBSA_bw_v2.R`), and Supplementary Figures S1–S2.
- `05_alphafold3_benchmark/` — AlphaFold 3 Web Server ITC benchmark JSONs (`13 July 2026`).
- `SHA256SUMS.txt` — File integrity checksums.

## Software Stack
- **MD Engine:** GROMACS `2026.2` (mixed precision, CPU `AVX_512`, `GCC 15.2.0`, `FFTW 3.3.10`, Zenodo `10.5281/zenodo.20037885`)
- **Force Field / Solvent:** `AMBER ff19SB` + 4-point `OPC` water (`ions_opc.itp`)
- **MM-PBSA / Conversion:** `gmx_MMPBSA v1.5.0.3` (`MMPBSA.py v16.0`), `ParmEd 4.2.2`
- **Python / Analysis:** `Python 3.8.20` (`NumPy 1.24.4`, `Pandas 1.5.3`, `Matplotlib 3.5.1`, `Seaborn 0.13.2`, `SciPy 1.5.3`, `MDAnalysis 2.4.3`)
- **R / Plotting:** `tidyverse`, `patchwork`, `svglite`

## License
- **Code** (`.py`, `.R`, `.sh`, `.ipynb`): MIT License
- **Data & Parameter Files** (`.mdp`, `.tsv`, `.csv`, `.pdb`, figures): CC-BY-4.0
