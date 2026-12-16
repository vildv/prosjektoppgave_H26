# CASE: HVOR MYE AV FLASKEHALSHÅNDTERINGEN BØR LIGGE I MARKEDET?
#
# Det fysiske nettet har kapasitetene i variabler.jl (FLMax). Markedet (ATC/FB) får derimot
# kapasiteten K på de kritiske linjene (FIMax = K):
#   - K = fysisk grense (3 MW): markedet tar hensyn til flaskehalsene selv
#   - K stor (f.eks. 100 MW):   nesten fri flyt i day-ahead, alt må løses i spesialreguleringen
# For hver K og hvert påslag beregnes markedskostnad, regulert volum, reguleringskostnad og
# total kostnad, og det sammenlignes med nodal løsning (NOD) – beste mulige løsning gitt nettet.
#
# Krever pakkene XLSX og DataFrames:  import Pkg; Pkg.add(["XLSX", "DataFrames"])




#Forskningsspørsmål:Er det billigere å håndtere flaskehalser i markedet eller i spesialreguleringen?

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
K_marked     = [3.0, 4.0, 5.0, 7.5, 10.0, 15.0, 100.0]   # kapasitet markedet får på de kritiske linjene
paslag_liste = [0.0, 0.1, 0.2]                            # påslag på reguleringskostnad
markedstyper = ["ATC", "FB"]
FL_fysisk    = Float64.(vec(FLMax))                       # det fysiske nettet (fra variabler.jl)
excel_fil    = joinpath(@__DIR__, "marked_vs_regulering_resultater.xlsx")
# ------------------------------------------------

# Referanse: nodal løsning i det fysiske nettet
_, obj_nod, _ = marked("NOD", FL_fysisk, FL_fysisk[vec(LInd)])

df = DataFrame()
for pas in paslag_liste, CType in markedstyper, K in K_marked
    p0, obj_M, _ = marked(CType, FL_fysisk, fill(K, NI))
    pR, obj_R, opp, ned, f0, f1 = regulering(p0, FL_fysisk; Copp = MC .* (1 + pas), Cned = MC .* (1 - pas))
    overlast = sum(max.(abs.(f0) .- FL_fysisk, 0.0))      # samlet overlast etter markedet
    push!(df, (Paslag = pas, Markedstype = CType, K_marked = K,
               Markedskostnad = obj_M, Overlast_MW = overlast, Regulert_volum_MW = sum(opp),
               Reguleringskostnad = obj_R, Total_kostnad = obj_M + obj_R,
               NOD_kostnad = obj_nod, Diff_NOD = obj_M + obj_R - obj_nod))
end


# ---------------- Utskrift ----------------
r2(x) = lpad(round(x, digits = 2) + 0.0, 11)
println("\nNodal løsning i det fysiske nettet (NOD): ", round(obj_nod, digits = 2))
println("Fysiske linjegrenser (FLMax): ", vec(FLMax), "\n")
for pas in paslag_liste, CType in markedstyper
    println("---- ", CType, ", påslag = ", round(Int, 100*pas), " % ----")
    println(rpad("K marked", 10), lpad("Marked", 11), lpad("Overlast", 11), lpad("Reg.volum", 11),
            lpad("Reg.kost", 11), lpad("Total", 11), lpad("Diff NOD", 11))
    for r in eachrow(df[(df.Paslag .== pas) .& (df.Markedstype .== CType), :])
        println(rpad(r.K_marked, 10), r2(r.Markedskostnad), r2(r.Overlast_MW), r2(r.Regulert_volum_MW),
                r2(r.Reguleringskostnad), r2(r.Total_kostnad), r2(r.Diff_NOD))
    end
    println()
end


# ---------------- Lagring ----------------
info = DataFrame(Parameter = ["MC", "PMax", "Load", "FLMax (fysisk)", "Kritiske linjer (LInd)",
                              "K_marked", "Påslag", "Regulering"],
                 Verdi = [string(vec(MC)), string(vec(PMax)), string(vec(Load)), string(vec(FLMax)),
                          string(vec(LInd)), string(K_marked), string(paslag_liste),
                          "opp koster MC·(1+påslag), ned sparer MC·(1−påslag)"])
XLSX.writetable(excel_fil, "Resultater" => df, "Info" => info; overwrite = true)
println("Resultater lagret i: ", excel_fil)
