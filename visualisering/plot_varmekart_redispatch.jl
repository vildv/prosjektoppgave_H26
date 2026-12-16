using Plots
# Marger og skriftstørrelser, så aksetitler ikke blir kuttet
default(left_margin = 10Plots.mm, right_margin = 5Plots.mm, top_margin = 6Plots.mm,
        bottom_margin = 10Plots.mm, titlefontsize = 11, guidefontsize = 10)
using XLSX
using DataFrames

# Varmekart: mengde regulering (MW oppregulert = MW nedregulert) når hver linje har flaskehals,
# for alle kapasiteter, ett panel per markedstype. Felles fargeskala så panelene kan sammenlignes.
# Leser kolonnen Regulert_opp_MW fra case_flaskehals/case_flaskehals_alle_linjer.jl.
# Laget fra plot_varmekart_flyt.jl.

# --- Påslag og filnavn (paslag fra modell/variabler.jl, eller PASLAG hvis den er satt av en kjørefil) ---
include(joinpath(@__DIR__, "..", "modell", "variabler.jl"))
paslag       = @isdefined(PASLAG) ? PASLAG : paslag
navn_paslag  = paslag == 0 ? "uten_påslag" : "med_påslag"
excel_fil    = joinpath(@__DIR__, "..", "case_flaskehals", "flaskehals_resultater_$(navn_paslag).xlsx")
df = DataFrame(XLSX.readtable(excel_fil, "Oversikt"))

# ---------------- Innstillinger ----------------
kolonne      = :Regulert_opp_MW      # MW som reguleres opp (lik MW som reguleres ned)
markedstyper = ["ATC", "FB"]          # NOD er tatt ut (flyten holder seg alltid under kapasiteten)
vis_relativ  = false                 # må være false her (prosent av kapasitet gir ikke mening)
vis_tall     = true                  # skriv verdien i hver rute
lagre_figur  = true
# ------------------------------------------------

kapasiteter = sort(unique(Float64.(df.Kapasitet)))
NK = length(kapasiteter)

# Matrise med rader = linjer, kolonner = kapasiteter (absoluttverdi av flyten)
function flytmatrise(df, CType)
    Z = fill(NaN, NL, NK)
    for r in eachrow(df[df.Markedstype .== CType, :])
        l = Int(r.Linje)
        k = findfirst(==(Float64(r.Kapasitet)), kapasiteter)
        f = r[kolonne] === missing ? NaN : abs(Float64(r[kolonne]))
        Z[l, k] = vis_relativ ? 100 * f / kapasiteter[k] : f
    end
    return Z
end

matriser = [flytmatrise(df, CType) for CType in markedstyper]
zmax = maximum(maximum(filter(!isnan, Z)) for Z in matriser)

etikett = "Redispatch volume (MW)"

paneler = []
for (i, CType) in enumerate(markedstyper)
    Z = matriser[i]
    p = heatmap(
        1:NK, 1:NL, Z;
        c = :Greens,
        clims = (0.0, zmax),
        xticks = (1:NK, ["$(K)" for K in kapasiteter]),
        yticks = (1:NL, ["Line $l" for l in 1:NL]),
        yflip = true,                       # linje 1 øverst
        xlabel = "Capacity (MW)",
        ylabel = i == 1 ? "Congested line" : "",
        title = CType,
        colorbar = i == length(markedstyper),
        colorbar_title = etikett,
    )
    if vis_tall
        for l = 1:NL, k = 1:NK
            v = Z[l, k]
            isnan(v) && continue
            over = ""                             # ingen * her
            tekst = vis_relativ ? string(round(Int, v), over) : string(round(v, digits = 2), over)
            annotate!(p, k, l, text(tekst, 7, v > 0.6 * zmax ? :white : :black))
        end
    end
    push!(paneler, p)
end

# Siste panel får ekstra bredde til fargeskalaen, så rutene blir like store i alle panelene
n = length(markedstyper)
bredder = [fill(1.0, n - 1); 1.37]          # juster 1.25 hvis rutene fortsatt er ulike
bredder = bredder ./ sum(bredder)
varme_plot = plot(paneler...; layout = grid(1, n, widths = bredder),
                  size = (420 * n + 150, 480),
                  left_margin = 10Plots.mm, bottom_margin = 10Plots.mm)
display(varme_plot)

if lagre_figur
    navn = "varmekart_redispatch_MW.png"
    savefig(varme_plot, joinpath(@__DIR__, navn))
end
