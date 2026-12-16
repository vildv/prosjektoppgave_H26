# FUNKSJONER FOR MARKEDSKLARERING OG SPESIALREGULERING
# Samme formulering som modell/7node.jl (marked) og modell/optimering.jl (regulering),
# skrevet som funksjoner slik at case-filene kan kjøre mange scenarier raskt.
# Krever at variabler.jl og ptdf.jl er inkludert først (MC, PMax, Load, PTDF, PTDFa, ...).

# Markedsklarering, samme formulering og prising som i modell/7node.jl
# Returnerer produksjon, objektverdi og pris per node (for ATC/FB: prisen i nodens område)
function marked(CType, FL, FI)
    M = Model(HiGHS.Optimizer)
    set_silent(M)
    @variable(M, 0 <= p[n=1:NB] <= PMax[n])
    @objective(M, Min, sum(MC[n]*p[n] for n=1:NB))

    if CType == "NOD"
        @constraint(M, flowcon[l=1:NL], -FL[l] <= sum((p[n]-Load[n])*PTDF[l,n] for n=1:NB) <= FL[l])
        @constraint(M, pbal, sum(p[n] for n=1:NB) == sum(Load[n] for n=1:NB))
    elseif CType == "FB"
        @constraint(M, fbcon[i=1:NI], -FI[i] <= sum(sum(p[n]-Load[n] for n=1:NB if N2A[n] == a)*PTDFa[i,a] for a=1:NA) <= FI[i])
        @constraint(M, pbal, sum(p[n] for n=1:NB) == sum(Load[n] for n=1:NB))
    elseif CType == "ATC"
        @variable(M, -FI[i] <= exch[i=1:NI] <= FI[i])
        @constraint(M, pbal[a=1:NA], sum(p[n] for n=1:NB if N2A[n] == a) - sum(AA[i,a]*exch[i] for i in 1:NI) == sum(Load[n] for n=1:NB if N2A[n] == a))
    end

    optimize!(M)
    if termination_status(M) != MOI.OPTIMAL
        return nothing, NaN, fill(NaN, NB)
    end

    # Priser, som i 7node.jl
    pris = fill(NaN, NB)
    if has_duals(M)
        if CType == "NOD"
            eprice = dual(pbal)
            for n = 1:NB
                pris[n] = eprice + sum(PTDF[l,n]*dual(flowcon[l]) for l=1:NL)
            end
        elseif CType == "FB"
            eprice = dual(pbal)
            prisA = [eprice + sum(PTDFa[i,a]*dual(fbcon[i]) for i=1:NI) for a=1:NA]
            pris = [prisA[N2A[n]] for n=1:NB]
        elseif CType == "ATC"
            prisA = [dual(pbal[a]) for a=1:NA]
            pris = [prisA[N2A[n]] for n=1:NB]
        end
    end
    return value.(p), objective_value(M), pris
end


# Spesialregulering, samme formulering som i modell/optimering.jl
# Copp/Cned (pris opp / besparelse ned) er de globale C_opp/C_ned hvis de ikke gis inn
function regulering(p0, FL; Copp = C_opp, Cned = C_ned)
    f0 = [sum(PTDF[l,n]*(p0[n] - Load[n]) for n=1:NB) for l=1:NL]

    R = Model(HiGHS.Optimizer)
    set_silent(R)
    @variable(R, 0 <= pR[n=1:NB] <= PMax[n])
    @variable(R, opp[n=1:NB] >= 0)     # oppregulering δ⁺
    @variable(R, ned[n=1:NB] >= 0)     # nedregulering δ⁻
    @constraint(R, [n=1:NB], pR[n] - p0[n] == opp[n] - ned[n])
    @constraint(R, [l=1:NL], -FL[l] <= f0[l] + sum(PTDF[l,n]*(pR[n] - p0[n]) for n=1:NB) <= FL[l])
    @constraint(R, sum(pR[n] - p0[n] for n=1:NB) == 0)
    @objective(R, Min, sum(Copp[n]*opp[n] for n=1:NB) - sum(Cned[n]*ned[n] for n=1:NB))

    optimize!(R)
    if termination_status(R) != MOI.OPTIMAL
        return fill(NaN, NB), NaN, fill(NaN, NB), fill(NaN, NB), f0, fill(NaN, NL)
    end
    pRv = value.(pR)
    f1 = [f0[l] + sum(PTDF[l,n]*(pRv[n] - p0[n]) for n=1:NB) for l=1:NL]
    return pRv, objective_value(R), value.(opp), value.(ned), f0, f1
end
