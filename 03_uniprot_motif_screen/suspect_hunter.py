import urllib.request
import re

# The "Usual Suspects" UniProt IDs
suspects = {
    "COL18A1 (Placenta/Tumor, Endostatin Precursor)": "P39060",
    "COL15A1 (Placenta/Tumor Basement Membrane)": "P39059",
    "COL4A1 (Primary Placental Barrier)": "P02462",
    "Adiponectin (Liver Metabolic Hormone)": "Q15848",
    "C1QA (Macrophage/Tumor Immune Complement)": "P02745"
}

# The Motifs we mathematically proved bind to Isoform III
motifs = {
    "Polar Hook (Serine)": r"(GSP|GPS)",
    "Electrostatic Hook (Aspartate)": r"(GDP|GPD)",
    "Hydrophobic Seal (Valine)": r"(GVP|GPV)"
}

print("Hunting for Isoform III Substrates...\n")

for name, uniprot_id in suspects.items():
    url = f"https://rest.uniprot.org/uniprotkb/{uniprot_id}.fasta"
    try:
        # Download the FASTA sequence directly from UniProt
        req = urllib.request.Request(url)
        with urllib.request.urlopen(req) as response:
            fasta_data = response.read().decode('utf-8')
            
            # Remove the first line (header) and join the sequence into one long string
            sequence = "".join(fasta_data.split('\n')[1:])
            
            print(f"--- {name} (Length: {len(sequence)} aa) ---")
            
            found_any = False
            for motif_name, pattern in motifs.items():
                matches = [m.start() for m in re.finditer(pattern, sequence)]
                
                if matches:
                    found_any = True
                    print(f"  [!] Found {motif_name} '{pattern}': {len(matches)} times.")
                    
                    # Show the context (10 amino acids before and after) to look for hinges!
                    for pos in matches[:3]:  # Print first 3 to keep terminal clean
                        start = max(0, pos - 10)
                        end = min(len(sequence), pos + 13)
                        context = sequence[start:end]
                        # Bracket the specific motif so it's easy to see
                        motif_len = 3
                        highlight = context[:pos-start] + f"[{context[pos-start:pos-start+motif_len]}]" + context[pos-start+motif_len:]
                        print(f"      Residue {pos+1}: ...{highlight}...")
                    
                    if len(matches) > 3:
                         print(f"      ... and {len(matches) - 3} more.")
            if not found_any:
                 print("  [-] No target motifs found.")
            print("\n")
            
    except Exception as e:
        print(f"Failed to fetch {name}: {e}\n")
