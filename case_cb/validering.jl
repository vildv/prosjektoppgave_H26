# VALIDERING: kjører den opprinnelige modellen (modell/7node.jl + modell/optimering.jl)
# for NOD, ATC og FB, og sammenligner markedskostnad, reguleringskostnad og totalkostnad.
# Her brukes IKKE funksjoner.jl, så resultatene kan brukes til å sjekke case_cb.jl.
#
# Tallene hentes fra modell/variabler.jl, men kritiske linjer (LInd) og kapasiteter (FLMax)
# settes i case_cb/variabler_cb.jl. Endre dem der for å validere et bestemt case i case_cb.jl,
# og sammenlign FB-kolonnen med tilsvarende rad i case_cb_resultater.xlsx.
# NB: ATC bruker de tre snittene mellom sonene og gir bare mening når LInd = [4 8 9].

MODELL       = joinpath(@__DIR__, "..", "modell")
variabler_overstyring = joinpath(@__DIR__, "variabler_cb.jl")   # leses av 7node.jl etter variabler.jl
markedstyper = ["NOD", "ATC", "FB"]
res = Dict()

for ct in markedstyper
    global CType_valg = ct
    # ATC er bygd på tre snitt (AA i ptdf.jl), så den hoppes over for andre CB-sett
    include(joinpath(MODELL, "variabler.jl"))
    include(variabler_overstyring)
    if ct == "ATC" && vec(LInd) != [4, 8, 9]
        println("\nHopper over ATC: LInd = ", vec(LInd), " (ATC krever LInd = [4 8 9])")
        continue
    end
    println("\n==================== ", ct, " ====================")
    include(joinpath(MODELL, "optimering.jl"))
    res[ct] = (marked = objective_value(M), regulering = objective_value(R), total = tot_kostnad)
end
CType_valg = nothing              # så modellfilene bruker variabler.jl som vanlig neste gang
variabler_overstyring = nothing

# ----------------------- Tabell -----------------------
r(x) = lpad(round(x, digits = 3) + 0.0, 12)
kjort = [c for c in markedstyper if haskey(res, c)]

println("\n\n==================== VALIDERING ====================")
println("LInd (CB) = ", vec(LInd), "   FLMax = ", vec(FLMax), "   påslag = ", paslag, "\n")
println(rpad("", 20), join([lpad(c, 12) for c in kjort]))
println(rpad("Markedskostnad", 20),     join([r(res[c].marked)     for c in kjort]))
println(rpad("Reguleringskostnad", 20), join([r(res[c].regulering) for c in kjort]))
println(rpad("Total kostnad", 20),      join([r(res[c].total)      for c in kjort]))
if haskey(res, "NOD")
    println(rpad("Total − NOD", 20),    join([r(res[c].total - res["NOD"].total) for c in kjort]))
end
