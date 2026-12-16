# Figur 2: flyt på CB-ene etter markedet – slik FB-markedet estimerer den (sone-PTDF)
# og den faktiske fysiske flyten (node-PTDF), med kapasiteten som stiplet linje.
# Viser hvorfor en intern linje som CB ikke binder: markedet undervurderer flyten.
# Leser resultatene fra case_cb.jl.
#Viser resultat før TSO har grepet inn. 

using Plots
using XLSX
using DataFrames
default(left_margin = 10Plots.mm, right_margin = 5Plots.mm, top_margin = 6Plots.mm,
        bottom_margin = 10Plots.mm, titlefontsize = 11, guidefontsize = 10)

# ---------------- Innstillinger ----------------
excel_fil   = joinpath(@__DIR__, "..", "case_cb_resultater.xlsx")
# Hvilke kombinasjoner som vises: (nett-scenario slik det heter i case_cb.jl, nummer på CB-sett)
utvalg      = [("Base (FLMax fra variabler.jl)", 1),
               ("Linje 2 = 3 MW", 3),
               ("Linje 6 = 3 MW", 4)]
lagre_figur = true
# ------------------------------------------------

df = DataFrame(XLSX.readtable(excel_fil, "Resultater"))
"Kapasitet_CB" in names(df) ||
    error("Excel-filen mangler kolonnen Kapasitet_CB. Kjør case_cb.jl på nytt først, så plottet.")

tall(s)    = parse.(Float64, split(strip(string(s), ['[', ']']), ","))
nett_en(s) = startswith(s, "Base") ? "Base network" : replace(s, "Linje" => "Line")

paneler = []
for (j, (nett, k)) in enumerate(utvalg)
    rad_cb = df[(df.Nett .== nett) .& startswith.(df.CB_sett, "$k:"), :]
    nrow(rad_cb) == 0 && error("Fant ikke nett = \"$nett\" med CB-sett $k i $excel_fil")
    rad_cb = rad_cb[1, :]

    cb    = Int.(tall(rad_cb.CB))
    f_est = tall(rad_cb.Flyt_CB_estimert_FB)
    f_fys = tall(rad_cb.Flyt_CB_fysisk)
    kap   = tall(rad_cb.Kapasitet_CB)
    x     = 1:length(cb)

    p = bar(x .- 0.2, f_est; bar_width = 0.38, color = :darkorange, linecolor = :gray40,
            label = j == 1 ? "Estimated by FB market" : "")
    bar!(p, x .+ 0.2, f_fys; bar_width = 0.38, color = :steelblue, linecolor = :gray40,
         label = j == 1 ? "Physical flow" : "")
    for i in x
        plot!(p, [i - 0.45, i + 0.45], [kap[i], kap[i]]; color = :red, linewidth = 2, linestyle = :dash,
              label = (j == 1 && i == 1) ? "Capacity" : "")
        plot!(p, [i - 0.45, i + 0.45], [-kap[i], -kap[i]]; color = :red, linewidth = 2, linestyle = :dash,
              label = "")
    end
    hline!(p, [0]; color = :black, linewidth = 0.5, label = "")
    ymax = 1.2 * maximum(abs.(vcat(f_est, f_fys, kap)))
    plot!(p; title = "$(nett_en(nett)), CB {$(join(cb, ","))}", xticks = (x, ["Line $l" for l in cb]),
          ylims = (-ymax, ymax), ylabel = j == 1 ? "Flow (MW)" : "", legend = j == 1 ? :bottomleft : false)
    push!(paneler, p)
end

flyt_plot = plot(paneler...; layout = (1, length(paneler)), size = (430 * length(paneler), 460))
display(flyt_plot)
lagre_figur && savefig(flyt_plot, joinpath(@__DIR__, "cb_flyt.png"))
