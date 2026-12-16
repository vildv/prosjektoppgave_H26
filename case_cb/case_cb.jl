# CASE: VALG AV KRITISKE LINJER (CB) I FLYTBASERT MARKEDSKLARERING
# Inspirert av 6-bus-eksempelet i Bjørndal (2018), "FBMC in the European Electricity Market".
#
# Alt i 7-node-systemet holdes uendret (variabler.jl + ptdf.jl). Bare hvilke linjer som er
# CB i FB-markedet endres. For hvert CB-sett:
#   1) PTDFa regnes ut på nytt med ptdf.jl for de valgte linjene (samme flate GSK som ellers)
#   2) FB-markedet klareres med kapasitet FLMax på hver CB
#   3) spesialregulering mot det fysiske nettet (alle linjer, FLMax)
# Resultatet sammenlignes med nodal løsning (NOD), som er beste mulige løsning gitt nettet.
#
# NB: Interne linjer (2 og 6) har 100 MW i base case og binder aldri.
# I scenariet "Kun CB-linjene = 3 MW" følger nettet CB-settet (CB-linjene 3 MW, resten 100 MW). For at det skal ha noe
# å si å ta dem med som CB, kjøres casene også for nett der linje 2 eller 6 har lav kapasitet.
#
# Krever pakkene XLSX og DataFrames:  import Pkg; Pkg.add(["XLSX", "DataFrames"])

using JuMP
using HiGHS
import MathOptInterface as MOI
using DataFrames
using XLSX

MODELL = joinpath(@__DIR__, "..", "modell")
include(joinpath(MODELL, "variabler.jl"))
include(joinpath(MODELL, "ptdf.jl"))
include(joinpath(MODELL, "funksjoner.jl"))     # marked(CType, FL, FI) og regulering(p0, FL)

# ---------------- Innstillinger ----------------
cb_sett = [("1: CB = {4,8,9} (base case)",   [4, 8, 9]),
           ("2: CB = {4,9} (uten linje 8)",  [4, 9]),
           ("3: CB = {4,8,9,2} (+ intern linje i sone 1)", [4, 8, 9, 2]),
           ("4: CB = {4,8,9,6} (+ intern linje i sone 2)", [4, 8, 9, 6]),
           # "Leave-one-out": én grenselinje fjernes om gangen (CB = {4,9} over er uten linje 8)
           ("5: CB = {8,9} (uten linje 4)",  [8, 9]),
           ("6: CB = {4,8} (uten linje 9)",  [4, 8])]

# Fysiske nett som testes: (navn, endringer i FLMax i forhold til variabler.jl)
# Spesialtilfellet :kun_cb betyr at nettet følger CB-settet: CB-linjene har kap_cb MW,
# alle andre linjer har kap_fri MW (f.eks. CB {4,9}: bare linje 4 og 9 har 3 MW, også linje 8 har 100 MW)
nett_scenarier = [("Base (FLMax fra variabler.jl)", Dict{Int,Float64}()),
                  ("Linje 2 = 3 MW",                 Dict(2 => 3.0)),
                  ("Linje 6 = 3 MW",                 Dict(6 => 3.0)),
                  ("Kun CB-linjene = 3 MW",          :kun_cb)]
kap_cb  = 3.0      # kapasitet på CB-linjene i :kun_cb
kap_fri = 100.0    # kapasitet på alle andre linjer i :kun_cb

C_opp     = MC .* (1 + paslag)      # paslag fra variabler.jl
C_ned     = MC .* (1 - paslag)
excel_fil = joinpath(@__DIR__, "case_cb_resultater.xlsx")
# ------------------------------------------------

LInd_base, NI_base = LInd, NI

# Setter CB-settet og regner PTDFa på nytt med ptdf.jl (samme flate GSK som ellers)
function sett_cb!(cb)
    global LInd = reshape(cb, 1, :)
    global NI   = length(cb)
    redirect_stdout(() -> include(joinpath(MODELL, "ptdf.jl")), devnull)
end

df = DataFrame()
# Fysisk nett for et nett-scenario og et CB-sett
function lag_nett(endring, cb)
    if endring === :kun_cb
        FL = fill(kap_fri, NL)
        FL[cb] .= kap_cb
    else
        FL = Float64.(vec(FLMax))
        for (l, K) in endring
            FL[l] = K
        end
    end
    return FL
end

for (nett_navn, endring) in nett_scenarier
    for (cb_navn, cb) in cb_sett
        FL = lag_nett(endring, cb)
        _, obj_nod, _ = marked("NOD", FL, Float64[])     # NOD i dette fysiske nettet
        sett_cb!(cb)
        p0, obj_M, pris = marked("FB", FL, FL[cb])
        pR, obj_R, opp, ned, f0, f1 = regulering(p0, FL)

        # Flyt på CB-ene: slik FB-markedet estimerer den (sone-PTDF) og fysisk (node-PTDF)
        NP     = [sum(p0[n] - Load[n] for n = 1:NB if N2A[n] == a) for a = 1:NA]
        f_est  = [sum(PTDFa[i,a]*NP[a] for a = 1:NA) for i = 1:NI]
        over   = [l for l = 1:NL if abs(f0[l]) > FL[l] + 1e-6]

        push!(df, (Nett = nett_navn, CB_sett = cb_navn, CB = string(cb),
                   Markedskostnad = obj_M, Reguleringskostnad = obj_R, Total_kostnad = obj_M + obj_R,
                   NOD_kostnad = obj_nod, Diff_NOD = obj_M + obj_R - obj_nod,
                   Regulert_volum_MW = sum(opp),
                   Overlast_etter_marked = isempty(over) ? "ingen" : string(over),
                   Pris_sone1 = pris[findfirst(==(1), vec(N2A))],
                   Pris_sone2 = pris[findfirst(==(2), vec(N2A))],
                   Pris_sone3 = pris[findfirst(==(3), vec(N2A))],
                   Flyt_CB_estimert_FB = string(round.(f_est, digits = 3)),
                   Flyt_CB_fysisk      = string(round.(f0[cb], digits = 3)),
                   Kapasitet_CB        = string(FL[cb])))
    end
end

# Tilbake til CB-ene i variabler.jl, så andre filer i samme økt ikke påvirkes
sett_cb!(vec(LInd_base))


# ---------------- Utskrift ----------------
r2(x) = lpad(round(x, digits = 2) + 0.0, 10)
println("\nPåslag på regulering: ", round(Int, 100*paslag), " %")
for (nett_navn, _) in nett_scenarier
    d = df[df.Nett .== nett_navn, :]
    println("\n==== Nett: ", nett_navn, " ====")
    println(rpad("", 46), lpad("Marked", 10), lpad("Reg.kost", 10), lpad("Total", 10), lpad("NOD", 10),
            lpad("Diff NOD", 10), lpad("Reg.vol", 10), "   Overlast etter marked")
    for r in eachrow(d)
        println(rpad(r.CB_sett, 46), r2(r.Markedskostnad), r2(r.Reguleringskostnad), r2(r.Total_kostnad),
                r2(r.NOD_kostnad), r2(r.Diff_NOD), r2(r.Regulert_volum_MW), "   ", r.Overlast_etter_marked)
    end
    println("\n", rpad("Flyt på CB-ene etter markedet", 46), "  estimert av FB  |  fysisk")
    for r in eachrow(d)
        println(rpad(r.CB_sett, 46), "  ", r.Flyt_CB_estimert_FB, "  |  ", r.Flyt_CB_fysisk)
    end
end


# ---------------- Lagring ----------------
info = DataFrame(Parameter = ["MC", "PMax", "Load", "FLMax (variabler.jl)", "Påslag", "GSK", "Regulering"],
                 Verdi = [string(vec(MC)), string(vec(PMax)), string(vec(Load)), string(vec(FLMax)),
                          string(paslag), "flat (lik vekt på alle noder i sonen)",
                          "opp koster MC·(1+påslag), ned sparer MC·(1−påslag)"])
XLSX.writetable(excel_fil, "Resultater" => df, "Info" => info; overwrite = true)
println("\nResultater lagret i: ", excel_fil)
