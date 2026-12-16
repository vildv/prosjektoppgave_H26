# NY KOSTNADSMODELL FOR REGULERING:
#   Regulering deles i opp (δ⁺ ≥ 0) og ned (δ⁻ ≥ 0), med P_n - P⁰_n = δ⁺_n - δ⁻_n.
#   Målfunksjon: min Σ C_opp·δ⁺ - Σ C_ned·δ⁻  -> oppregulering koster, nedregulering sparer.
#   Med paslag = 0 (C_opp = C_ned = MC) blir marked + regulering lik NOD-kostnaden.
#   Reguleringskostnaden kan bli negativ (regulering sparer penger).
#
# Sjekker flaskehals på hver av de 9 linjene i 7node.jl, én om gangen,
# for flere kapasiteter, og lagrer alle resultater i en Excel-fil.
#
# For hver kapasitet K og hver linje l:
#   - linje l får kapasiteten K, alle andre linjer har fri flyt
#   - snittkapasitet (FIMax) følger linjene mellom sonene (LInd = 4, 8, 9):
#       tester vi linje 4, 8 eller 9 får tilsvarende snitt kapasitet K, ellers er snittene frie
#   - markedet klareres med valgt markedstype (ATC/FB/NOD), som i 7node.jl
#   - deretter spesialregulering (redispatch), som i optimering.jl
#   - total kostnad = markedskostnad + reguleringskostnad
#
# To referanser for "optimal objektverdi":
#   obj_ref  = billigste produksjon uten noen flaskehals (alle linjer åpne)
#   obj_nod  = nodeprising med flaskehals på linje l (beste mulige løsning gitt flaskehalsen)
#
# Krever pakkene XLSX og DataFrames:  import Pkg; Pkg.add(["XLSX", "DataFrames"])


#Forskningsspørsmål: Hva koster det når flaskehalsen sitter på ulike linjer, og hvordan håndterer ATC, FB og NOD det?


using JuMP
using HiGHS
import MathOptInterface as MOI
using DataFrames
using XLSX

# Henter data (MC, PMax, Load, FLMax, FIMax, LInd, NB, NL, NA, NI, paslag) fra variabler.jl
# og nettet (PTDF, PTDFa, AA, N2A, TOPO) fra ptdf.jl. Endre tallene i modell/variabler.jl.
MODELL = joinpath(@__DIR__, "..", "modell")
include(joinpath(MODELL, "variabler.jl"))
include(joinpath(MODELL, "ptdf.jl"))

# --- Påslag og filnavn (PASLAG kan settes av en kjørefil; ellers brukes paslag fra variabler.jl) ---
paslag       = @isdefined(PASLAG) ? PASLAG : paslag
navn_paslag  = paslag == 0 ? "uten_påslag" : "med_påslag"
tekst_paslag = paslag == 0 ? "uten påslag" : "med påslag ($(round(Int, 100*paslag)) %)"
MAPPE        = @__DIR__

# ---------------- Innstillinger ----------------
kap_liste    = [1.0, 2.0, 3.0, 4.0, 5.0]  # kapasiteter som testes på linjen med flaskehals
                                          # tom liste [] => bruker FLMax[l] fra variabler.jl
Fri          = 100.0                      # kapasitet på linjer med fri flyt (total last er 40 MW)
markedstyper = ["ATC", "FB", "NOD"]       # hvilke markedsmodeller som testes
koble_FIMax  = true                       # true:  snitt i følger linje LInd[i] (4, 8, 9)
                                          # false: FIMax fra variabler.jl brukes i alle tester
vis_detaljer = false                      # skriv ut full tabell for hver kapasitet
C_opp        = MC .* (1 + paslag)  # pris for oppregulering
C_ned        = MC .* (1 - paslag)  # det som spares ved nedregulering
excel_fil    = "$(MAPPE)/flaskehals_resultater_$(navn_paslag).xlsx"  # hvor Excel-filen lagres
# ------------------------------------------------


# Markedsklarering marked(CType, FL, FI) og spesialregulering regulering(p0, FL)
include(joinpath(MODELL, "funksjoner.jl"))


# Kapasiteter når bare linje l har kapasitet K (l = 0 betyr ingen flaskehals)
function linjekapasiteter(l, K)
    FL = fill(Fri, NL)
    if l > 0
        FL[l] = K
    end
    FI = koble_FIMax ? [FL[LInd[i]] for i=1:NI] : Float64.(vec(FIMax))
    return FL, FI
end


# Kjører alle 9 linjer for én markedstype og én kapasitet (K = nothing => FLMax[l])
function kjor_linjer(CType, K, obj_ref)
    rader = NamedTuple[]
    for l = 1:NL
        Kl = K === nothing ? Float64(FLMax[l]) : K
        FL, FI = linjekapasiteter(l, Kl)

        _, obj_nod, _ = marked("NOD", FL, FI)
        p0, obj_M, pris = marked(CType, FL, FI)
        if p0 === nothing
            nanB = fill(NaN, NB); nanL = fill(NaN, NL)
            push!(rader, (linje=l, kap=Kl, FL=FL, FI=FI, obj_M=NaN, obj_R=NaN, tot=NaN, obj_nod=obj_nod,
                          diff_ref=NaN, diff_nod=NaN, pris=nanB, p0=nanB, pR=nanB, reg=nanB, opp_MW=NaN, ned_MW=NaN,
                          f0=nanL, f1=nanL))
            continue
        end
        pR, obj_R, opp, ned, f0, f1 = regulering(p0, FL)
        tot = obj_M + obj_R
        push!(rader, (linje=l, kap=Kl, FL=FL, FI=FI, obj_M=obj_M, obj_R=obj_R, tot=tot, obj_nod=obj_nod,
                      diff_ref=tot - obj_ref, diff_nod=tot - obj_nod, pris=pris, p0=p0, pR=pR, reg=opp .- ned, opp_MW=sum(opp), ned_MW=sum(ned),
                      f0=f0, f1=f1))
    end
    return rader
end

r2(x) = round(x, digits=2)

function skriv_detaljer(CType, K, rader)
    println("---- ", CType, ", kapasitet = ", K === nothing ? "FLMax" : K, " ----")
    println(rpad("Linje",7), rpad("Kap",6), rpad("Marked",10), rpad("Regul.",10), rpad("Total",10),
            rpad("Nodal opt",11), rpad("Diff ref",10), rpad("Diff nod",10), "Flyt l før -> etter")
    for r in rader
        println(rpad(r.linje,7), rpad(r.kap,6), rpad(r2(r.obj_M),10), rpad(r2(r.obj_R),10),
                rpad(r2(r.tot),10), rpad(r2(r.obj_nod),11), rpad(r2(r.diff_ref),10),
                rpad(r2(r.diff_nod),10), r2(r.f0[r.linje]), " -> ", r2(r.f1[r.linje]))
    end
    println()
end

verst(rader, felt) = begin
    g = filter(r -> !isnan(getfield(r, felt)), rader)
    isempty(g) && return nothing
    v = g[argmax([getfield(r, felt) for r in g])]
    getfield(v, felt) <= 1e-6 ? nothing : v      # ingen avvik => ingen "verst"
end


# ---------------- Kjøring ----------------
FL0, FI0 = linjekapasiteter(0, Fri)
_, obj_ref, _ = marked("NOD", FL0, FI0)
println("\nOptimal objektverdi uten flaskehals (obj_ref): ", r2(obj_ref))
println("Kapasiteter som testes: ", isempty(kap_liste) ? "FLMax fra variabler.jl = $(FLMax)" : kap_liste)
println("FIMax: ", koble_FIMax ? "følger linje 4, 8, 9" : FIMax, "\n")

Kliste = isempty(kap_liste) ? [nothing] : kap_liste

# resultater[(CType, K)] = rader
resultater = Dict{Tuple{String,Any}, Vector{NamedTuple}}()

for CType in markedstyper
    for K in Kliste
        rader = kjor_linjer(CType, K, obj_ref)
        resultater[(CType, K)] = rader
        vis_detaljer && skriv_detaljer(CType, K, rader)
    end
end


# ---------------- Oppsummering i terminalen ----------------
# Matrise per markedstype: rader = linjer, kolonner = kapasiteter
for (felt, tekst) in [(:diff_ref, "Avvik fra optimum uten flaskehals (diff_ref)"),
                      (:diff_nod, "Avvik fra nodalt optimum med flaskehals (diff_nod)")]
    println("================ ", tekst, " ================")
    for CType in markedstyper
        println("-- ", CType, " --")
        print(rpad("Linje", 7))
        for K in Kliste
            print(rpad(K === nothing ? "FLMax" : "K=$(K)", 10))
        end
        println()
        for l = 1:NL
            print(rpad(l, 7))
            for K in Kliste
                print(rpad(r2(getfield(resultater[(CType, K)][l], felt)), 10))
            end
            println()
        end
        print(rpad("Verst", 7))
        for K in Kliste
            v = verst(resultater[(CType, K)], felt)
            print(rpad(v === nothing ? "-" : "L$(v.linje)", 10))
        end
        println("\n")
    end
end


# ---------------- Lagring til Excel ----------------
# NaN (ikke løsbart) skrives som tom celle
ut(x) = (x isa Real && isnan(x)) ? missing : x

# Ark 1 "Oversikt": én rad per scenario med kostnadene
# Ark 2 "Detaljer": én rad per scenario med alt optimering.jl skriver ut
#                   (priser, produksjon før/etter, regulering, flyt før/etter, endring i flyt)
# Ark 3 "Verst":    verste linje per markedstype og kapasitet
# Ark 4 "Info":     inndata og innstillinger
oversikt = DataFrame()
detaljer = DataFrame()
verst_df = DataFrame()

for CType in markedstyper, K in Kliste
    rader = resultater[(CType, K)]
    for r in rader
        push!(oversikt, (Markedstype = CType, Linje = r.linje, Kapasitet = r.kap,
                         Markedskostnad = ut(r.obj_M), Reguleringskostnad = ut(r.obj_R),
                         Regulert_opp_MW = ut(r.opp_MW), Regulert_ned_MW = ut(r.ned_MW),
                         Total_kostnad = ut(r.tot), Nodal_optimum = ut(r.obj_nod),
                         Optimum_uten_flaskehals = obj_ref,
                         Diff_ref = ut(r.diff_ref), Diff_nod = ut(r.diff_nod),
                         Flyt_linje_for = ut(r.f0[r.linje]), Flyt_linje_etter = ut(r.f1[r.linje]));
              promote = true)

        rad = Dict{String,Any}("Markedstype" => CType, "Linje" => r.linje, "Kapasitet" => r.kap,
                               "Markedskostnad" => ut(r.obj_M), "Reguleringskostnad" => ut(r.obj_R),
                               "Total_kostnad" => ut(r.tot))
        for n = 1:NB
            rad["Pris_node$(n)"]            = ut(r.pris[n])
            rad["Prod_for_node$(n)"]        = ut(r.p0[n])
            rad["Prod_etter_node$(n)"]      = ut(r.pR[n])
            rad["Regulering_node$(n)"]      = ut(r.reg[n])     # + opp / − ned
        end
        for l = 1:NL
            rad["Flyt_for_L$(l)"]           = ut(r.f0[l])
            rad["Flyt_etter_L$(l)"]         = ut(r.f1[l])
            rad["Endring_flyt_L$(l)"]       = ut(r.f1[l] - r.f0[l])
            rad["FL_L$(l)"]                 = r.FL[l]
        end
        push!(detaljer, rad; cols = :union)
    end

    for (felt, navn) in [(:diff_ref, "Diff_ref"), (:diff_nod, "Diff_nod")]
        v = verst(rader, felt)
        push!(verst_df, (Markedstype = CType, Kapasitet = K === nothing ? "FLMax" : string(K),
                         Mal = navn, Verste_linje = v === nothing ? "-" : string(v.linje),
                         Avvik = v === nothing ? 0.0 : getfield(v, felt)))
    end
end

# Fast kolonnerekkefølge i "Detaljer"
kolonner = ["Markedstype", "Linje", "Kapasitet", "Markedskostnad", "Reguleringskostnad", "Total_kostnad"]
append!(kolonner, ["Pris_node$(n)"       for n=1:NB])
append!(kolonner, ["Prod_for_node$(n)"   for n=1:NB])
append!(kolonner, ["Prod_etter_node$(n)" for n=1:NB])
append!(kolonner, ["Regulering_node$(n)" for n=1:NB])
append!(kolonner, ["Flyt_for_L$(l)"      for l=1:NL])
append!(kolonner, ["Flyt_etter_L$(l)"    for l=1:NL])
append!(kolonner, ["Endring_flyt_L$(l)"  for l=1:NL])
append!(kolonner, ["FL_L$(l)"            for l=1:NL])
detaljer = detaljer[:, kolonner]

info = DataFrame(Parameter = String[], Verdi = String[])
push!(info, ("MC", string(vec(MC))))
push!(info, ("PMax", string(vec(PMax))))
push!(info, ("Load", string(vec(Load))))
push!(info, ("FLMax (variabler.jl)", string(vec(FLMax))))
push!(info, ("FIMax (variabler.jl)", string(vec(FIMax))))
push!(info, ("Linjer mellom soner (LInd)", string(vec(LInd))))
push!(info, ("Kapasiteter testet", isempty(kap_liste) ? "FLMax" : string(kap_liste)))
push!(info, ("Kapasitet fri flyt", string(Fri)))
push!(info, ("koble_FIMax", string(koble_FIMax)))
push!(info, ("Påslag regulering", string(paslag)))
push!(info, ("Last", string(vec(Load))))
push!(info, ("Regulering", "opp koster C_opp, ned sparer C_ned"))
push!(info, ("Optimum uten flaskehals", string(obj_ref)))
push!(info, ("Pris for ATC/FB", "Prisen i området noden tilhører"))

XLSX.writetable(excel_fil,
                "Oversikt" => oversikt,
                "Detaljer" => detaljer,
                "Verst"    => verst_df,
                "Info"     => info;
                overwrite = true)

println("Resultater lagret i: ", excel_fil)
