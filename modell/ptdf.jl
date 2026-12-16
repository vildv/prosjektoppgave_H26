#Follow https://discourse.julialang.org/t/calculating-power-transfer-distribution-factor-ptdf-matrix-using-powermodels-jl/42668
#

#For Nodal
A = zeros(Int,NL,NB)
A[1,1]=1; A[1,2]=-1; 
A[2,1]=1; A[2,3]=-1; 
A[3,2]=1; A[3,3]=-1; 
A[4,2]=1; A[4,4]=-1; 
A[5,4]=1; A[5,5]=-1; 
A[6,4]=1; A[6,6]=-1; 
A[7,5]=1; A[7,6]=-1; 
A[8,3]=1; A[8,7]=-1; 
A[9,6]=1; A[9,7]=-1; 

TOPO = zeros(Int,NL,2)
TOPO[1,:] = [1 2]
TOPO[2,:] = [1 3]
TOPO[3,:] = [2 3]
TOPO[4,:] = [2 4]
TOPO[5,:] = [4 5]
TOPO[6,:] = [4 6]
TOPO[7,:] = [5 6]
TOPO[8,:] = [3 7]
TOPO[9,:] = [6 7]

Bx = zeros(Float64,NB,NB)
Bx[1,2]=-1.0; Bx[2,1]=-1.0; 
Bx[1,3]=-1.0; Bx[3,1]=-1.0; 
Bx[2,3]=-1.0; Bx[3,2]=-1.0; 
Bx[2,4]=-1.0; Bx[4,2]=-1.0; 
Bx[4,5]=-1.0; Bx[5,4]=-1.0; 
Bx[4,6]=-1.0; Bx[6,4]=-1.0; 
Bx[5,6]=-1.0; Bx[6,5]=-1.0; 
Bx[3,7]=-1.0; Bx[7,3]=-1.0; 
Bx[6,7]=-1.0; Bx[7,6]=-1.0; 

for n=1:NB
   Bx[n,n] = -sum(Bx[n,:])
end
for n=1:NB
   Bx[7,n] = 0.0
   Bx[n,7] = 0.0
end
Bx[7,7] = 1.0
Ax = inv(Bx)
Ax[7,7] = 0.0


PTDFt = zeros(Float64,NB,NL)

for l=1:NL
   iFrom = TOPO[l,1]
   iTo = TOPO[l,2]
   for n = 1:NB
      PTDFt[n,l] = Ax[iFrom,n]-Ax[iTo,n]
   end
end

PTDF = transpose(PTDFt)

#For Area
AA = [1 -1 0; 1 0 -1; 0 1 -1] #dim(NL,NA)
N2A = [1 1 1 2 2 2 3]

PTDFa = zeros(Float64,NI,NA)   # rader = kritiske linjer, kolonner = soner
for i = 1:NI
   l = LInd[i]
   for a = 1:NA
      PTDFsum = 0.0
      weight = 0.0
      for n = 1:NB
         if N2A[n] == a
            w = 1.0
            PTDFsum += w*PTDF[l,n]
            weight += w
         end
      end
      PTDFa[i,a] = PTDFsum/weight
   end
end

#print("Bx")
#display(Bx)
#display(PTDFa)
#print("PTDF")