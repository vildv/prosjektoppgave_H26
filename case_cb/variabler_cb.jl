# VARIABLER FOR CB-VALIDERING
# Leses ETTER modell/variabler.jl når validering.jl kjøres, og erstatter verdiene der.
# Alt som ikke står her (MC, PMax, Load, påslag, ...) hentes fra modell/variabler.jl.

# --- Kritiske linjer (CB) som FB-markedet tar hensyn til ---
LInd = [4 8 9]        # f.eks. [4 8 9], [4 9], [4 8 9 2] eller [4 8 9 6]
NI   = length(LInd)     # antall CB-er (regnes ut automatisk)

# --- Fysisk kapasitet per linje (linje 1–9) [MW] ---
FLMax = [100 100 100 3 100 100 100 3 3]
#  Nett-scenariene i case_cb.jl:
#   Base:            [100 100 100 3 100 100 100 3 3]
#   Linje 2 = 3 MW:  [100   3 100 3 100 100 100 3 3]
#   Linje 6 = 3 MW:  [100 100 100 3 100   3 100 3 3]
#   Kun CB-linjene:  3 MW på linjene i LInd, 100 MW på resten

FIMax = FLMax[LInd]     # grense i markedet på hver CB = fysisk kapasitet (regnes ut automatisk)
