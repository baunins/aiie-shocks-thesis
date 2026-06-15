* Tesis de Licenciatura en Finanzas - Universidad de San Andrés
*
* INPUTS:
*   - grupos_aiie_balanceados.dta        (las 122 firmas del diseño de Paula)
*   - Retornos_S&P.csv                   (retornos diarios)
*   - Dataset_Final_Spread_Shocks_VW.dta (shocks ya construidos, version VW)
*   - market_caps_lag_para_stata.csv     (mcap de t-1 por firma, en formato largo)
*
* NOTA: Ajustar rutas en sección RUTAS antes de ejecutar.

clear all
set more off

*RUTAS - AJUSTAR SEGÚN TU COMPUTADORA

global root    "/Users/benjaminaunins/Desktop/FINAL TESIS/Tesis FINAL M2 MCW"
global grupos  "${root}/grupos_aiie_balanceados.dta"
global returns "${root}/Retornos_S&P.csv"
global shocks  "${root}/Dataset_Final_Spread_Shocks_VW.dta"
global mcaps   "${root}/market_caps_lag_para_stata.csv"

log using "${root}/Resultados_Placebo_Beta_VW.log", replace

di "  TEST DE PLACEBO: MARKET BETA vs AIIE"
di "  Si AIIE ≠ ciclicalidad, los resultados deben diferir"

*CARGAR RETORNOS Y CONSTRUIR RETORNO DE MERCADO

import delimited "${returns}", clear varnames(1)


gen double fecha = date(date, "YMD")
if fecha[1] == . {
    replace fecha = date(date, "DMY")
}
format fecha %td
drop date
order fecha
sort fecha


ds fecha, not
destring `r(varlist)', replace force

drop if fecha < td(28oct2002)

di "Observaciones tras filtrar muestra: " _N

ds fecha, not
egen R_mkt = rowmean(`r(varlist)')

di ""
di "=== RETORNO DE MERCADO CONSTRUIDO ==="
summ R_mkt, detail

keep fecha R_mkt
tempfile mercado
save `mercado', replace

*CALCULAR BETA PARA CADA FIRMA DEL DISEÑO DE PAULA


import delimited "${returns}", clear varnames(1)

gen double fecha = date(date, "YMD")
if fecha[1] == . {
    replace fecha = date(date, "DMY")
}
format fecha %td
drop date
order fecha
sort fecha

ds fecha, not
destring `r(varlist)', replace force

drop if fecha < td(28oct2002)

preserve
    use "${grupos}", clear
    gen ticker_v = lower(ticker)
    replace ticker_v = subinstr(ticker_v, "-", "", .)
    replace ticker_v = subinstr(ticker_v, ".", "", .)
    levelsof ticker_v, local(L_firmas) clean
    keep ticker ticker_v gics_sector aiie grupo
    tempfile info_firmas
    save `info_firmas', replace
restore

local tickers_ok
foreach v of local L_firmas {
    capture confirm variable `v'
    if _rc == 0 local tickers_ok `tickers_ok' `v'
    else di as error "AVISO: `v' no encontrado en CSV - se excluye"
}
keep fecha `tickers_ok'

merge 1:1 fecha using `mercado', keep(master match) nogen

di ""
di "=== FIRMAS DISPONIBLES PARA CALCULAR BETA: " `:word count `tickers_ok'' " ==="


di ""
di "CALCULANDO BETAS (regresión por firma)"

tempfile betas_data
local n_firmas = 0

foreach v of local tickers_ok {
    quietly {
        reg `v' R_mkt if !missing(`v') & !missing(R_mkt)

        local beta_`v' = _b[R_mkt]
        local n_obs_`v' = e(N)
        local n_firmas = `n_firmas' + 1
    }
    di "  `v': beta = " %6.4f `beta_`v'' "  (N=" `n_obs_`v'' ")"
}

di ""
di "BETAS CALCULADOS PARA `n_firmas' FIRMAS"
clear
set obs `n_firmas'
gen ticker_v = ""
gen beta = .

local i = 1
foreach v of local tickers_ok {
    quietly replace ticker_v = "`v'" in `i'
    quietly replace beta = `beta_`v'' in `i'
    local i = `i' + 1
}


merge 1:1 ticker_v using `info_firmas', keep(master match) nogen

di ""
di "=== DISTRIBUCIÓN DE BETAS ==="
summ beta, detail

di ""
di "=== BETA POR SECTOR ==="
tabstat beta, by(gics_sector) stats(n mean sd min max)

*CONSTRUIR GRUPOS ALTO/BAJO BETA (mismo criterio que con AIIE)

bysort gics_sector: egen p25_beta = pctile(beta), p(25)
bysort gics_sector: egen p75_beta = pctile(beta), p(75)

gen grupo_beta_raw = ""
replace grupo_beta_raw = "alto" if beta >= p75_beta
replace grupo_beta_raw = "bajo" if beta <= p25_beta
replace grupo_beta_raw = "medio" if grupo_beta_raw == ""

di ""
di "DISTRIBUCIÓN POR SECTOR (beta, antes de balancear)"
tab gics_sector grupo_beta_raw


count if gics_sector == "Consumer Discretionary" & grupo_beta_raw == "alto"
local n_cd_alto = r(N)
count if gics_sector == "Consumer Discretionary" & grupo_beta_raw == "bajo"
local n_cd_bajo = r(N)
local n_cd = min(`n_cd_alto', `n_cd_bajo')

count if gics_sector == "Industrials" & grupo_beta_raw == "alto"
local n_ind_alto = r(N)
count if gics_sector == "Industrials" & grupo_beta_raw == "bajo"
local n_ind_bajo = r(N)
local n_ind = min(`n_ind_alto', `n_ind_bajo')

count if gics_sector == "Information Technology" & grupo_beta_raw == "alto"
local n_it_alto = r(N)
count if gics_sector == "Information Technology" & grupo_beta_raw == "bajo"
local n_it_bajo = r(N)
local n_it = min(`n_it_alto', `n_it_bajo')

count if gics_sector == "Materials" & grupo_beta_raw == "alto"
local n_mat_alto = r(N)
count if gics_sector == "Materials" & grupo_beta_raw == "bajo"
local n_mat_bajo = r(N)
local n_mat = min(`n_mat_alto', `n_mat_bajo')

di ""
di "=== FIRMAS POR SECTOR (BETA, BALANCEADO) ==="
di "Consumer Discretionary: `n_cd' por lado"
di "Industrials:            `n_ind' por lado"
di "Information Technology: `n_it' por lado"
di "Materials:              `n_mat' por lado"
local total_beta = `n_cd' + `n_ind' + `n_it' + `n_mat'
di "TOTAL:                  `total_beta' firmas por grupo"

gsort gics_sector -beta
bysort gics_sector: gen rank_desc = _n if grupo_beta_raw == "alto"

sort gics_sector beta
bysort gics_sector: gen rank_asc = _n if grupo_beta_raw == "bajo"

gen seleccionada = 0

replace seleccionada = 1 if gics_sector == "Consumer Discretionary" ///
    & grupo_beta_raw == "alto" & rank_desc <= `n_cd'
replace seleccionada = 1 if gics_sector == "Consumer Discretionary" ///
    & grupo_beta_raw == "bajo" & rank_asc  <= `n_cd'

replace seleccionada = 1 if gics_sector == "Industrials" ///
    & grupo_beta_raw == "alto" & rank_desc <= `n_ind'
replace seleccionada = 1 if gics_sector == "Industrials" ///
    & grupo_beta_raw == "bajo" & rank_asc  <= `n_ind'

replace seleccionada = 1 if gics_sector == "Information Technology" ///
    & grupo_beta_raw == "alto" & rank_desc <= `n_it'
replace seleccionada = 1 if gics_sector == "Information Technology" ///
    & grupo_beta_raw == "bajo" & rank_asc  <= `n_it'

replace seleccionada = 1 if gics_sector == "Materials" ///
    & grupo_beta_raw == "alto" & rank_desc <= `n_mat'
replace seleccionada = 1 if gics_sector == "Materials" ///
    & grupo_beta_raw == "bajo" & rank_asc  <= `n_mat'

keep if seleccionada == 1

gen grupo_beta = ""
replace grupo_beta = "alto_beta" if grupo_beta_raw == "alto"
replace grupo_beta = "bajo_beta" if grupo_beta_raw == "bajo"

di ""
di "GRUPOS BETA FINALES"
tab gics_sector grupo_beta

di ""
di "COMPARACIÓN: AIIE vs BETA por firma"
list ticker_v gics_sector aiie beta grupo grupo_beta, sep(0) noobs

levelsof ticker_v if grupo_beta == "alto_beta", local(L_alto_beta) clean
levelsof ticker_v if grupo_beta == "bajo_beta", local(L_bajo_beta) clean


*CONSTRUIR SPREAD_BETA Y MERGEAR SHOCKS


import delimited "${returns}", clear varnames(1)

gen double fecha = date(date, "YMD")
if fecha[1] == . {
    replace fecha = date(date, "DMY")
}
format fecha %td
drop date
order fecha
sort fecha

ds fecha, not
destring `r(varlist)', replace force

drop if fecha < td(28oct2002)

local L_alto_ok
foreach v of local L_alto_beta {
    capture confirm variable `v'
    if _rc == 0 local L_alto_ok `L_alto_ok' `v'
}

local L_bajo_ok
foreach v of local L_bajo_beta {
    capture confirm variable `v'
    if _rc == 0 local L_bajo_ok `L_bajo_ok' `v'
}


tempfile retornos_wide
save `retornos_wide', replace

preserve
    import delimited "${mcaps}", clear varnames(1) stringcols(_all)
    gen double fecha_d = date(fecha, "YMD")
    format fecha_d %td
    drop fecha ticker
    rename fecha_d fecha
    destring mcap_lag, replace force
    keep fecha ticker_v mcap_lag
    tempfile mcaps_tmp
    save `mcaps_tmp', replace
restore

use `retornos_wide', clear

local tickers_para_reshape `L_alto_ok' `L_bajo_ok'
rename (`tickers_para_reshape') retorno_=
reshape long retorno_, i(fecha) j(ticker_v) string
rename retorno_ retorno
drop if missing(retorno)

gen grupo = ""
foreach v of local L_alto_ok {
    replace grupo = "alto_beta" if ticker_v == "`v'"
}
foreach v of local L_bajo_ok {
    replace grupo = "bajo_beta" if ticker_v == "`v'"
}
drop if grupo == ""

merge m:1 fecha ticker_v using `mcaps_tmp', keep(master match)

di ""
di "MERGE RETORNOS x MCAP_LAG"
tab _merge

keep if _merge == 3
drop _merge

bys fecha grupo: egen suma_mcap = sum(mcap_lag)
gen double peso_vw = mcap_lag / suma_mcap
drop suma_mcap

gen double ret_pond = retorno * peso_vw

collapse (sum) R_grupo=ret_pond (count) n_firmas=retorno, by(fecha grupo)
reshape wide R_grupo n_firmas, i(fecha) j(grupo) string

rename R_grupoalto_beta R_alto_beta
rename R_grupobajo_beta R_bajo_beta

gen S_beta = R_alto_beta - R_bajo_beta

keep fecha S_beta R_alto_beta R_bajo_beta
sort fecha

di ""
di "SPREAD BETA VW CONSTRUIDO"
summ S_beta, detail


merge 1:1 fecha using "${shocks}", keep(master match) nogen

di ""
di "DATASET FINAL: " _N " observaciones"

sort fecha
gen long t = _n
tsset t

*PARTE 5: REGRESIONES — SPREAD_BETA --> FOMC

capture program drop construir_fwd
program define construir_fwd
    args varname spread_var k
    quietly {
        capture drop `varname'
        gen double `varname' = 0
        forvalues j = 1/`k' {
            replace `varname' = `varname' + `spread_var'[_n+`j']
        }
        replace `varname' = `varname' / `k'
        replace `varname' = . if _n > _N - `k'
    }
end

di ""
di "REGRESIONES: SPREAD_BETA --> FOMC MPS_ORTH"
di ""

foreach k in 1 2 5 10 20 {
    construir_fwd y_fwd_`k' S_beta `k'
    
    di "Ventana forward: `k' días"
    reg y_fwd_`k' Shock_FOMC_orth if es_fomc_scheduled == 1, robust
    di ""
}

log close
