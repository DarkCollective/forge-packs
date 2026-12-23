\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ constants: a grouped library of physical constants over the qty pack (MATH.md M5.6). The constants the qty pack
\ already holds (unitlib:constants) are not repeated: this pack adds the others, as a unitlib value, and a table of
\ names, groups and sources that covers both.
\
\   constants:lib      ( -- ext{unitlib} )         unitlib:constants with the constants of this pack
\   constants:describe ( name:str -- str )         one constant: value, uncertainty, status, source
\   constants:value    ( name:str -- str )         one constant as a quantity, to feed quantity ops
\   constants:group    ( group:str -- str )        the constants of a group, or the groups
\   constants:search   ( query:str -- str )        the constants whose symbol, name or group holds the text
\
\ Sources (the year of each entry is in the library text, {year=...})
\   CODATA 2022  NIST, "Fundamental Physical Constants, Complete Listing", 2022 CODATA adjustment (published 2024),
\                https://physics.nist.gov/cuu/Constants/Table/allascii.txt, retrieved 2026-12-23. Measured values and
\                standard uncertainties are the printed digits with the grouping spaces removed. A value that is exact
\                and rational in the SI defining constants is written as that fraction (hbar, G_0 and c_1 carry pi as
\                the atom @pi); the two Wien constants are transcendental and keep the digits NIST prints.
\   IAU 2015     Resolution B3, nominal solar and planetary conversion constants (text: arXiv:1510.07674), and
\                Resolution B2, zero point of the bolometric magnitude scale (arXiv:1510.06262), retrieved 2026-12-23.
\   WGS 84       the four defining parameters as NGA states them for WGS 84 (G1674), 2012,
\                https://www.unoosa.org/pdf/icg/2012/template/WGS_84.pdf, retrieved 2026-12-23.
IN: constants

\ ---- the data ----

\ The constants this pack adds, in the text form of a unitlib.
MEMO: _added ( -- ext{unitlib} )
  "[const]
hbar = 132521403/400000000000000000000000000000000000000000[J*s/@pi] {year=2022}
Z_0 = 376.730313412[ohm] {year=2022, u=0.000000059}
G_0 = 213914163877964163/2760862562500000000000[S] {year=2022}
K_J = 21362355120000000000000/44173801[Hz/V] {year=2022}
R_K = 5521725125000000000000/213914163877964163[ohm] {year=2022}
Phi_0 = 44173801/21362355120000000000000[Wb] {year=2022}
K_J90 = 483597.9e9[Hz/V] {year=2022}
R_K90 = 25812.807[ohm] {year=2022}
E_h = 4.3597447222060e-18[J] {year=2022, u=0.0000000000048e-18}
mu_B = 9.2740100657e-24[J/T] {year=2022, u=0.0000000029e-24}
r_e = 2.8179403205e-15[m] {year=2022, u=0.0000000013e-15}
lambda_C = 2.42631023538e-12[m] {year=2022, u=0.00000000076e-12}
lambdabar_C = 3.8615926744e-13[m] {year=2022, u=0.0000000012e-13}
sigma_e = 6.6524587051e-29[m^2] {year=2022, u=0.0000000062e-29}
alpha_inv = 137.035999177[1] {year=2022, u=0.000000021}
kappa_circ = 3.6369475467e-4[m^2/s] {year=2022, u=0.0000000011e-4}
a_e = 1.15965218046e-3[1] {year=2022, u=0.00000000018e-3}
g_e = -2.00231930436092[1] {year=2022, u=0.00000000000036}
mu_e = -9.2847646917e-24[J/T] {year=2022, u=0.0000000029e-24}
gamma_e = 1.76085962784e11[1/(s*T)] {year=2022, u=0.00000000055e11}
e_over_m_e = -1.75882000838e11[C/kg] {year=2022, u=0.00000000055e11}
mp_over_me = 1836.152673426[1] {year=2022, u=0.000000032}
g_p = 5.5856946893[1] {year=2022, u=0.0000000016}
mu_p = 1.41060679545e-26[J/T] {year=2022, u=0.00000000060e-26}
gamma_p = 2.6752218708e8[1/(s*T)] {year=2022, u=0.0000000011e8}
r_p = 8.4075e-16[m] {year=2022, u=0.0064e-16}
lambda_C_p = 1.32140985360e-15[m] {year=2022, u=0.00000000041e-15}
g_neutron = -3.82608552[1] {year=2022, u=0.00000090}
mu_neutron = -9.6623653e-27[J/T] {year=2022, u=0.0000023e-27}
gamma_n = 1.83247174e8[1/(s*T)] {year=2022, u=0.00000043e8}
lambda_C_n = 1.31959090382e-15[m] {year=2022, u=0.00000000067e-15}
dm_np = 2.30557461e-30[kg] {year=2022, u=0.00000067e-30}
m_mu = 1.883531627e-28[kg] {year=2022, u=0.000000042e-28}
g_mu = -2.00233184123[1] {year=2022, u=0.00000000082}
a_mu = 1.16592062e-3[1] {year=2022, u=0.00000041e-3}
mu_mu = -4.49044830e-26[J/T] {year=2022, u=0.00000010e-26}
m_tau = 3.16754e-27[kg] {year=2022, u=0.00021e-27}
m_d = 3.3435837768e-27[kg] {year=2022, u=0.0000000010e-27}
m_t = 5.0073567512e-27[kg] {year=2022, u=0.0000000016e-27}
m_h = 5.0064127862e-27[kg] {year=2022, u=0.0000000016e-27}
m_alpha = 6.6446573450e-27[kg] {year=2022, u=0.0000000021e-27}
r_d = 2.12778e-15[m] {year=2022, u=0.00027e-15}
r_alpha = 1.6785e-15[m] {year=2022, u=0.0021e-15}
mu_d = 4.330735087e-27[J/T] {year=2022, u=0.000000011e-27}
mu_N = 5.0507837393e-27[J/T] {year=2022, u=0.0000000016e-27}
G_F = 1.1663787e-5[1/GeV^2] {year=2022, u=0.0000006e-5}
sin2_theta_W = 0.22305[1] {year=2022, u=0.00023}
mW_over_mZ = 0.88145[1] {year=2022, u=0.00013}
b_wien = 2.897771955e-3[m*K] {year=2022}
b_nu = 5.878925757e10[Hz/K] {year=2022}
c_1 = 2977607430992971035198723/25000000000000000000000000000000000000000[@pi*W*m^2] {year=2022}
c_1L = 2977607430992971035198723/25000000000000000000000000000000000000000[W*m^2/sr] {year=2022}
c_2 = 272115870842319/18913000000000000[m*K] {year=2022}
NA_h = 19951563564467157/50000000000000000000000000[J/(Hz*mol)] {year=2022}
M_u = 1.00000000105e-3[kg/mol] {year=2022, u=0.00000000031e-3}
M_C12 = 12.0000000126e-3[kg/mol] {year=2022, u=0.0000000037e-3}
V_m = 378515910691426251/16887500000000000000[m^3/mol] {year=2022}
V_m_100 = 1135547732074278753/50000000000000000000[m^3/mol] {year=2022}
n_0 = 67550000000000000000000000000000000/2514161829[1/m^3] {year=2022}
n_0_100 = 200000000000000000000000000000000000/7542485487[1/m^3] {year=2022}
S0_R = -1.15170753496[1] {year=2022, u=0.00000000047}
p_std = 100000[Pa] {year=2022}
m_P = 2.176434e-8[kg] {year=2022, u=0.000024e-8}
l_P = 1.616255e-35[m] {year=2022, u=0.000018e-35}
t_P = 5.391247e-44[s] {year=2022, u=0.000060e-44}
T_P = 1.416784e32[K] {year=2022, u=0.000016e32}
a_Si = 5.431020511e-10[m] {year=2022, u=0.000000089e-10}
d_220 = 1.920155716e-10[m] {year=2022, u=0.000000032e-10}
V_Si = 1.205883199e-5[m^3/mol] {year=2022, u=0.000000060e-5}
xu_Cu = 1.00207697e-13[m] {year=2022, u=0.00000028e-13}
xu_Mo = 1.00209952e-13[m] {year=2022, u=0.00000053e-13}
angstrom_star = 1.00001495e-10[m] {year=2022, u=0.00000090e-10}
R_sun = 6.957e8[m] {year=2015}
S_sun = 1361[W/m^2] {year=2015}
L_sun = 3.828e26[W] {year=2015}
T_eff_sun = 5772[K] {year=2015}
GM_sun = 1.3271244e20[m^3/s^2] {year=2015}
R_earth_eq = 6.3781e6[m] {year=2015}
R_earth_pol = 6.3568e6[m] {year=2015}
R_jup_eq = 7.1492e7[m] {year=2015}
R_jup_pol = 6.6854e7[m] {year=2015}
GM_earth = 3.986004e14[m^3/s^2] {year=2015}
GM_jup = 1.2668653e17[m^3/s^2] {year=2015}
L_bol0 = 3.0128e28[W] {year=2015}
a_WGS84 = 6378137.0[m] {year=2012}
rf_WGS84 = 298.257223563[1] {year=2012}
omega_WGS84 = 7292115e-11[rad/s] {year=2012}
GM_WGS84 = 3.986004418e14[m^3/s^2] {year=2012}
" unitlib:parse ;

\ One line per constant, of both libraries: symbol|group|name|status|source.
MEMO: _table ( -- str )
  "hbar|universal|reduced Planck constant|exact|codata
m_P|universal|Planck mass|measured|codata
l_P|universal|Planck length|measured|codata
t_P|universal|Planck time|measured|codata
T_P|universal|Planck temperature|measured|codata
dnu_Cs|universal|caesium-133 hyperfine transition frequency|exact|si
c0|universal|speed of light in vacuum|exact|si
h_P|universal|Planck constant|exact|si
g_n|universal|standard acceleration of gravity|exact|cgpm
G_N|universal|Newtonian constant of gravitation|measured|codata
Z_0|electromagnetic|characteristic impedance of vacuum|measured|codata
G_0|electromagnetic|conductance quantum|exact|codata
K_J|electromagnetic|Josephson constant|exact|codata
R_K|electromagnetic|von Klitzing constant|exact|codata
Phi_0|electromagnetic|magnetic flux quantum|exact|codata
K_J90|electromagnetic|conventional value of Josephson constant|exact, conventional 1990 value|codata-conv
R_K90|electromagnetic|conventional value of von Klitzing constant|exact, conventional 1990 value|codata-conv
e_c|electromagnetic|elementary charge|exact|si
K_cd|electromagnetic|luminous efficacy|exact|si
F_C|electromagnetic|Faraday constant|exact|si-derived
eps0|electromagnetic|vacuum electric permittivity|measured|codata
mu0|electromagnetic|vacuum magnetic permeability|measured|codata
E_h|atomic|Hartree energy|measured|codata
mu_B|atomic|Bohr magneton|measured|codata
r_e|atomic|classical electron radius|measured|codata
lambda_C|atomic|Compton wavelength|measured|codata
lambdabar_C|atomic|reduced Compton wavelength|measured|codata
sigma_e|atomic|Thomson cross section|measured|codata
alpha_inv|atomic|inverse fine-structure constant|measured|codata
kappa_circ|atomic|quantum of circulation|measured|codata
alpha|atomic|fine-structure constant|measured|codata
R_inf|atomic|Rydberg constant|measured|codata
a_0|atomic|Bohr radius|measured|codata
a_e|particle|electron magnetic moment anomaly|measured|codata
g_e|particle|electron g factor|measured|codata
mu_e|particle|electron magnetic moment|measured|codata
gamma_e|particle|electron gyromagnetic ratio|measured|codata
e_over_m_e|particle|electron charge to mass quotient|measured|codata
mp_over_me|particle|proton-electron mass ratio|measured|codata
g_p|particle|proton g factor|measured|codata
mu_p|particle|proton magnetic moment|measured|codata
gamma_p|particle|proton gyromagnetic ratio|measured|codata
r_p|particle|proton rms charge radius|measured|codata
lambda_C_p|particle|proton Compton wavelength|measured|codata
g_neutron|particle|neutron g factor|measured|codata
mu_neutron|particle|neutron magnetic moment|measured|codata
gamma_n|particle|neutron gyromagnetic ratio|measured|codata
lambda_C_n|particle|neutron Compton wavelength|measured|codata
dm_np|particle|neutron-proton mass difference|measured|codata
m_mu|particle|muon mass|measured|codata
g_mu|particle|muon g factor|measured|codata
a_mu|particle|muon magnetic moment anomaly|measured|codata
mu_mu|particle|muon magnetic moment|measured|codata
m_tau|particle|tau mass|measured|codata
m_e|particle|electron mass|measured|codata
m_p|particle|proton mass|measured|codata
m_n|particle|neutron mass|measured|codata
m_u|particle|atomic mass constant|measured|codata
Da|particle|unified atomic mass unit (dalton)|measured|codata
m_d|nuclear|deuteron mass|measured|codata
m_t|nuclear|triton mass|measured|codata
m_h|nuclear|helion mass|measured|codata
m_alpha|nuclear|alpha particle mass|measured|codata
r_d|nuclear|deuteron rms charge radius|measured|codata
r_alpha|nuclear|alpha particle rms charge radius|measured|codata
mu_d|nuclear|deuteron magnetic moment|measured|codata
mu_N|nuclear|nuclear magneton|measured|codata
G_F|nuclear|Fermi coupling constant|measured|codata
sin2_theta_W|nuclear|weak mixing angle|measured|codata
mW_over_mZ|nuclear|W to Z mass ratio|measured|codata
b_wien|thermodynamic|Wien wavelength displacement law constant|exact, digits cut|codata
b_nu|thermodynamic|Wien frequency displacement law constant|exact, digits cut|codata
c_1|thermodynamic|first radiation constant|exact|codata
c_1L|thermodynamic|first radiation constant for spectral radiance|exact|codata
c_2|thermodynamic|second radiation constant|exact|codata
NA_h|thermodynamic|molar Planck constant|exact|codata
M_u|thermodynamic|molar mass constant|measured|codata
M_C12|thermodynamic|molar mass of carbon-12|measured|codata
V_m|thermodynamic|molar volume of ideal gas (273.15 K, 101.325 kPa)|exact|codata
V_m_100|thermodynamic|molar volume of ideal gas (273.15 K, 100 kPa)|exact|codata
n_0|thermodynamic|Loschmidt constant (273.15 K, 101.325 kPa)|exact|codata
n_0_100|thermodynamic|Loschmidt constant (273.15 K, 100 kPa)|exact|codata
S0_R|thermodynamic|Sackur-Tetrode constant (1 K, 100 kPa)|measured|codata
p_std|thermodynamic|standard-state pressure|exact|codata
k_B|thermodynamic|Boltzmann constant|exact|si
N_A|thermodynamic|Avogadro constant|exact|si
R_gas|thermodynamic|molar gas constant|exact|si-derived
sigma_SB|thermodynamic|Stefan-Boltzmann constant|exact|si-derived
a_Si|solid-state|lattice parameter of silicon|measured|codata
d_220|solid-state|lattice spacing of ideal Si (220)|measured|codata
V_Si|solid-state|molar volume of silicon|measured|codata
xu_Cu|solid-state|Copper x unit|measured|codata
xu_Mo|solid-state|Molybdenum x unit|measured|codata
angstrom_star|solid-state|Angstrom star|measured|codata
R_sun|astronomical|nominal solar radius|exact, nominal value|iau-b3
S_sun|astronomical|nominal total solar irradiance|exact, nominal value|iau-b3
L_sun|astronomical|nominal solar luminosity|exact, nominal value|iau-b3
T_eff_sun|astronomical|nominal solar effective temperature|exact, nominal value|iau-b3
GM_sun|astronomical|nominal solar mass parameter|exact, nominal value|iau-b3
R_earth_eq|astronomical|nominal terrestrial equatorial radius|exact, nominal value|iau-b3
R_earth_pol|astronomical|nominal terrestrial polar radius|exact, nominal value|iau-b3
R_jup_eq|astronomical|nominal jovian equatorial radius|exact, nominal value|iau-b3
R_jup_pol|astronomical|nominal jovian polar radius|exact, nominal value|iau-b3
GM_earth|astronomical|nominal terrestrial mass parameter|exact, nominal value|iau-b3
GM_jup|astronomical|nominal jovian mass parameter|exact, nominal value|iau-b3
L_bol0|astronomical|zero point of the bolometric magnitude scale|exact, nominal value|iau-b2
a_WGS84|geodetic|WGS 84 semi-major axis of the Earth ellipsoid|defined, WGS 84|wgs84
rf_WGS84|geodetic|WGS 84 inverse flattening|defined, WGS 84|wgs84
omega_WGS84|geodetic|WGS 84 nominal mean angular velocity of the Earth|defined, WGS 84|wgs84
GM_WGS84|geodetic|WGS 84 geocentric gravitational constant|defined, WGS 84|wgs84" ;

MEMO: lib ( -- ext{unitlib} )
  "The physical constants as a unit library: unitlib:constants (the SI defining constants, the other exact ones and the measured CODATA 2022 values of the qty pack) with the further CODATA 2022 constants, the IAU 2015 nominal solar and planetary values and the WGS 84 defining parameters. A measured constant has its year and standard uncertainty. Merge it with unitlib:base before reading a constant with qty:const." doc
  "Constants" category
  unitlib:constants _added unitlib:merge ;

\ ---- private: rows ----

MEMO: _rows ( -- list )
  _table "\n" split [ len 0 > ] filter [ "|" split ] map ;

MEMO: _read-lib ( -- ext{unitlib} )
  unitlib:base constants:lib unitlib:merge ;

MEMO: _lines ( -- list )
  constants:lib ext>text "\n" split ;

: _trim ( t:str -- str )
  t [ space? ] trim-start [ space? ] trim-end ;

MEMO: _groups ( -- list )
  _rows { } [ 1 nth :> g :> acc acc g contains? [ acc ] [ acc g append ] if ] reduce ;

: _source ( key:str -- str )
  key {
    "codata" [ "CODATA 2022 recommended values, NIST, 2024" ]
    "codata-conv" [ "CODATA 2022 listing, NIST, 2024: conventional value of 1990" ]
    "si" [ "SI Brochure, 9th edition, BIPM, 2019, defining constants" ]
    "si-derived" [ "exact from the SI defining constants, SI Brochure, 9th edition, BIPM, 2019" ]
    "cgpm" [ "3rd General Conference on Weights and Measures, 1901" ]
    "iau-b2" [ "IAU 2015 Resolution B2" ]
    "iau-b3" [ "IAU 2015 Resolution B3" ]
    [ "WGS 84 (G1674) defining parameters, NGA, 2012" ]
  } case ;

\ ---- private: finding a constant ----

\ The row of the symbol (case matters) or else of the full name (case does not).
: _find ( name:str -- list )
  name _trim :> n
  n len 0 = [ "give the symbol or the name of a constant" fail-range ] when
  _rows [ 0 nth n = ] filter :> by-symbol
  by-symbol len 0 > [ by-symbol first ] [
    n lower :> want
    _rows [ 2 nth lower want = ] filter :> by-name
    by-name len 0 = [ "no constant " n cat ": try constants:search" cat fail-range ] when
    by-name first
  ] if ;

: _quantity ( sym:str -- any )
  sym _read-lib qty:const ;

\ The number of a quantity: whole when it is, else the nearest decimal.
: _number ( q:any -- str )
  q qty:value type "int" = [ q qty:value ] [ q math:>num qty:value ] if value:to-text ;

: _bracket ( unit:str -- str )
  unit "1" = [ "" ] [ "[" unit cat "]" cat ] if ;

\ The standard uncertainty written in the library text, or the empty text.
: _uncertainty ( sym:str -- str )
  _lines [ sym " = " cat starts-with? ] filter first :> line
  line "u=" index-of :> at
  at 0 < [ "" ] [ line at 2 + line "}" index-of slice str>num value:to-text ] if ;

: _short ( row:list -- str )
  row 0 nth "  " cat row 2 nth cat ;

\ ---- the ops ----

: describe ( name:str -- str )
  "One physical constant, found by its symbol (case matters, such as mu_B) or its full name (case does not, such as Bohr magneton): its value with its unit, the standard uncertainty when it is measured, whether it is exact, measured, a nominal or a defined value, its group and its source with the year. A value that is not whole is printed as the nearest decimal. An unknown or empty name is E_RANGE." doc
  "Constants" category
  name _find :> row
  row 0 nth :> sym
  sym _quantity :> q
  q qty:unit _bracket :> unit
  sym _uncertainty :> u
  {
    row _short
    "value: " q _number cat unit cat
  } :> head
  u len 0 > [ head "standard uncertainty: " u cat unit cat append ] [ head ] if
  "status: " row 3 nth cat append
  "group: " row 1 nth cat append
  "source: " row 4 nth _source cat append
  "\n" join ;

META: describe
  use-when "You want to know the value of a physical constant, how sure it is and where it comes from." ;
  expects "A symbol such as mu_B, or a name such as Bohr magneton" ;
  see-also value search ;
;

: value ( name:str -- str )
  "A physical constant as a quantity in brackets, ready for quantity:arith and quantity:convert: mu_B gives 9.2740100657e-24[J/T]. A constant written with an electronvolt (G_F) is given in SI base units. A name is found as in constants:describe; an unknown or empty one is E_RANGE." doc
  "Constants" category
  name _find 0 nth _quantity :> q
  q qty:unit "eV" index-of 0 < [ q ] [ q qty:base ] if :> r
  r _number r qty:unit _bracket cat ;

META: value
  use-when "You want a physical constant as a quantity to calculate or convert with." ;
  expects "A symbol such as h_P, or a name such as Planck constant" ;
  see-also describe ;
;

: group ( group:str -- str )
  "The constants of one group, one to a line as symbol and name. Empty text lists the groups with how many constants each has: universal, electromagnetic, atomic, particle, nuclear, thermodynamic, solid-state, astronomical and geodetic. An unknown group is E_RANGE." doc
  "Constants" category
  group _trim lower :> g
  g len 0 = [
    _groups [ :> x x "  " cat _rows [ 1 nth x = ] filter len int>str cat ] map "\n" join
  ] [
    _rows [ 1 nth g = ] filter :> hits
    hits len 0 = [ "no group " g cat ": give empty text to list the groups" cat fail-range ] when
    hits [ _short ] map "\n" join
  ] if ;

META: group
  use-when "You want to browse the physical constants of one subject, such as atomic or astronomical." ;
  expects "A group name, or empty text for the list of groups" ;
  see-also search describe ;
;

: search ( query:str -- str )
  "The constants whose symbol, name or group holds the text, whatever its case, one to a line as symbol and name; a line says so when none does. Empty text is E_RANGE." doc
  "Constants" category
  query _trim lower :> want
  want len 0 = [ "give a word to search for, such as magneton" fail-range ] when
  _rows [
    :> row
    row 0 nth " " cat row 1 nth cat " " cat row 2 nth cat lower want index-of 0 >=
  ] filter :> hits
  hits len 0 = [ "no constant matches " want cat ] [ hits [ _short ] map "\n" join ] if ;

META: search
  use-when "You know part of the name of a constant, such as magneton or mass, and want its symbol." ;
  expects "A word or part of a name, such as magneton" ;
  see-also describe group ;
;
