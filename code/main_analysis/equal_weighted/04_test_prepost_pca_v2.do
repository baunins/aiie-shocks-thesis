* Tesis de Licenciatura en Finanzas - Universidad de San Andrés
* Aunins & Paruolo
*
* INPUTS:
*   - Dataset_Empresas_S&P_con_Ticker_y_AIIE.dta
*   - Retornos_S&P.csv
*   - FOMC_Bauer_Swanson.csv
*   - Shocks_GPR.dta
*   - All_Daily_Policy_Data.csv
*   - NFP_shock_proxy_2002_2025.csv

clear all
set more off
set matsize 10000

global root "/Users/benjaminaunins/Desktop/FINAL TESIS/Tesis FINAL M2"

capture log close
log using "/Users/benjaminaunins/Desktop/FINAL TESIS/Tesis FINAL M1/Resultados_PrePost_PCA.log", replace

di "============================================================"
di " TEST PRE/POST ChatGPT CON PCA"
di " Fecha de ejecución: $S_DATE $S_TIME"
di "============================================================"
di ""

* CONSTRUIR GRUPOS BALANCEADOS

di "*** PARTE 1: Construir grupos balanceados ***"
di ""

use "${root}/Dataset_Empresas_S&P_con_Ticker_y_AIIE.dta", clear
duplicates drop ticker, force

keep if inlist(gics_sector, "Consumer Discretionary", "Industrials", ///
    "Information Technology", "Materials")

gen ticker_v = lower(ticker)
replace ticker_v = subinstr(ticker_v, "-", "", .)
replace ticker_v = subinstr(ticker_v, ".", "", .)


bysort gics_sector: egen p25_aiie = pctile(aiie), p(25)
bysort gics_sector: egen p75_aiie = pctile(aiie), p(75)

gen grupo = ""
replace grupo = "alto" if aiie >= p75_aiie
replace grupo = "bajo" if aiie <= p25_aiie


gen selec = 0


count if gics_sector == "Consumer Discretionary" & grupo == "alto"
local n_cd_alto = r(N)
count if gics_sector == "Consumer Discretionary" & grupo == "bajo"
local n_cd_bajo = r(N)
local n_cd = min(`n_cd_alto', `n_cd_bajo')

count if gics_sector == "Industrials" & grupo == "alto"
local n_ind_alto = r(N)
count if gics_sector == "Industrials" & grupo == "bajo"
local n_ind_bajo = r(N)
local n_ind = min(`n_ind_alto', `n_ind_bajo')

count if gics_sector == "Information Technology" & grupo == "alto"
local n_it_alto = r(N)
count if gics_sector == "Information Technology" & grupo == "bajo"
local n_it_bajo = r(N)
local n_it = min(`n_it_alto', `n_it_bajo')

count if gics_sector == "Materials" & grupo == "alto"
local n_mat_alto = r(N)
count if gics_sector == "Materials" & grupo == "bajo"
local n_mat_bajo = r(N)
local n_mat = min(`n_mat_alto', `n_mat_bajo')

di "Consumer Discretionary: `n_cd' por lado"
di "Industrials: `n_ind' por lado"
di "Information Technology: `n_it' por lado"
di "Materials: `n_mat' por lado"


gsort gics_sector -aiie
bysort gics_sector: gen rank_desc = _n if grupo == "alto"

sort gics_sector aiie
bysort gics_sector: gen rank_asc = _n if grupo == "bajo"

replace selec = 1 if gics_sector == "Consumer Discretionary" & grupo == "alto" & rank_desc <= `n_cd'
replace selec = 1 if gics_sector == "Consumer Discretionary" & grupo == "bajo" & rank_asc <= `n_cd'
replace selec = 1 if gics_sector == "Industrials" & grupo == "alto" & rank_desc <= `n_ind'
replace selec = 1 if gics_sector == "Industrials" & grupo == "bajo" & rank_asc <= `n_ind'
replace selec = 1 if gics_sector == "Information Technology" & grupo == "alto" & rank_desc <= `n_it'
replace selec = 1 if gics_sector == "Information Technology" & grupo == "bajo" & rank_asc <= `n_it'
replace selec = 1 if gics_sector == "Materials" & grupo == "alto" & rank_desc <= `n_mat'
replace selec = 1 if gics_sector == "Materials" & grupo == "bajo" & rank_asc <= `n_mat'

drop rank_desc rank_asc

keep if selec == 1
keep ticker_v grupo gics_sector aiie

di ""
di "Grupo alto: "
count if grupo == "alto"
di "Grupo bajo: "
count if grupo == "bajo"
di ""
tab gics_sector grupo


levelsof ticker_v if grupo == "alto", local(L_alto) clean
levelsof ticker_v if grupo == "bajo", local(L_bajo) clean

tempfile groupinfo
save `groupinfo', replace

*CARGAR RETORNOS

di ""
di "*** PARTE 2: Cargar retornos ***"

import delimited "${root}/Retornos_S&P.csv", clear varnames(1)

gen double fecha = date(date, "YMD")
if fecha[1] == . {
    replace fecha = date(date, "DMY")
}
format fecha %td
drop date
order fecha

ds fecha, not
destring `r(varlist)', replace force

tempfile returns_all
save `returns_all', replace

di "Retornos cargados. Obs totales: " _N


*CARGAR Y PREPARAR SHOCKS

di ""
di "*** PARTE 3: Cargar shocks ***"

preserve
    import delimited "${root}/FOMC_Bauer_Swanson.csv", clear varnames(1)
    
    ds date, not
    foreach v of varlist `r(varlist)' {
        capture {
            replace `v' = subinstr(`v', ",", ".", .)
            destring `v', replace force
        }
    }
    
    gen fecha = date(date, "YMD")
    format fecha %td
    
    keep fecha mps mps_orth unscheduled
    rename mps Shock_FOMC_raw
    rename mps_orth Shock_FOMC_orth
    
    gen byte es_fomc = 1
    gen byte es_fomc_scheduled = (!missing(Shock_FOMC_orth) & unscheduled == 0)
    
    sort fecha
    by fecha: keep if _n == 1
    
    tempfile fomc
    save `fomc', replace
    di "FOMC cargado: " _N " fechas"
restore

preserve
    use "${root}/Shocks_GPR.dta", clear
    rename date fecha
    keep fecha diff_GPR
    rename diff_GPR Shock_GPR
    
    sort fecha
    by fecha: keep if _n == 1
    
    tempfile gpr
    save `gpr', replace
    di "GPR cargado: " _N " fechas"
restore

preserve
    import delimited "${root}/All_Daily_Policy_Data.csv", clear varnames(1)
    
    capture destring day month year daily_policy_index, replace force
    
    gen fecha = mdy(month, day, year)
    format fecha %td
    
    sort fecha
    gen Shock_EPU = daily_policy_index - daily_policy_index[_n-1]
    
    keep fecha Shock_EPU
    drop if missing(fecha)
    
    sort fecha
    by fecha: keep if _n == 1
    
    tempfile epu
    save `epu', replace
    di "EPU cargado: " _N " fechas"
restore

preserve
    import delimited "/Users/benjaminaunins/Desktop/FINAL TESIS/Tesis FINAL M1/NFP PROXY SHOCK.csv", clear varnames(1)
    

    gen fecha = date(release_date, "YMD")
    format fecha %td
    drop release_date
    
    capture rename shock_nfp      Shock_NFP
    capture rename shock_nfp_norm Shock_NFP_norm
    capture rename Shock_Nfp      Shock_NFP
    capture rename Shock_Nfp_Norm Shock_NFP_norm
    
    keep fecha Shock_NFP Shock_NFP_norm
    
    drop if missing(Shock_NFP)
    
    sort fecha
    by fecha: keep if _n == 1
    
    tempfile nfp
    save `nfp', replace
    di "NFP cargado: " _N " fechas de release"
restore

preserve
    import delimited "/Users/benjaminaunins/Desktop/FINAL TESIS/Tesis FINAL M1/ANFCI_weekly.csv", clear varnames(1)
    
    gen fecha = date(date, "YMD")
    format fecha %td
    drop date
    
    sort fecha
    gen Shock_ANFCI = anfci - anfci[_n-1]
    
    keep fecha Shock_ANFCI
    drop if missing(Shock_ANFCI)
    
    sort fecha
    by fecha: keep if _n == 1
    
    tempfile anfci
    save `anfci', replace
    di "ANFCI cargado: " _N " fechas"
restore

preserve
	import delimited "/Users/benjaminaunins/Desktop/FINAL TESIS/Tesis FINAL M1/VIX_daily.csv", clear varnames(nonames) rowrange(4:)
	rename v1 fecha_str
	rename v2 VIX_close
    
    
    gen fecha = date(fecha_str, "YMD")
    format fecha %td
    drop if missing(fecha)
    
    destring VIX_close, replace force
    
    sort fecha
    gen Shock_VIX = VIX_close - VIX_close[_n-1]
    
    keep fecha Shock_VIX
    drop if missing(Shock_VIX)
    
    sort fecha
    by fecha: keep if _n == 1
    
    tempfile vix
    save `vix', replace
    di "VIX cargado: " _N " fechas"
restore

*DEFINIR PROGRAMA PARA PROCESAR UNA VENTANA

capture program drop procesar_ventana
program define procesar_ventana
    args ventana_nombre fecha_inicio fecha_fin
    
    di ""
    di "============================================================"
    di " PROCESANDO VENTANA: `ventana_nombre'"
    di " Desde: `fecha_inicio' hasta: `fecha_fin'"
    di "============================================================"
    di ""
    
    di "Paso 1: Filtrar retornos..."
    
    drop if fecha < `fecha_inicio' | fecha > `fecha_fin'
    
    local N_dias = _N
    di "  Días de trading en ventana: `N_dias'"
    
    di "Paso 2: Limpiar stocks con poca cobertura..."
    
    ds fecha, not
    local all_stocks `r(varlist)'
    local n_total : word count `all_stocks'
    
    local stocks_ok ""
    local dropped = 0
    foreach v of local all_stocks {
        quietly count if !missing(`v')
        if r(N) >= `N_dias' * 0.80 {
            local stocks_ok "`stocks_ok' `v'"
        }
        else {
            drop `v'
            local ++dropped
        }
    }
    local n_ok : word count `stocks_ok'
    di "  Stocks con >=80% cobertura: `n_ok' (eliminados: `dropped')"
    
    foreach v of local stocks_ok {
        quietly replace `v' = 0 if missing(`v')
    }
    
    di "Paso 3: PCA sobre `n_ok' stocks..."
    
    quietly pca `stocks_ok'
    
    matrix Ev = e(Ev)
    local total_var = `n_ok' 
    local cum = 0
    local K = 0
    local max_check = min(`n_ok', 50) 
    forvalues i = 1/`max_check' {
        local cum = `cum' + Ev[1,`i']
        if `cum'/`total_var' >= 0.50 & `K' == 0 {
            local K = `i'
        }
    }
    
    local pct_var = round(`cum'/`total_var' * 100, 0.1)
    
    if `K' == 0 {
        local K = 15
        local cum = 0
        forvalues i = 1/15 {
            local cum = `cum' + Ev[1,`i']
        }
        local pct_var = round(`cum'/`total_var' * 100, 0.1)
    }
    
    di "  Componentes para >=50% varianza: `K'"
    di "  Varianza explicada por `K' componentes: `pct_var'%"
    
    quietly pca `stocks_ok', components(`K')
    

    local scorevars ""
    forvalues i = 1/`K' {
        local scorevars "`scorevars' _pcscore`i'"
    }
    predict _pcscore*, score
    

    di "Paso 4: Construir índices equal-weighted..."

    local alto_ok ""
    foreach v of global G_alto {
        capture confirm variable `v'
        if _rc == 0 {
            local alto_ok "`alto_ok' `v'"
        }
    }
    
    local bajo_ok ""
    foreach v of global G_bajo {
        capture confirm variable `v'
        if _rc == 0 {
            local bajo_ok "`bajo_ok' `v'"
        }
    }
    
    local n_alto : word count `alto_ok'
    local n_bajo : word count `bajo_ok'
    di "  Grupo alto: `n_alto' tickers disponibles"
    di "  Grupo bajo: `n_bajo' tickers disponibles"
    
    egen R_alto = rowmean(`alto_ok')
    egen R_bajo = rowmean(`bajo_ok')
    

    di "Paso 5: Obtener retornos idiosincrásticos (residuos de PCA)..."
    

    quietly reg R_alto `scorevars'
    local r2_alto = round(e(r2) * 100, 0.1)
    predict resid_alto, residuals
    

    quietly reg R_bajo `scorevars'
    local r2_bajo = round(e(r2) * 100, 0.1)
    predict resid_bajo, residuals
    
    di "  R² del PCA sobre grupo alto: `r2_alto'%"
    di "  R² del PCA sobre grupo bajo: `r2_bajo'%"
    

    di "Paso 6: Merge shocks..."
    
    sort fecha
    merge 1:1 fecha using "$fomc_file", keep(master match) nogen
    sort fecha
    merge 1:1 fecha using "$gpr_file", keep(master match) nogen
    sort fecha
    merge 1:1 fecha using "$epu_file", keep(master match) nogen
    sort fecha
    merge 1:1 fecha using "$nfp_file", keep(master match) nogen
	sort fecha                                                       
    merge 1:1 fecha using "$anfci_file", keep(master match) nogen  
    sort fecha                                                     
    merge 1:1 fecha using "$vix_file", keep(master match) nogen    
    

    gen byte es_nfp = !missing(Shock_NFP)
    
    replace es_fomc = 0 if missing(es_fomc)
	replace es_fomc_scheduled = 0 if missing(es_fomc_scheduled)

	sort fecha
	tempvar t_index
	gen long `t_index' = _n
	tsset `t_index'
    

    di ""
    di "=========================================="
    di " RESULTADOS - `ventana_nombre'"
    di "=========================================="
    

    di ""
    di "--- FOMC MPS_ORTH (mismo día, reuniones programadas) ---"
    
    di "  GRUPO ALTO AIIE:"
    quietly count if es_fomc_scheduled == 1 & !missing(resid_alto) & !missing(Shock_FOMC_orth)
    di "  N = " r(N)
    reg resid_alto Shock_FOMC_orth if es_fomc_scheduled == 1, robust
    
    di ""
    di "  GRUPO BAJO AIIE:"
    reg resid_bajo Shock_FOMC_orth if es_fomc_scheduled == 1, robust
    

    di ""
    di "--- FOMC MPS raw (mismo día, reuniones programadas) ---"
    
    di "  GRUPO ALTO AIIE:"
    reg resid_alto Shock_FOMC_raw if es_fomc_scheduled == 1, robust
    
    di ""
    di "  GRUPO BAJO AIIE:"
    reg resid_bajo Shock_FOMC_raw if es_fomc_scheduled == 1, robust

    di ""
    di "--- FOMC MPS_ORTH con ventanas forward ---"
    
    foreach k in 1 5 10 20 {

        capture drop fwd_alto_`k' fwd_bajo_`k'
        quietly {
            gen double fwd_alto_`k' = 0
            gen double fwd_bajo_`k' = 0
            forvalues j = 1/`k' {
                replace fwd_alto_`k' = fwd_alto_`k' + resid_alto[_n+`j']
                replace fwd_bajo_`k' = fwd_bajo_`k' + resid_bajo[_n+`j']
            }
            replace fwd_alto_`k' = fwd_alto_`k' / `k'
            replace fwd_bajo_`k' = fwd_bajo_`k' / `k'
            replace fwd_alto_`k' = . if _n > _N - `k'
            replace fwd_bajo_`k' = . if _n > _N - `k'
        }
        
        di ""
        di "  Ventana forward `k' días:"
        di "  GRUPO ALTO:"
        reg fwd_alto_`k' Shock_FOMC_orth if es_fomc_scheduled == 1, robust
        di "  GRUPO BAJO:"
        reg fwd_bajo_`k' Shock_FOMC_orth if es_fomc_scheduled == 1, robust
    }
    

    di ""
    di "--- GPR (mismo día) ---"
    
    di "  GRUPO ALTO AIIE:"
    newey resid_alto Shock_GPR, lag(1) force
    
    di "  GRUPO BAJO AIIE:"
    newey resid_bajo Shock_GPR, lag(1) force
    

    di ""
    di "--- EPU (mismo día) ---"
    
    di "  GRUPO ALTO AIIE:"
    newey resid_alto Shock_EPU, lag(1) force
    
    di "  GRUPO BAJO AIIE:"
    newey resid_bajo Shock_EPU, lag(1) force
    

    di ""
    di "--- NFP Surprise proxy (mismo dia de release, ~12/año) ---"
    di "  Nota: Shock_NFP = actual_t - actual_{t-1} (proxy sin consenso)"
    di "  Shock_NFP_norm = normalizado por std excluyendo COVID 2020"
    
    di "  GRUPO ALTO AIIE:"
    quietly count if es_nfp == 1 & !missing(resid_alto) & !missing(Shock_NFP_norm)
    di "  N = " r(N)
    reg resid_alto Shock_NFP_norm if es_nfp == 1, robust
    
    di ""
    di "  GRUPO BAJO AIIE:"
    quietly count if es_nfp == 1 & !missing(resid_bajo) & !missing(Shock_NFP_norm)
    di "  N = " r(N)
    reg resid_bajo Shock_NFP_norm if es_nfp == 1, robust
    

    di ""
    di "--- NFP con ventanas forward ---"
    
    foreach k in 1 5 10 20 {
        capture drop fwd_nfp_alto_`k' fwd_nfp_bajo_`k'
        quietly {
            gen double fwd_nfp_alto_`k' = 0
            gen double fwd_nfp_bajo_`k' = 0
            forvalues j = 1/`k' {
                replace fwd_nfp_alto_`k' = fwd_nfp_alto_`k' + resid_alto[_n+`j']
                replace fwd_nfp_bajo_`k' = fwd_nfp_bajo_`k' + resid_bajo[_n+`j']
            }
            replace fwd_nfp_alto_`k' = fwd_nfp_alto_`k' / `k'
            replace fwd_nfp_bajo_`k' = fwd_nfp_bajo_`k' / `k'
            replace fwd_nfp_alto_`k' = . if _n > _N - `k'
            replace fwd_nfp_bajo_`k' = . if _n > _N - `k'
        }
        
        di ""
        di "  Ventana forward `k' dias:"
        di "  GRUPO ALTO:"
        reg fwd_nfp_alto_`k' Shock_NFP_norm if es_nfp == 1, robust
        di "  GRUPO BAJO:"
        reg fwd_nfp_bajo_`k' Shock_NFP_norm if es_nfp == 1, robust
    }
	

	di ""
	di "--- ANFCI - Chicago Fed Financial Conditions (semanal) ---"
	di "  Nota: solo días de release semanal (~50-60 obs por ventana)"


	capture drop es_anfci
	gen byte es_anfci = !missing(Shock_ANFCI)
	
	di "  GRUPO ALTO AIIE:"
	quietly count if es_anfci == 1 & !missing(resid_alto) & !missing(Shock_ANFCI)
	di "  N = " r(N)
	reg resid_alto Shock_ANFCI if es_anfci == 1, robust

	di "  GRUPO BAJO AIIE:"
	quietly count if es_anfci == 1 & !missing(resid_bajo) & !missing(Shock_ANFCI)
	di "  N = " r(N)
	reg resid_bajo Shock_ANFCI if es_anfci == 1, robust
	
             
    di ""
    di "--- VIX Spike (diario) ---"
    di "  Nota: Shock_VIX = primera diferencia diaria del VIX"
    di "  GRUPO ALTO AIIE:"
    quietly count if !missing(Shock_VIX) & !missing(resid_alto)
    di "  N = " r(N)
    newey resid_alto Shock_VIX, lag(1) force
    di "  GRUPO BAJO AIIE:"
    quietly count if !missing(Shock_VIX) & !missing(resid_bajo)
    di "  N = " r(N)
    newey resid_bajo Shock_VIX, lag(1) force       
 
	
    di ""
    di "=========================================="
    di " FIN VENTANA `ventana_nombre'"
    di "=========================================="
    di ""
    
end

*EJECUTAR PARA AMBAS VENTANAS

global G_alto `L_alto'
global G_bajo `L_bajo'

tempfile fomc_saved gpr_saved epu_saved nfp_saved anfci_saved vix_saved

use `fomc', clear
save `fomc_saved', replace
global fomc_file "`fomc_saved'"

use `gpr', clear
save `gpr_saved', replace
global gpr_file "`gpr_saved'"

use `epu', clear
save `epu_saved', replace
global epu_file "`epu_saved'"

use `nfp', clear
save `nfp_saved', replace
global nfp_file "`nfp_saved'"

use `anfci', clear
save `anfci_saved', replace 
global anfci_file "`anfci_saved'"

use `vix', clear
save `vix_saved', replace
global vix_file "`vix_saved'"

use `returns_all', clear
procesar_ventana "V1_Pre_ChatGPT" `=td(31dec2018)' `=td(30jun2022)'

use `returns_all', clear
procesar_ventana "V2_Post_ChatGPT" `=td(31dec2022)' `=td(31dec2025)'


*RESUMEN COMPARATIVO


di ""
di "================================================================"
di " RESUMEN COMPARATIVO"
di "================================================================"
di ""
di "Interpretación:"
di ""
di "Si en V1 (pre-ChatGPT) los betas de ambos grupos son similares,"
di "y en V2 (post-ChatGPT) divergen, esto sugiere que la irrupción"
di "masiva de AI cambió la sensibilidad de las firmas expuestas."
di ""
di "Si el efecto aparece en ambas ventanas, el AIIE captura una"
di "característica estructural estable (composición ocupacional →"
di "liviandad de activos → resiliencia a tasas) que opera"
di "independientemente de la adopción masiva de AI."
di ""
di "NFP: ~12 obs/año por ventana → mayor poder que FOMC (8/año)."
di "Shock = diff(actual as-released), proxy sin consenso Bloomberg."
di "Normalizado por std excluyendo COVID 2020."
di ""
di "Ambos resultados son informativos y defendibles."
di ""
di "================================================================"
di " FIN DEL TEST PRE/POST ChatGPT"
di "================================================================"

log close

di ""
di "=== Resultados guardados en Resultados_PrePost_PCA.log ==="
