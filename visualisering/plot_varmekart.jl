using Plots
# Marger og skriftstørrelser, så tittel og aksetitler ikke blir kuttet
default(left_margin = 10Plots.mm, right_margin = 5Plots.mm, top_margin = 6Plots.mm,
        bottom_margin = 10Plots.mm, titlefontsize = 11, guidefontsize = 10)
using XLSX
using DataFrames

# Varmekart: avvik fra nodalt optimum (Diff_nod) for alle linjer og kapasiteter,
# ett panel per markedstype. Felles fargeskala så panelene kan sammenlignes.

# Leser resultatene fra case_flaskehals/case_flaskehals_alle_linjer.jl
# --- Påslag og filnavn (paslag fra modell/variabler.jl, eller PASLAG hvis den er satt av en kjørefil) ---
include(joinpath(@__DIR__, "..", "modell", "variabler.jl"))
paslag       = @isdefined(PASLAG) ? PASLAG : paslag
navn_paslag  = paslag == 0 ? "uten_påslag" : "med_påslag"
tekst_paslag = paslag == 0 ? "without mark-up" : "with $(round(Int, 100*paslag)) % mark-up"
excel_fil    = joinpath(@__DIR__, "..", "case_flaskehals", "flaskehals_resultater_$(navn_paslag).xlsx")
df = DataFrame(XLSX.readtable(excel_fil, "Oversikt"))

# ---------------- Innstillinger ----------------
mal          = :Reguleringskostnad      # :Reguleringskostnad, :Total_kostnad, :Markedskostnad, :Diff_nod eller :Diff_ref
markedstyper = ["ATC", "FB"]          # NOD utelatt: har aldri regulering (alltid 0)
vis_tall     = true           # skriv verdien i hver rute
lagre_figur  = true
# ------------------------------------------------

kapasiteter = sort(unique(Float64.(df.Kapasitet)))
NK = length(kapasiteter)

# Matrise med rader = linjer, kolonner = kapasiteter
function avviksmatrise(df, CType, kolonne)
    Z = fill(NaN, NL, NK)
    for r in eachrow(df[df.Markedstype .== CType, :])
        l = Int(r.Linje)
        k = findfirst(==(Float64(r.Kapasitet)), kapasiteter)
        Z[l, k] = r[kolonne] === missing ? NaN : Float64(r[kolonne])
    end
    return Z
end

matriser = [avviksmatrise(df, CType, mal) for CType in markedstyper]
zmax = maximum(maximum(filter(!isnan, Z)) for Z in matriser)
zmin = min(0.0, minimum(minimum(filter(!isnan, Z)) for Z in matriser))   # < 0 hvis regulering sparer

paneler = []
for (i, CType) in enumerate(markedstyper)
    Z = matriser[i]
    p = heatmap(
        1:NK, 1:NL, Z;
        c = :YlOrRd,
        #c = :RdPu,
        clims = (zmin, zmax),
        xticks = (1:NK, ["$(K)" for K in kapasiteter]),
        yticks = (1:NL, ["Line $l" for l in 1:NL]),
        yflip = true,                       # linje 1 øverst
        xlabel = "Capacity (MW)",
        ylabel = i == 1 ? "Congested line" : "",
        title = CType,
        colorbar = i == length(markedstyper),
        colorbar_title = get(Dict(:Reguleringskostnad => "Redispatch cost", :Total_kostnad => "Total cost",
                                  :Markedskostnad => "Market cost", :Diff_nod => "Deviation from nodal optimum",
                                  :Diff_ref => "Deviation from optimum without congestion"), mal, String(mal)),
    )
    if vis_tall
        for l = 1:NL, k = 1:NK
            v = Z[l, k]
            isnan(v) && continue
            annotate!(p, k, l, text(string(round(Int, v)), 7,
                      v > 0.6 * zmax ? :white : :black))
        end
    end
    push!(paneler, p)
end

#tittel = mal == :Diff_nod ? "Avvik fra nodalt optimum med flaskehals" : "Avvik fra optimum uten flaskehals"
tittel = get(Dict(:Reguleringskostnad => "Redispatch costs", :Total_kostnad => "Total costs",
                  :Markedskostnad => "Market costs", :Diff_nod => "Deviation from nodal optimum",
                  :Diff_ref => "Deviation from optimum without congestion"), mal, String(mal))
# Siste panel får ekstra bredde til fargeskalaen, så rutene blir like store i alle panelene
n = length(markedstyper)
bredder = [fill(1.0, n - 1); 1.37]          # juster 1.37 hvis rutene fortsatt er ulike
bredder = bredder ./ sum(bredder)
varme_plot = plot(paneler...; layout = grid(1, n, widths = bredder),
                  size = (420 * n + 150, 480),
                  left_margin = 10Plots.mm, bottom_margin = 10Plots.mm)

display(varme_plot)

if lagre_figur
    savefig(varme_plot, joinpath(@__DIR__, "varmekart_$(mal)_$(navn_paslag).png"))
end
