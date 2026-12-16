# Skriver ut PTDF-matrisen (node) og sone-PTDF-en (PTDFa) i en lesbar tabell.
# Tallene hentes fra variabler.jl og ptdf.jl, så endringer der vises automatisk.

include(joinpath(@__DIR__, "variabler.jl"))
include(joinpath(@__DIR__, "ptdf.jl"))

f(x) = lpad(round(x, digits = 3) + 0.0, 8)     # + 0.0 fjerner -0.0

println("\n\nPTDF (node): rader = linjer, kolonner = noder")
println("PTDF[l,n] = endring i flyt på linje l når node n mater inn 1 MW mer (tatt ut i node 7)\n")
println(rpad("", 14), join([lpad("Node $n", 8) for n = 1:NB]))
for l = 1:NL
    println(rpad("Linje $l ($(TOPO[l,1])-$(TOPO[l,2]))", 14), join([f(PTDF[l,n]) for n = 1:NB]))
end

println("\nPTDFa (sone): rader = kritiske linjer, kolonner = soner (flat GSK)\n")
println(rpad("", 14), join([lpad("Sone $a", 8) for a = 1:NA]))
for i = 1:NI
    l = LInd[i]
    println(rpad("Linje $l ($(TOPO[l,1])-$(TOPO[l,2]))", 14), join([f(PTDFa[i,a]) for a = 1:NA]))
end

# ---------------- Valg av kritiske linjer (CB) ----------------
# Sone-PTDF for ALLE linjer (samme flate GSK som PTDFa i ptdf.jl), og sone-til-sone-PTDF:
#   PTDF_{l, A→B} = PTDFz[l,A] − PTDFz[l,B]  = andel av 1 MW handel fra sone A til sone B som går over linje l
# Linjene med høyest |sone-til-sone-PTDF| velges som kritiske (CB).
PTDFz = [sum(PTDF[l,n] for n = 1:NB if N2A[n] == a) / count(==(a), N2A) for l = 1:NL, a = 1:NA]
par   = [(A, B) for A = 1:NA for B = A+1:NA]
z2z   = [PTDFz[l,A] - PTDFz[l,B] for l = 1:NL, (A, B) in par]
maks  = [maximum(abs.(z2z[l, :])) for l = 1:NL]

println("\nSone-til-sone-PTDF for alle linjer (* = kritisk linje i LInd)\n")
println(rpad("", 14), join([lpad("$A→$B", 8) for (A, B) in par]), lpad("Maks |·|", 10))
for l in sortperm(maks, rev = true)
    merke = l in LInd ? " *" : ""
    println(rpad("Linje $l ($(TOPO[l,1])-$(TOPO[l,2]))", 14), join([f(z2z[l,k]) for k = 1:length(par)]),
            lpad(round(maks[l], digits = 3), 10), merke)
end
