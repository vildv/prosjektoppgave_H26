using JuMP
using HiGHS
import MathOptInterface as MOI

include(joinpath(@__DIR__, "7node.jl"))


#kostnad for regulering: oppregulering koster C_opp, nedregulering sparer C_ned (paslag settes i variabler.jl)
C_opp = MC .* (1 + paslag)
C_ned = MC .* (1 - paslag)
#Startpunkt for verdier etter markedsklarering
#markedsproduksjon per node, (Pˆ0_n i oppgaven)
p0 = value.(p)
#fysisk flyt etter markedet, (fˆ0_l i oppgaven, se forelesning 8)
f0 = [sum(PTDF[l,n]*(p0[n] - Load[n]) for n=1:NB) for l=1:NL]

#lager modellen "Redispatch/regulering"
R = Model(HiGHS.Optimizer)
set_silent(R) 


#Variabler:
#Produksjonsgrense etter regulering, (P_n i oppgaven), ligger mellom 0 og max produksjon
@variable(R, 0 <= pR[n=1:NB] <= PMax[n])
@variable(R, opp[n=1:NB] >= 0)     
@variable(R, ned[n=1:NB] >= 0)


#Betingelser:
@constraint(R, [n=1:NB], pR[n] - p0[n] == opp[n] - ned[n])
#Linjebegrensning for ny flyt etter regulering for det fysiske nettet
@constraint(R, linje[l=1:NL], -FLMax[l] <= f0[l] + sum(PTDF[l,n]*(pR[n] - p0[n]) for n=1:NB) <= FLMax[l])

#Balanse for regulering av produksjon (tips fra agent): netto produksjon før og etter regulering må være null
@constraint(R, balanse, sum(pR[n] - p0[n] for n=1:NB) == 0)


#Målfunkjson: gir regulerings-kostnaden
@objective(R, Min, sum(C_opp[n]*opp[n] for n=1:NB) - sum(C_ned[n]*ned[n] for n=1:NB))


optimize!(R)
if termination_status(R) != MOI.OPTIMAL
    error("Redispatch ikke løst: ", termination_status(R))
end 

#ny flyt etter regulering, gammel flyt + endringene gjort av regulering i produksjon, samme som betingelsen for linjebegrensning
f1 = [f0[l] + sum(PTDF[l,n]*(value(pR[n]) - p0[n]) for n=1:NB) for l=1:NL]
#endring i flyt etter regulering
f_endring = f1 - f0
#Total kostnad for regulering
tot_kostnad = objective_value(R)+objective_value(M)



println("Markedstype: ", CType)
println("Kostnad for regulering:    ", round.(objective_value(R), digits=3))
println("Produksjon før regulering: ", round.(value.(p0), digits=3))
println("Produksjon etter regulering: ", round.(value.(pR), digits=3))
println("Regulering opp: ", round.(value.(opp), digits=3))
println("Regulering ned: ", round.(value.(ned), digits=3))
println("Flyt før regulering:       ", round.(value.(f0), digits=3))
println("Flyt etter regulering:     ", round.(value.(f1), digits=3))
println("Endring i flyt:             ", round.(value.(f_endring), digits=3))
println("Total kostnad: ", round.(tot_kostnad, digits=3))