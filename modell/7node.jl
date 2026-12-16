# Example -- FBMC

using JuMP
using HiGHS
using MathOptInterface
import MathOptInterface as MOI

# Alle variabler og parametre (NB, NL, MC, PMax, Load, FLMax, FIMax, CType, ...) ligger i variabler.jl
include(joinpath(@__DIR__, "variabler.jl"))
# Overstyring fra en case-mappe (f.eks. case_cb/variabler_cb.jl): hvis variabler_overstyring er satt
# til en fil, leses den etter variabler.jl og erstatter verdiene der (kjøres filen alene, brukes bare variabler.jl)
if @isdefined(variabler_overstyring) && variabler_overstyring !== nothing
   include(variabler_overstyring)
end
delta = 1.0E-4
MaxDiff = 2*delta

include(joinpath(@__DIR__, "ptdf.jl"))

# Brukes av sammenligningsfiler: hvis CType_valg er satt, overstyrer den CType fra variabler.jl
if @isdefined(CType_valg) && CType_valg !== nothing
   CType = CType_valg
end

M = Model(HiGHS.Optimizer)
set_silent(M)
#set_optimizer_attribute(M,"HI_GHS_PARAM_SCRIND",0)
#set_optimizer_attribute(M,"HI_GHS_PARAM_PREIND",0)
#set_optimizer_attribute(M,"HI_GHS_PARAM_OPTIMALITYTARGET",3)


@variable(M, 0 <= p[n=1:NB] <= PMax[n])

@objective(M,MathOptInterface.MIN_SENSE,sum(MC[n]*p[n] for n=1:NB))


if CType == "NOD"
   @constraint(M,flowcon[l=1:NL],-FLMax[l] <= sum((p[n]-Load[n])*PTDF[l,n] for n=1:NB) <= FLMax[l])
   @constraint(M,pbal, sum(p[n] for n=1:NB) == sum(Load[n] for n=1:NB))
elseif CType == "FB"
   @constraint(M,fbcon[i=1:NI],-FIMax[i] <= sum((sum(p[n]-Load[n] for n=1:NB if N2A[n] == a)*PTDFa[i,a]) for a=1:NA) <= FIMax[i])
   @constraint(M,pbal, sum(p[n] for n=1:NB) == sum(Load[n] for n=1:NB ))
elseif CType == "ATC"
   @variable(M, -FIMax[i] <= exch[i=1:NI] <= FIMax[i])
   @constraint(M,pbal[a=1:NA], sum(p[n] for n=1:NB if N2A[n] == a) -sum(AA[i,a]*exch[i] for i in 1:NI) == sum(Load[n] for n=1:NB if N2A[n] == a))
end


optimize!(M)
if dual_status(M) != MOI.FEASIBLE_POINT
    write_to_file(M, "m_err.lp")
    termstat = termination_status(M)
    error(println("Solver terminated with status $termstat"))
end

println("Objective : ",JuMP.objective_value(M))

#Pricing
if CType == "NOD"
    eprice = JuMP.dual(pbal)
    cprice = zeros(Float64,NB)
    for n = 1:NB
        for l = 1:NL
            cprice[n] += PTDF[l,n]*JuMP.dual(flowcon[l])
        end
        println("price@",n," = ",eprice+cprice[n])
    end
end

if CType == "FB"
    eprice = JuMP.dual(pbal)
    cprice = zeros(Float64,NA)
    for a = 1:NA
        for i = 1:NI
            cprice[a] += PTDFa[i,a]*JuMP.dual(fbcon[i])
        end
        println("price@",a," = ",eprice+cprice[a])
    end
end

if CType == "ATC"
    for a = 1:NA
        println("price@",a," = ",JuMP.dual(pbal[a]))
    end
end


