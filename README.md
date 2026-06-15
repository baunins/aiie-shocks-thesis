# Exposición ocupacional a inteligencia artificial y reacción diferencial de retornos ante shocks macroeconómicos

Repositorio de código, datos y resultados de la tesis de grado:

> **Exposición ocupacional a inteligencia artificial y reacción diferencial de retornos ante shocks macroeconómicos: evidencia para el S&P 500 (2001–2025)**
> Benjamín Aunins y Francesca Sofía Paruolo
> Licenciatura en Finanzas, Universidad de San Andrés, 2026

Este repositorio contiene todo el material necesario para reproducir el análisis
empírico de la tesis: el código de procesamiento y estimación (en Stata), las
bases de datos utilizadas y los resultados (logs) de cada rutina.

---

## Resumen del proyecto

El trabajo investiga si la exposición ocupacional a inteligencia artificial,
medida a través del índice **AIIE** (*AI Industry Implied Exposure*), predice
respuestas diferenciales de los retornos accionarios del S&P 500 ante shocks
macroeconómicos, durante el período 2001–2025. La estrategia compara los grupos
de mayor y menor AIIE mediante un *spread* de retornos, con errores estándar
Newey-West por el solapamiento de ventanas, y contrasta el resultado contra un
placebo basado en clasificación por beta de mercado.

Todo el análisis se realiza bajo dos esquemas de ponderación:
- **Equal Weighted (EW)** — cada empresa pesa igual.
- **Value Weighted / Market Cap Weighted (VW)** — ponderación por capitalización.

---

## Estructura del repositorio

```
.
├── data/                     Bases de datos
│   ├── raw/                  Datos crudos (tal como se obtuvieron de la fuente)
│   └── processed/            Datasets construidos por el código (.dta)
│
├── code/                     Código en Stata (.do)
│   ├── main_analysis/        Análisis principal (cuerpo de la tesis)
│   │   ├── equal_weighted/
│   │   └── value_weighted/
│   └── appendix_A/           Metodología 2 (Apéndice A)
│       ├── equal_weighted/
│       └── value_weighted/
│
└── results/                  Logs de salida de Stata (espeja la estructura de code/)
    ├── main_analysis/
    └── appendix_A/
```

---

## Datos

### `data/raw/` — fuentes crudas

| Archivo | Contenido | Fuente |
|---|---|---|
| `Retornos_SP500.csv` | Retornos diarios de las empresas del S&P 500 | [completar fuente] |
| `VIX_daily.csv` | Índice VIX diario | [completar fuente] |
| `ANFCI_weekly.csv` | Adjusted National Financial Conditions Index (semanal) | Federal Reserve (FRED) |
| `FOMC_Bauer_Swanson.csv` | Sorpresas de política monetaria FOMC | Bauer & Swanson |
| `USMPD_Monetary_Events.csv` | Eventos de política monetaria de EE.UU. | [completar fuente] |
| `All_Daily_Policy_Data.csv` | Datos diarios de política | [completar fuente] |
| `shocks_GPR.xls` | Índice de riesgo geopolítico (GPR) | Caldara & Iacoviello |
| `NFP_PROXY_SHOCK.csv` | Proxy de shock de empleo (Non-Farm Payrolls) | [completar fuente] |

### `data/processed/` — datasets construidos

Estos archivos `.dta` son generados por el código a partir de los datos crudos.
Se incluyen para permitir la verificación directa de los resultados sin necesidad
de reejecutar todo el pipeline.

| Archivo | Generado por |
|---|---|
| `Dataset_Empresas_SP500_AIIE.dta` | `code/appendix_A/.../01_construir_grupos.do` |
| `grupo_alto_aiie.dta` | `code/appendix_A/.../01_construir_grupos.do` |
| `grupo_bajo_aiie.dta` | `code/appendix_A/.../01_construir_grupos.do` |
| `grupos_aiie_balanceados.dta` | `code/appendix_A/.../01_construir_grupos.do` |
| `Dataset_Final_Spread_Shocks.dta` | `code/appendix_A/.../02_spread_y_regresiones.do` |

> **Nota sobre licencias de datos:** todos los datos incluidos en este repositorio
> son de fuentes públicas o de elaboración propia, y pueden redistribuirse.

---

## Cómo reproducir el análisis

**Requisitos:** Stata (versión [completar, p. ej. 17 o superior]).

El orden de ejecución es el siguiente. Antes de correr, ajustá la ruta base
(`cd`) al inicio de cada `.do` para que apunte a tu copia local del repositorio.

### Análisis principal (cuerpo de la tesis)

```stata
* --- Equal Weighted ---
do code/main_analysis/equal_weighted/04_test_prepost_pca_v2.do
do code/main_analysis/equal_weighted/04a_sin_pca_baseline.do
do code/main_analysis/equal_weighted/04b_sin_pca_con_mercado.do
do code/main_analysis/equal_weighted/04c_spread_por_ventana.do

* --- Value Weighted ---
do code/main_analysis/value_weighted/04a_sin_pca_baseline_VW.do
do code/main_analysis/value_weighted/04b_sin_pca_con_mercado_VW.do
do code/main_analysis/value_weighted/04c_spread_por_ventana_VW.do
```

### Apéndice A (metodología 2)

```stata
* --- Equal Weighted ---
do code/appendix_A/equal_weighted/01_construir_grupos.do
do code/appendix_A/equal_weighted/02_spread_y_regresiones.do
do code/appendix_A/equal_weighted/03_test_placebo_beta.do

* --- Value Weighted ---
do code/appendix_A/value_weighted/02_spread_y_regresiones_VW.do
do code/appendix_A/value_weighted/03_test_placebo_beta_VW.do
```

Cada rutina genera un `.log` correspondiente en la carpeta `results/`, que
contiene la salida completa (tablas de regresión, tests, etc.) reportada en la
tesis.

---

## Cómo citar

Si utilizás este material, por favor citá la tesis:

> Aunins, B. y Paruolo, F. S. (2026). *Exposición ocupacional a inteligencia
> artificial y reacción diferencial de retornos ante shocks macroeconómicos:
> evidencia para el S&P 500 (2001–2025)*. Tesis de grado, Licenciatura en
> Finanzas, Universidad de San Andrés.
> Repositorio: https://github.com/[usuario]/aiie-shocks-thesis

---

## Licencias

- **Código** (`code/`): [MIT](LICENSE)
- **Datos y resultados** (`data/`, `results/`): [CC-BY 4.0](LICENSE-data.md)
