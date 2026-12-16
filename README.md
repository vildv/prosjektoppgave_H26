# Flaskehalskostnader i markedsklarering og spesialregulering

Kode og resultater til prosjektoppgaven *Bottleneck Costs in Market Clearing and Redispatch – Comparing ATC and Flow-Based Market Coupling in a Seven-Node System* (Vilde Vikane, NTNU, desember 2026). Veileder: Arild Helseth. Medveiledere: Matthias Hofmann og Eirik Haugen (Statnett).

Modellen er et stilisert 7-nodesystem med tre soner. Markedet klareres først med nodeprising (NOD), ATC eller flytbasert markedskobling (FB). Deretter løser en redispatch-modell (spesialregulering) eventuelle overlaster i det fysiske nettet. Markedskostnad, reguleringskostnad og totalkostnad sammenlignes for de tre metodene.

## Krav

- [Julia](https://julialang.org/) (testet med 1.10 eller nyere)
- Julia-pakker:

```julia
import Pkg
Pkg.add(["JuMP", "HiGHS", "MathOptInterface", "DataFrames", "XLSX", "Plots"])
```


## Slik kjører du koden

Kjør alt i riktig rekkefølge fra denne mappen:

```julia
include("kjor_alle.jl")
```

Case-filene lager Excel-filene som plottene leser, så de må kjøres før plottene. `kjor_alle.jl` tar seg av rekkefølgen. Første kjøring tar litt tid fordi pakkene kompileres.

Hver fil kan også kjøres alene, for eksempel `include("case_base/sammenligning_base_case.jl")`.

## Mappestruktur

```
bruk_denne/
├── kjor_alle.jl                     Kjører alle filene i riktig rekkefølge
├── modell/
│   ├── variabler.jl                 Alle tall: kostnader, kapasiteter, last, CB-er, påslag
│   ├── ptdf.jl                      Topologi, nodal PTDF og sone-PTDF (flat GSK)
│   ├── 7node.jl                     Markedsklarering (NOD, ATC eller FB)
│   ├── optimering.jl                Spesialregulering etter markedsklareringen
│   ├── funksjoner.jl                Samme modeller som funksjoner, brukt av case-filene
│   └── vis_ptdf.jl                  Skriver ut PTDF-matrisene
├── case_base/
│   └── sammenligning_base_case.jl   Base case: NOD, ATC og FB side om side
├── case_flaskehals/
│   ├── case_flaskehals_alle_linjer.jl   Flaskehals på hver linje, 1–5 MW
│   ├── case_marked_vs_regulering.jl     Ulik kapasitet til markedet og ulikt påslag (0, 10, 20 %)
│   └── *.xlsx                           Resultater
├── case_cb/
│   ├── case_cb.jl                   Ulike sett av kritiske linjer (CB) i FB
│   ├── variabler_cb.jl              CB-sett og kapasiteter for valideringen
│   ├── validering.jl                Sjekker case_cb.jl mot den opprinnelige modellen
│   ├── case_cb_resultater.xlsx      Resultater
│   └── visualisering/               Plott for CB-casen
└── visualisering/                   Varmekart for flaskehals-casen
```

## Parametre

Alle tall endres i `modell/variabler.jl`:

| Parameter | Verdi i oppgaven | Betydning |
|---|---|---|
| `MC` | [16 26 36 14 24 34 35] | Marginalkostnad per node [EUR/MWh] |
| `PMax` | [10 10 100 10 10 100 100] | Maks produksjon per node [MW] |
| `Load` | [0 0 5 5 5 5 19] | Last per node [MW] |
| `FLMax` | [100 100 100 3 100 100 100 3 3] | Fysisk kapasitet per linje [MW] |
| `LInd` | [4 8 9] | Kritiske linjer (CB) i FB |
| `paslag` | 0.1 | Påslag α: oppregulering koster MC·(1+α), nedregulering sparer MC·(1−α) |

Nettets topologi og soneinndeling står i `modell/ptdf.jl`. Sone 1 er node 1–3, sone 2 er node 4–6, og sone 3 er node 7. Linje 4, 8 og 9 går mellom sonene. Sone-PTDF-ene regnes ut med flat GSK, slik at alle noder i en sone får lik vekt.

## Kobling til oppgaven

| Fil | Brukes i |
|---|---|
| `case_base/sammenligning_base_case.jl` | 5.2 og 5.3: markedsklarering og redispatch i base case |
| `case_flaskehals/case_flaskehals_alle_linjer.jl` | 5.4.1, vedlegg D og E |
| `visualisering/plot_varmekart.jl` | Varmekart over reguleringskostnad (5.4.1) |
| `visualisering/plot_varmekart_flyt.jl` | Varmekart over linjeflyt (5.4.1) |
| `visualisering/plot_varmekart_redispatch.jl` | Varmekart over redispatch-volum (vedlegg E) |
| `case_cb/case_cb.jl` og `case_cb/visualisering/` | 5.4.2: valg av CB |
| `case_cb/validering.jl` | 5.5: validering |
| `case_flaskehals/case_marked_vs_regulering.jl` | Sjekk av at påslag 0 gir samme totalkostnad som nodeprising |

## Opphav

Markedsmodellen (`7node.jl` og `ptdf.jl`) bygger på kode fra veileder Arild Helseth. Redispatch-modellen, funksjonene, case-filene og plottene er skrevet i dette prosjektet.
