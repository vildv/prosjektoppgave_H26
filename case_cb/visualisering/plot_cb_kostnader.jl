# Figur 1: kostnader per CB-sett, ett panel per nett-scenario.
# Stablet søyle: markedskostnad (mørk) + reguleringskostnad (lys), totalen skrevet over,
# og NOD som stiplet referanselinje. Leser resultatene fra case_cb.jl.

using Plots
using XLSX
using DataFrames
default(left_margin = 10Plots.mm, right_margin = 5Plots.mm, top_margin = 6Plots.mm,
        bottom_margin = 12Plots.mm, titlefontsize = 11, guidefontsize = 10)

# ---------------- Innstillinger ----------------
excel_fil   = joinpath(@__DIR__, "..", "case_cb_resultater.xlsx")
y_min       = 700          # nedre grense på y-aksen (markedskostnaden er stor, så forskjellene ses bedre)
lagre_figur = true
# ------------------------------------------------

df = DataFrame(XLSX.readtable(excel_fil, "Resultater"))
# Viser bare CB-sett 1–4 (leave-one-out-settene har egen figur: plot_cb_leave_one_out.jl)
df = df[in.(df.CB, Ref(["[4, 8, 9]", "[4, 9]", "[4, 8, 9, 2]", "[4, 8, 9, 6]"])), :]
# Viser bare nett-scenariene der det fysiske nettet er likt for alle CB-sett
# ("Kun CB-linjene = 3 MW" har egen figur: plot_cb_kun_cb.jl)
df = df[df.Nett .!= "Kun CB-linjene = 3 MW", :]

# Engelske navn i figuren
nett_en(s) = startswith(s, "Base") ? "Base network" : replace(s, "Linje" => "Line")
cb_en(s)   = "CB {" * replace(strip(s, ['[', ']']), " " => "") * "}"

nett_liste = unique(df.Nett)
paneler = []
for (j, nett) in enumerate(nett_liste)
    d   = df[df.Nett .== nett, :]
    x   = 1:nrow(d)
    mk  = Float64.(d.Markedskostnad)
    tot = Float64.(d.Total_kostnad)
    nod = Float64(d.NOD_kostnad[1])
    ytop = 1.08 * maximum(tot)

    p = bar(x, mk; bar_width = 0.6, color = :steelblue, linecolor = :gray40, fillto = y_min,
            label = j == 1 ? "Market cost" : "")
    bar!(p, x, tot; bar_width = 0.6, fillto = mk, color = :lightblue, linecolor = :gray40,
         label = j == 1 ? "Redispatch cost" : "")
    hline!(p, [nod]; color = :black, linestyle = :dash, linewidth = 1.2,
           label = j == 1 ? "Nodal optimum (NOD)" : "")
    for i in x
        annotate!(p, i, tot[i] + 0.02 * (ytop - y_min), text(string(round(tot[i], digits = 1)), 8, :black))
    end
    plot!(p; title = nett_en(nett), xticks = (x, cb_en.(d.CB)), xrotation = 20,
          ylims = (y_min, ytop), ylabel = j == 1 ? "Cost" : "", legend = j == 1 ? :bottomleft : false)
    push!(paneler, p)
end

kost_plot = plot(paneler...; layout = (1, length(paneler)), size = (430 * length(paneler), 480))
display(kost_plot)
lagre_figur && savefig(kost_plot, joinpath(@__DIR__, "cb_kostnader.png"))
