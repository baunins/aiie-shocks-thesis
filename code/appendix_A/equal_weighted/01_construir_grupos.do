* Tesis de Licenciatura en Finanzas - Universidad de San Andrés
* 
* INPUT:  Dataset_Empresas_S_P_con_Ticker_y_AIIE.dta
*
* NOTA: Ajustar las rutas en la sección "RUTAS" antes de ejecutar.

clear all
set more off

global input_path "/Users/benjaminaunins/Desktop/FINAL TESIS/Tesis FINAL M2"

global output_path "/Users/benjaminaunins/Desktop/FINAL TESIS/Tesis FINAL M2"

*Cargar datos y eliminar duplicados

use "${input_path}/Dataset_Empresas_S&P_con_Ticker_y_AIIE.dta", clear

di "=== Observaciones iniciales: " _N " ==="

bysort ticker: gen _dup = _n
keep if _dup == 1
drop _dup

di "=== Observaciones tras eliminar duplicados: " _N " ==="

*Filtrar sectores con suficiente variación intra-sector de AIIE

gen sector_viable = 0
replace sector_viable = 1 if gics_sector == "Consumer Discretionary"
replace sector_viable = 1 if gics_sector == "Industrials"
replace sector_viable = 1 if gics_sector == "Information Technology"
replace sector_viable = 1 if gics_sector == "Materials"

di ""
di "=== SECTORES EXCLUIDOS ==="
di "Financials:              IQR = 0.16 (casi sin variación interna)"
di "Energy:                  IQR = 0.00 (sin variación interna)"
di "Utilities:               IQR = 0.00 (sin variación interna)"
di "Real Estate:             IQR = 0.00 (sin variación interna)"
di "Health Care:             IQR = 0.23 (variación insuficiente)"
di "Consumer Staples:        IQR = 0.46 (variación insuficiente)"
di "Communication Services:  IQR = 0.36 (variación insuficiente)"
di ""

keep if sector_viable == 1
drop sector_viable

di "=== Firmas en sectores viables: " _N " ==="

*Calcular cuartiles de AIIE dentro de cada sector

bysort gics_sector: egen p25_aiie = pctile(aiie), p(25)
bysort gics_sector: egen p75_aiie = pctile(aiie), p(75)

gen grupo_raw = ""
replace grupo_raw = "alto"  if aiie >= p75_aiie
replace grupo_raw = "bajo"  if aiie <= p25_aiie
replace grupo_raw = "medio" if grupo_raw == ""

di ""
di "=== DISTRIBUCIÓN POR SECTOR ANTES DE BALANCEAR ==="
tab gics_sector grupo_raw

*Balancear grupos (mismo número de firmas por sector en cada grupo)

bysort gics_sector grupo_raw: gen n_sector_grupo = _N if grupo_raw != "medio"

count if gics_sector == "Consumer Discretionary" & grupo_raw == "alto"
local n_cd_alto = r(N)
count if gics_sector == "Consumer Discretionary" & grupo_raw == "bajo"
local n_cd_bajo = r(N)
local n_cd = min(`n_cd_alto', `n_cd_bajo')

count if gics_sector == "Industrials" & grupo_raw == "alto"
local n_ind_alto = r(N)
count if gics_sector == "Industrials" & grupo_raw == "bajo"
local n_ind_bajo = r(N)
local n_ind = min(`n_ind_alto', `n_ind_bajo')

count if gics_sector == "Information Technology" & grupo_raw == "alto"
local n_it_alto = r(N)
count if gics_sector == "Information Technology" & grupo_raw == "bajo"
local n_it_bajo = r(N)
local n_it = min(`n_it_alto', `n_it_bajo')

count if gics_sector == "Materials" & grupo_raw == "alto"
local n_mat_alto = r(N)
count if gics_sector == "Materials" & grupo_raw == "bajo"
local n_mat_bajo = r(N)
local n_mat = min(`n_mat_alto', `n_mat_bajo')

di ""
di "FIRMAS POR SECTOR (BALANCEADO)"
di "Consumer Discretionary: `n_cd' por lado (alto: `n_cd_alto', bajo: `n_cd_bajo')"
di "Industrials:            `n_ind' por lado (alto: `n_ind_alto', bajo: `n_ind_bajo')"
di "Information Technology: `n_it' por lado (alto: `n_it_alto', bajo: `n_it_bajo')"
di "Materials:              `n_mat' por lado (alto: `n_mat_alto', bajo: `n_mat_bajo')"
local total = `n_cd' + `n_ind' + `n_it' + `n_mat'
di "TOTAL:                  `total' firmas por grupo"
di ""

gsort gics_sector -aiie
bysort gics_sector: gen rank_desc = _n if grupo_raw == "alto"

sort gics_sector aiie
bysort gics_sector: gen rank_asc = _n if grupo_raw == "bajo"

gen seleccionada = 0

replace seleccionada = 1 if gics_sector == "Consumer Discretionary" ///
    & grupo_raw == "alto" & rank_desc <= `n_cd'
replace seleccionada = 1 if gics_sector == "Consumer Discretionary" ///
    & grupo_raw == "bajo" & rank_asc <= `n_cd'

replace seleccionada = 1 if gics_sector == "Industrials" ///
    & grupo_raw == "alto" & rank_desc <= `n_ind'
replace seleccionada = 1 if gics_sector == "Industrials" ///
    & grupo_raw == "bajo" & rank_asc <= `n_ind'

replace seleccionada = 1 if gics_sector == "Information Technology" ///
    & grupo_raw == "alto" & rank_desc <= `n_it'
replace seleccionada = 1 if gics_sector == "Information Technology" ///
    & grupo_raw == "bajo" & rank_asc <= `n_it'

replace seleccionada = 1 if gics_sector == "Materials" ///
    & grupo_raw == "alto" & rank_desc <= `n_mat'
replace seleccionada = 1 if gics_sector == "Materials" ///
    & grupo_raw == "bajo" & rank_asc <= `n_mat'

keep if seleccionada == 1

*Crear variable de grupo final y limpiar


gen grupo = ""
replace grupo = "alto_aiie" if grupo_raw == "alto"
replace grupo = "bajo_aiie" if grupo_raw == "bajo"

di ""
di "VERIFICACIONES FINALES"
tab grupo
tab gics_sector grupo

di ""
di "AIIE POR GRUPO"
tabstat aiie, by(grupo) stats(n mean sd min max)

di ""
di "AIIE POR SECTOR Y GRUPO"
tabstat aiie, by(gics_sector) stats(n mean sd min max)

*Limpiar variables auxiliares y guardar

drop p25_aiie p75_aiie grupo_raw n_sector_grupo rank_desc rank_asc seleccionada

order ticker company gics_sector industry_title aiie grupo

save "${output_path}/grupos_aiie_balanceados.dta", replace
di "Guardado: grupos_aiie_balanceados.dta"

preserve
keep if grupo == "alto_aiie"
save "${output_path}/grupo_alto_aiie.dta", replace
di "Guardado: grupo_alto_aiie.dta"
restore

preserve
keep if grupo == "bajo_aiie"
save "${output_path}/grupo_bajo_aiie.dta", replace
di "Guardado: grupo_bajo_aiie.dta"
restore

*Mostrar listado final de firmas para verificación visual

di ""
di "  GRUPO ALTO AIIE"
sort gics_sector aiie
list ticker company gics_sector aiie if grupo == "alto_aiie", ///
    sep(0) noobs

di ""
di "  GRUPO BAJO AIIE"
list ticker company gics_sector aiie if grupo == "bajo_aiie", ///
    sep(0) noobs

