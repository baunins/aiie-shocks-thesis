import excel "/Users/francescaparuolo/Desktop/Tesis FINAL con shocks del GPR/shocks_GPR.xls", firstrow clear

format date %td

tsset date
gen diff_GPR = D.GPRD

drop if date < td(02jul2002)

save "/Users/francescaparuolo/Desktop/Tesis FINAL con shocks del GPR/Shocks_GPR.dta", replace
