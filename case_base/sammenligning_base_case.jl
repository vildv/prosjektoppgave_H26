# BASE CASE: kjører modell/optimering.jl (som kjører 7node.jl) for NOD, ATC og FB,
# og skriver ut alt optimering.jl gir i én tabell med de tre metodene side om side.
# Alle tall (last, kapasiteter, CB-er, påslag) hentes fra modell/variabler.jl.

MODELL       = joinpath(@__DIR__, "..", "modell")
markedstyper = ["NOD", "ATC", "FB"]
variabler_overstyring = nothing      # bruk bare variabler.jl (ingen case-spesifikke verdier)
res = Dict()

for ct in markedstyper
    global CType_valg = ct
    redirect_stdout(() -> include(joinpath(MODELL, "optimering.jl")), devnull)   # skjuler enkeltutskriftene

    # Pris per node, slik 7node.jl regner den ut (ATC/FB: prisen i sonen noden ligger i)
    if CType == "NOD"
        pris = eprice .+ cprice
    elseif CType == "FB"
        pris = [eprice + cprice[N2A[n]] for n = 1:NB]
    else
        pris = [dual(pbal[N2A[n]]) for n = 1:NB]
    end

    res[ct] = (pris = pris, marked = objective_value(M), regulering = objective_value(R), total = tot_kostnad,
               p0 = copy(p0), pR = value.(pR), opp = value.(opp), ned = value.(ned),
               f0 = copy(f0), f1 = copy(f1))
end
CType_valg = nothing     # så modellfilene bruker CType fra variabler.jl neste gang

# ----------------------- Tabell -----------------------
r(x) = lpad(round(x, digits = 3) + 0.0, 11)      # + 0.0 fjerner -0.0
rad(navn, f) = println(rpad(navn, 30), join([r(f(res[c])) for c in markedstyper]))
overskrift(navn) = println("\n", rpad(navn, 30), join([lpad(c, 11) for c in markedstyper]))

println("\n==================== BASE CASE ====================")
println("Last = ", vec(Load), "   FLMax = ", vec(FLMax), "   CB = ", vec(LInd), "   påslag = ", paslag)

overskrift("Kostnader")
rad("Markedskostnad",        x -> x.marked)
rad("Reguleringskostnad",    x -> x.regulering)
rad("Total kostnad",         x -> x.total)
rad("Total − NOD",           x -> x.total - res["NOD"].total)

overskrift("Pris per node")
for n = 1:NB; rad("  Node $n (sone $(N2A[n]))", x -> x.pris[n]); end

overskrift("Produksjon før regulering")
for n = 1:NB; rad("  Node $n (PMax $(PMax[n]))", x -> x.p0[n]); end

overskrift("Produksjon etter regulering")
for n = 1:NB; rad("  Node $n", x -> x.pR[n]); end

overskrift("Regulering opp")
for n = 1:NB; rad("  Node $n", x -> x.opp[n]); end

overskrift("Regulering ned")
for n = 1:NB; rad("  Node $n", x -> x.ned[n]); end

overskrift("Flyt før regulering")
for l = 1:NL; rad("  Linje $l ($(TOPO[l,1])-$(TOPO[l,2]), maks $(FLMax[l]))", x -> x.f0[l]); end

overskrift("Flyt etter regulering")
for l = 1:NL; rad("  Linje $l ($(TOPO[l,1])-$(TOPO[l,2]))", x -> x.f1[l]); end

overskrift("Endring i flyt")
for l = 1:NL; rad("  Linje $l", x -> x.f1[l] - x.f0[l]); end
