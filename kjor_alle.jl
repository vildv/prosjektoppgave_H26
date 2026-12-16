# KJØR ALLE: kjører alle filene i bruk_denne i riktig rekkefølge.
# Case-filene lager Excel-filene som plottene leser, så de må kjøres først.
# Påslag og andre tall endres i modell/variabler.jl (CB-validering: case_cb/variabler_cb.jl).
#
# Første kjøring i en ny Julia-økt tar litt tid (pakkene lastes og kompileres).

# NB: unike navn, så de ikke overskrives av skriptene (case_flaskehals_alle_linjer.jl bruker f.eks. MAPPE)
KJOR_ALLE_MAPPE = @__DIR__

KJOR_ALLE_SKRIPT = [
    # --- Oversikt over PTDF og valg av CB ---
    "modell/vis_ptdf.jl",

    # --- Base case: NOD, ATC og FB side om side ---
    "case_base/sammenligning_base_case.jl",

    # --- Flaskehals-casene (lager Excel-filer i case_flaskehals) ---
    "case_flaskehals/case_flaskehals_alle_linjer.jl",
    "case_flaskehals/case_marked_vs_regulering.jl",
    "visualisering/plot_varmekart.jl",                  # leser Excel fra case_flaskehals_alle_linjer.jl
    "visualisering/plot_varmekart_flyt.jl",             # leser Excel fra case_flaskehals_alle_linjer.jl
    "visualisering/plot_varmekart_redispatch.jl",       # leser Excel fra case_flaskehals_alle_linjer.jl

    # --- CB-casen (lager Excel-fil i case_cb) ---
    "case_cb/case_cb.jl",
    "case_cb/visualisering/plot_cb_kostnader.jl",       # leser Excel fra case_cb.jl
    "case_cb/visualisering/plot_cb_flyt.jl",

    # --- Validering med den opprinnelige modellen (7node.jl + optimering.jl) ---
    "case_cb/validering.jl",                            # bruker LInd og FLMax fra case_cb/variabler_cb.jl
]

for kjor_alle_fil in KJOR_ALLE_SKRIPT
    println("\n\n############ Kjører ", kjor_alle_fil, " ############")
    include(joinpath(KJOR_ALLE_MAPPE, kjor_alle_fil))
end

println("\n\nFerdig! Resultater (Excel og figurer) ligger i case_flaskehals, case_cb og visualisering-mappene.")
