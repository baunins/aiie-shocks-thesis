* Tesis de Licenciatura en Finanzas - Universidad de San Andrés
*
* INPUTS:
*   - grupos_aiie_balanceados.dta   (output de 01_construir_grupos.do)
*   - Retornos_S&P.csv              (retornos diarios acciones S&P 500)
*   - pesos_VW_para_stata.csv       (pesos VW diarios: fecha, ticker_v, grupo, peso_vw)
*   - Shocks_GPR.dta                (output de Codigo_para_generar_los_shocks_del_GPR.do)
*   - FOMC_Bauer_Swanson.csv        (Bauer & Swanson 2023)
*   - All_Daily_Policy_Data.csv     (EPU - Baker, Bloom & Davis 2016)
*   - USMPD_Monetary_Events.csv     (Acosta et al. 2025)
*
* NOTA: Ajustar rutas en sección RUTAS antes de ejecutar.

clear all
set more off

*RUTAS - AJUSTAR SEGÚN TU COMPUTADORA

global root    "/Users/benjaminaunins/Desktop/FINAL TESIS/Tesis FINAL M2 MCW"
global grupos  "${root}/grupos_aiie_balanceados.dta"
global returns "${root}/Retornos_S&P.csv"
global gpr     "${root}/Shocks_GPR.dta"
global epu     "${root}/All_Daily_Policy_Data.csv"
global outfinal "${root}/Dataset_Final_Spread_Shocks_VW.dta"
global pesos    "${root}/pesos_VW_para_stata.csv"

log using "${root}/Resultados_Regresiones_VW.log", replace

*CONSTRUIR CARTERAS Y SPREAD

use "${grupos}", clear


gen ticker_v = lower(ticker)
replace ticker_v = subinstr(ticker_v, "-", "", .)
replace ticker_v = subinstr(ticker_v, ".", "", .)

levelsof ticker_v if grupo == "alto_aiie", local(L_alto) clean
levelsof ticker_v if grupo == "bajo_aiie", local(L_bajo) clean
levelsof ticker_v, local(L_todos) clean

di "Tickers grupo alto: `L_alto'"
di "Tickers grupo bajo: `L_bajo'"

import delimited "${returns}", clear varnames(1)

gen double fecha = date(date, "YMD")
if fecha[1] == . {
    replace fecha = date(date, "DMY")
}
format fecha %td
drop date
order fecha

ds fecha, not
destring `r(varlist)', replace force

local tickers_ok
foreach v of local L_todos {
    capture confirm variable `v'
    if _rc == 0 {
        local tickers_ok `tickers_ok' `v'
    }
    else {
        di as error "AVISO: ticker `v' no encontrado en CSV de retornos - se excluye"
    }
}
keep fecha `tickers_ok'

local L_alto_ok
foreach v of local L_alto {
    capture confirm variable `v'
    if _rc == 0 local L_alto_ok `L_alto_ok' `v'
}
local L_alto `L_alto_ok'

local L_bajo_ok
foreach v of local L_bajo {
    capture confirm variable `v'
    if _rc == 0 local L_bajo_ok `L_bajo_ok' `v'
}
local L_bajo `L_bajo_ok'

di "Tickers válidos grupo alto: " `:word count `L_alto''
di "Tickers válidos grupo bajo: " `:word count `L_bajo''

preserve
    keep fecha `L_alto'
    egen n_obs = rownonmiss(`L_alto')
    local n_alto : word count `L_alto'
    gen share = n_obs / `n_alto'
    summ fecha if share >= 0.70, meanonly
    local f_alto = r(min)
    di "Fecha inicio grupo alto (70% cobertura): " %td `f_alto'
restore

preserve
    keep fecha `L_bajo'
    egen n_obs = rownonmiss(`L_bajo')
    local n_bajo : word count `L_bajo'
    gen share = n_obs / `n_bajo'
    summ fecha if share >= 0.70, meanonly
    local f_bajo = r(min)
    di "Fecha inicio grupo bajo (70% cobertura): " %td `f_bajo'
restore

* Fecha de inicio común
local f0 = max(`f_alto', `f_bajo')
di "Fecha de inicio común: " %td `f0'
drop if fecha < `f0'

tempfile retornos_wide
save `retornos_wide', replace

preserve
    import delimited "${pesos}", clear varnames(1) stringcols(_all)
    
    gen double fecha_d = date(fecha, "YMD")
    format fecha_d %td
    drop fecha
    rename fecha_d fecha
    
    destring peso_vw, replace force
    
    keep fecha ticker_v grupo peso_vw
    
    tempfile pesos_vw
    save `pesos_vw', replace
restore

use `retornos_wide', clear

local tickers_para_reshape `L_alto' `L_bajo'
rename (`tickers_para_reshape') retorno_=
reshape long retorno_, i(fecha) j(ticker_v) string
rename retorno_ retorno
drop if missing(retorno)


gen grupo = ""
foreach v of local L_alto {
    replace grupo = "alto_aiie" if ticker_v == "`v'"
}
foreach v of local L_bajo {
    replace grupo = "bajo_aiie" if ticker_v == "`v'"
}
drop if grupo == ""


merge 1:1 fecha ticker_v grupo using `pesos_vw', keep(master match)

di ""
di "MERGE RETORNOS x PESOS VW"
tab _merge


keep if _merge == 3
drop _merge

bys fecha grupo: egen suma_pesos = sum(peso_vw)
replace peso_vw = peso_vw / suma_pesos
drop suma_pesos

gen double ret_pond = retorno * peso_vw

collapse (sum) R_grupo=ret_pond (count) n_firmas=retorno, by(fecha grupo)

reshape wide R_grupo n_firmas, i(fecha) j(grupo) string

rename R_grupoalto_aiie R_Tratado
rename R_grupobajo_aiie R_Control
rename n_firmasalto_aiie N_Alto
rename n_firmasbajo_aiie N_Bajo

gen S = R_Tratado - R_Control

di ""
di "SPREAD VW CONSTRUIDO"
summ S, detail
di "Observaciones: " _N
di ""
di "Firmas vivas promedio por dia (alto / bajo):"
summ N_Alto N_Bajo

keep fecha R_Tratado R_Control S N_Alto N_Bajo
sort fecha
order fecha R_Tratado R_Control S N_Alto N_Bajo

tempfile spread_diario
save `spread_diario', replace

*MERGEAR SHOCKS

preserve
    use "${gpr}", clear
    rename date fecha
    keep fecha diff_GPR
    sort fecha
    by fecha: keep if _n == 1
    tempfile gpr_clean
    save `gpr_clean', replace
restore

merge 1:1 fecha using `gpr_clean', keep(master match) nogen
replace diff_GPR = 0 if missing(diff_GPR)
rename diff_GPR Shock_GPR


preserve        
    import delimited "${root}/FOMC_Bauer_Swanson.csv", clear varnames(1)
    
    ds date time, not
    foreach v of varlist `r(varlist)' {
        capture {
            replace `v' = subinstr(`v', ",", ".", .)
            destring `v', replace force
        }
    }
    
    rename date fecha_fomc

    gen fecha = date(fecha_fomc, "YMD")
    format fecha %td
    
    keep fecha mps mps_orth unscheduled
    rename mps Shock_FOMC_raw
    rename mps_orth Shock_FOMC_orth
    
    sort fecha
    by fecha: keep if _n == 1
    
    tempfile fomc_clean
    save `fomc_clean', replace
restore

merge 1:1 fecha using `fomc_clean', keep(master match) nogen

gen byte es_fomc = !missing(Shock_FOMC_orth)
gen byte es_fomc_scheduled = (es_fomc == 1 & unscheduled == 0)

di ""
di "=== FOMC DATES MERGED ==="
count if es_fomc == 1
di "Total FOMC dates: " r(N)
count if es_fomc_scheduled == 1
di "Scheduled FOMC dates: " r(N)


preserve
    import delimited "${epu}", clear varnames(1)
    
    gen fecha = mdy(month, day, year)
    format fecha %td
    
    keep fecha daily_policy_index
    rename daily_policy_index EPU
    
    sort fecha
    gen Shock_EPU = EPU - EPU[_n-1]
    
    drop if missing(Shock_EPU)
    
    sort fecha
    by fecha: keep if _n == 1
    
    tempfile epu_clean
    save `epu_clean', replace
restore

merge 1:1 fecha using `epu_clean', keep(master match) nogen
replace Shock_EPU = 0 if missing(Shock_EPU)


sort fecha
order fecha R_Tratado R_Control S Shock_GPR Shock_FOMC_raw Shock_FOMC_orth ///
      es_fomc es_fomc_scheduled Shock_EPU

save "${outfinal}", replace

di ""
di "DATASET FINAL GUARDADO"
di "Observaciones: " _N
di "Variables: "
describe, short
summ S Shock_GPR Shock_FOMC_orth Shock_EPU, detail

*REGRESIONES
use "${outfinal}", clear
sort fecha
gen long t = _n
tsset t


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
di "REGRESIÓN A: GEOPOLITICAL RISK (GPR)"
di "Caldara & Iacoviello (2022) - Serie diaria"
di "Especificación: Newey-West HAC"
di ""

foreach k in 1 2 5 10 20 {
    construir_fwd y_fwd_`k' S `k'
    
    di "--- Ventana forward: `k' días ---"
    newey y_fwd_`k' Shock_GPR, lag(`k') force
    di ""
}

gen asinh_GPR = asinh(Shock_GPR)
foreach k in 1 5 10 {
    di "--- Robustez asinh, ventana `k' días ---"
    newey y_fwd_`k' asinh_GPR, lag(`k') force
    di ""
}
drop asinh_GPR


di ""
di "REGRESIÓN B: FOMC MONETARY POLICY SURPRISES"
di "Bauer & Swanson (2023) - Por evento FOMC"
di "Especificación: OLS con errores robustos (HC)"
di ""

di "B.1: MPS_ORTH, solo reuniones programadas"
di ""

foreach k in 1 2 5 10 20 {
    construir_fwd y_fwd_`k' S `k'
    
    di "Ventana forward: `k' días"
    reg y_fwd_`k' Shock_FOMC_orth if es_fomc_scheduled == 1, robust
    di ""
}



foreach k in 1 5 10 {
    di "Ventana forward: `k' días"
    reg y_fwd_`k' Shock_FOMC_raw if es_fomc_scheduled == 1, robust
    di ""
}

di "B.3: Robustez - MPS_ORTH, todas las reuniones"
di ""

foreach k in 1 5 10 {
    di "Ventana forward: `k' días"
    reg y_fwd_`k' Shock_FOMC_orth if es_fomc == 1, robust
    di ""
}


di ""
di "REGRESIÓN B-USMPD: FOMC - MP1 del USMPD (Acosta et al. 2025)"
di "Cobertura: 1994-2026"
di "Especificación: OLS con errores robustos (HC)"
di ""

preserve
    import delimited "${root}/USMPD_Monetary_Events.csv", clear varnames(1) delimiter(";")
    
    ds date date_time, not
    foreach v of varlist `r(varlist)' {
        capture {
            replace `v' = subinstr(`v', ",", ".", .)
            destring `v', replace force
        }
    }
    
    gen fecha_usmpd = date(substr(date_time, 1, 10), "YMD")
    format fecha_usmpd %td
    
    keep fecha_usmpd mp1 unscheduled
    rename fecha_usmpd fecha
    rename mp1 Shock_USMPD_MP1
    rename unscheduled Unscheduled_USMPD
    
    gen byte es_usmpd = 1
    gen byte es_usmpd_scheduled = (Unscheduled_USMPD == 0)
    
    sort fecha
    by fecha: keep if _n == 1
    
    tempfile usmpd_clean
    save `usmpd_clean', replace
restore

merge 1:1 fecha using `usmpd_clean', keep(master match) nogen
replace es_usmpd = 0 if missing(es_usmpd)
replace es_usmpd_scheduled = 0 if missing(es_usmpd_scheduled)

sort fecha
tsset t

di "USMPD FOMC dates merged: "
count if es_usmpd == 1
di "Total: " r(N)
count if es_usmpd_scheduled == 1
di "Scheduled: " r(N)


di ""
di "SDs PARA TABLA DE MAGNITUDES - M1 MUESTRA COMPLETA"
di ""

di "SD del spread S (diario)"
summ S, detail

di ""
di "SDs de spread forward (1, 2, 5, 10, 20 días)"
foreach k in 1 2 5 10 20 {
    capture drop _sd_fwd_S_`k'
    construir_fwd _sd_fwd_S_`k' S `k'
}
summ _sd_fwd_S_1 _sd_fwd_S_2 _sd_fwd_S_5 _sd_fwd_S_10 _sd_fwd_S_20

di ""
di "SD shocks diarios (toda la muestra)"
summ Shock_GPR Shock_EPU

di ""
di "SD shocks FOMC (solo dias de reunion programada - Bauer-Swanson)"
summ Shock_FOMC_orth Shock_FOMC_raw if es_fomc_scheduled == 1

di ""
di "SD shocks FOMC (todas las reuniones incluido extraordinarias)"
summ Shock_FOMC_orth Shock_FOMC_raw if es_fomc == 1

di ""
di "SD shock USMPD MP1 (solo reuniones programadas)"
summ Shock_USMPD_MP1 if es_usmpd_scheduled == 1

di ""
di "SD shock USMPD MP1 (todas las reuniones)"
summ Shock_USMPD_MP1 if es_usmpd == 1


di ""
di "USMPD MP1, solo reuniones programadas"
di ""

foreach k in 1 2 5 10 20 {
    construir_fwd y_fwd_`k' S `k'
    
    di "Ventana forward: `k' días"
    reg y_fwd_`k' Shock_USMPD_MP1 if es_usmpd_scheduled == 1, robust
    di ""
}

di "USMPD MP1, todas las reuniones"
di ""

foreach k in 1 5 10 {
    di "Ventana forward: `k' días"
    reg y_fwd_`k' Shock_USMPD_MP1 if es_usmpd == 1, robust
    di ""
}

capture drop zlb
gen byte zlb = 0
replace zlb = 1 if fecha >= td(16dec2008) & fecha <= td(16dec2015)
replace zlb = 1 if fecha >= td(15mar2020) & fecha <= td(16mar2022)

di "USMPD MP1, excluyendo ZLB"
di ""

foreach k in 1 5 10 {
    di "Ventana forward: `k' días"
    reg y_fwd_`k' Shock_USMPD_MP1 if es_usmpd_scheduled == 1 & zlb == 0, robust
    di ""
}


di ""
di "REGRESIÓN C: ECONOMIC POLICY UNCERTAINTY (EPU)"
di "Baker, Bloom & Davis (2016) - Serie diaria"
di "Especificación: Newey-West HAC"
di ""

foreach k in 1 2 5 10 20 {
    construir_fwd y_fwd_`k' S `k'
    
    di "Ventana forward: `k' días"
    newey y_fwd_`k' Shock_EPU, lag(`k') force
    di ""
}


di "Robustez: EPU en niveles"
foreach k in 1 5 10 {
    di "Ventana forward: `k' días"
    newey y_fwd_`k' EPU, lag(`k') force
    di ""
}

*ROBUSTEZ ADICIONAL

di ""
di "ROBUSTEZ: FOMC excluyendo Zero Lower Bound"
di "Excluye: dic 2008 - dic 2015 y mar 2020 - mar 2022"
di ""

capture drop zlb
gen byte zlb = 0
replace zlb = 1 if fecha >= td(16dec2008) & fecha <= td(16dec2015)
replace zlb = 1 if fecha >= td(15mar2020) & fecha <= td(16mar2022)

foreach k in 1 5 10 {
    construir_fwd y_fwd_`k' S `k'
    
    di "Ventana `k' días, excluyendo ZLB"
    reg y_fwd_`k' Shock_FOMC_orth if es_fomc_scheduled == 1 & zlb == 0, robust
    di ""
}


di ""
di "ROBUSTEZ: Sub-períodos (pre vs post nov 2022)"
di ""

gen byte post_chatgpt = (fecha >= td(30nov2022))

foreach shock in GPR EPU {
    di "`shock': Pre-ChatGPT"
    construir_fwd y_fwd_5 S 5
    if "`shock'" == "GPR" {
        newey y_fwd_5 Shock_GPR if post_chatgpt == 0, lag(5) force
    }
    else {
        newey y_fwd_5 Shock_EPU if post_chatgpt == 0, lag(5) force
    }
    di ""
    
    di "`shock': Post-ChatGPT"
    if "`shock'" == "GPR" {
        newey y_fwd_5 Shock_GPR if post_chatgpt == 1, lag(5) force
    }
    else {
        newey y_fwd_5 Shock_EPU if post_chatgpt == 1, lag(5) force
    }
    di ""
}


log close
