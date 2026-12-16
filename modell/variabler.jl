# VARIABLER OG PARAMETRE
# Alle tall som brukes i modellen samles her. Endre verdiene i denne filen,
# så henter 7node.jl dem automatisk. (Nettets topologi, dvs. hvilke noder linjene
# kobler sammen og hvilken sone nodene ligger i, er definert i ptdf.jl.)

# --- Størrelse på systemet ---
NB   = 7            # antall noder
NL   = 9            # antall linjer
NA   = 3            # antall soner
NI   = 3            # antall kritiske linjer (CNE) i FB
LInd = [4 8 9]      # hvilke linjer som er kritiske – FB ser bare på disse

# --- Produksjon og last per node (node 1–7) ---
MC   = [16 26 36 14 24 34 35]       # marginalkostnad
PMax = [10 10 100 10 10 100 100]    # maks produksjon [MW]
Load = [0 0 5 5 5 5 19]             # last [MW] 

# --- Linjekapasiteter (linje 1–9) ---
FLMax = [100 100 100 3 100 100 100 3 3]   # fysisk kapasitet [MW]
FIMax = FLMax[LInd]                        # kapasitet på de kritiske linjene (brukes i FB og ATC)
#FIMax = [FLMax[4] FLMax[8] FLMax[9]]

# --- Markedsklarering ---
CType = "FB"       # "NOD", "ATC" eller "FB"

# --- Spesialregulering ---
paslag = 0.1        # påslag på reguleringskostnad: C_opp = MC·(1+paslag), C_ned = MC·(1−paslag)
