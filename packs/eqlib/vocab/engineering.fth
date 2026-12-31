\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ engineering: functions that the equations of the library need and that have no formula of one line (MATH.md M5.6). Text
\ in, decimals out. Three of them are fits to measurements, so each says over what range it holds and refuses the rest.
\
\   engineering:pipe-friction       ( reynolds:str roughness:str factor:choice -- str )  the friction factor of a pipe
\   engineering:gas-compressibility ( temperature:str pressure:str -- str )  the factor z of a real gas
\   engineering:black-body-fraction ( wavelength:str temperature:str from:str -- str )  the share of the radiation in a band
\   engineering:silicon-density     ( temperature:str -- str )  the intrinsic carriers of silicon
\
\ Sources
\   Colebrook, J. Inst. Civil Eng. 11 (1939) 133: 1/sqrt(f) = -2 log10(e/3.7 + 2.51/(Re sqrt(f))).
\   Dranchuk and Abou-Kassem, J. Can. Pet. Tech. 14 (1975) 34: the eleven constants of the equation of state.
\   Planck's law with the exact second radiation constant h c / k; the integral is a series.
\   Misiakos and Tsamakis, J. Appl. Phys. 74 (1993) 3293: measured from 78 to 340 K.
IN: engineering

\ ---- private: reading ----

: _qty-in ( x:ext{qty} -- ext{qty} ) x ;

\ A quantity as a num in the coherent SI unit; a number alone is read in that unit.
: _read ( text:str unit:str what:str -- num )
  text util:trim-space :> t
  t len 0 = [ what " is missing" cat fail-range ] when
  t "[" split len 1 = [ t "[" cat unit cat "]" cat ] [ t ] if _qty-in qty:base :> q
  1 unit qty:make qty:dimension q qty:dimension <> [
    what " must be " cat unit "1" = [ "a plain number" ] [ "in " unit cat " or a unit of the same kind" cat ] if cat fail-range
  ] when
  q qty:value :> v
  v math:im math:>num 0.0 <> [ what " must be a real number" cat fail-range ] when
  v math:>num ;

: _positive ( x:num what:str -- num )
  x 0.0 <= [ what " must be above 0" cat fail-range ] when x ;

: _within ( x:num lo:num hi:num message:str -- num )
  x lo < x hi > or [ message fail-range ] when x ;

\ ---- pipes ----

\ One Newton step for x = 1/sqrt(f) of Colebrook's x + 2 log10(a + b x) = 0.
: _colebrook-step ( x:num a:num b:num -- num )
  a b x * + :> inner
  2.0 10.0 ln / :> k
  x x k inner ln * + 1.0 k b * inner / + / - ;

: pipe-friction ( reynolds:str roughness:str="0" factor:choice{darcy|fanning}=darcy -- str )
  "The friction factor of flow that fills a round pipe, from its Reynolds number: 100000 in a smooth pipe gives 0.01799. roughness is the height of the roughness of the wall divided by the inner diameter, from 0 to 0.05. Below a Reynolds number of 2300 the flow is laminar and the factor is 64/Re, whatever the roughness; from there on it is Colebrook's equation, which holds to about 10 to 15 percent. Between 2300 and 4000 the flow can be of either kind, and the result is only a guide. The Darcy factor is the ff of the equation fl-darcy; the Fanning factor is a quarter of it." doc
  "Equations" category
  reynolds "1" "the Reynolds number" _read "the Reynolds number" _positive :> re
  roughness "1" "the roughness" _read 0.0 0.05 "the roughness is the height over the diameter, from 0 to 0.05" _within :> e
  re 2300.0 < [ 64.0 re / ] [
    7.0 0 12 range [ drop e 3.7 / 2.51 re / _colebrook-step ] each dup * 1.0 swap /
  ] if
  factor "fanning" = [ 4.0 / ] when math:show ;

META: pipe-friction
  use-when "You want the friction factor for the head or the pressure lost along a pipe, from the Reynolds number and how rough the wall is." ;
  param roughness "The height of the roughness divided by the inner diameter: 0 is smooth, 0.05[mm/m] works too." ;
  param factor "darcy, or fanning for a quarter of it." ;
  expects "A Reynolds number such as 100000 or 1e5" ;
  see-also gas-compressibility eqlib:evaluate ;
  alias darcy fanning colebrook moody ;
;

\ ---- real gases ----

\ z at the reduced density r = 0.27 p / (z t), and p there.
: _dak-z ( r:num t:num -- num )
  r r * :> r2
  0.3265 1.07 t / - 0.5339 t 3 fpow / - 0.01569 t 4 fpow / + 0.05165 t 5 fpow / - r *
  0.5475 0.7361 t / - 0.1844 t t * / + r2 * +
  0.1844 t t * / 0.7361 t / - 0.1056 * r 5 fpow * -
  1.0 0.721 r2 * + 0.6134 * r2 * t 3 fpow / 0.721 r2 * neg exp * +
  1.0 + ;

: _dak-pressure ( r:num t:num -- num )
  r t _dak-z r * t * 0.27 / ;

\ The pressure grows with the density over the range of this op, so halving finds the one density.
: _dak-halve ( st:list t:num p:num -- list )
  st 0 nth st 1 nth + 2.0 / :> mid
  mid t _dak-pressure p < [ { mid st 1 nth } ] [ { st 0 nth mid } ] if ;

: gas-compressibility ( temperature:str pressure:str="1" -- str )
  "The compressibility factor z of a real gas, in p V = z n R T: 1 for an ideal gas. The data input is the reduced temperature, the absolute temperature divided by that of the critical point, from 1.05 to 3, and pressure the reduced pressure, from 0 to 30: 2 and 1.5 give 0.95511. It is the equation of Dranchuk and Abou-Kassem, a fit to the Standing and Katz chart of natural gases, 0.5 percent off on average, but more close to the critical point: 5 percent at 1.1 and 1.5. Anything outside the range is E_RANGE." doc
  "Equations" category
  temperature "1" "the reduced temperature" _read 1.05 3.0 "the reduced temperature, T divided by the critical temperature, is from 1.05 to 3" _within :> t
  pressure "1" "the reduced pressure" _read 0.0 30.0 "the reduced pressure, p divided by the critical pressure, is from 0 to 30" _within :> p
  p 0.0 = [ 1.0 ] [
    { 0.0 2.5 } 0 60 range [ drop t p _dak-halve ] each :> st
    st 0 nth st 1 nth + 2.0 / t _dak-z
  ] if math:show ;

META: gas-compressibility
  use-when "You have a natural gas at high pressure and want to know how far it is from an ideal gas." ;
  param pressure "The pressure divided by that of the critical point." ;
  expects "A reduced temperature from 1.05 to 3, such as 2" ;
  see-also eqlib:evaluate ;
  alias zfactor ;
;

\ ---- radiation ----

\ The second radiation constant h c / k in m K, exact since 2019.
: _c2 ( -- num ) 0.014387768775039339 ;

: _band-term ( x:num n:num -- num )
  x n * neg exp n /
  x 3 fpow 3.0 x * x * n / + 6.0 x * n n * / + 6.0 n 3 fpow / + * ;

\ The integral of t^3/(e^t - 1) from 0 to x by its power series, for x up to 1/2.
: _band-low ( x:num -- num )
  x x * :> y
  691.0 2730.0 / 7185024000.0 / neg
  y * 1.0 622702080.0 / + y * 1.0 13305600.0 / - y * 1.0 272160.0 / + y * 1.0 5040.0 / - y * 1.0 60.0 / + y *
  x 8.0 / - 1.0 3.0 / + x 3 fpow * ;

\ The share of the radiation of a black body at wavelengths up to l, with lt = l T.
: _band ( lt:num -- num )
  lt 0.0 = [ 0.0 exit ] when
  _c2 lt / :> x
  15.0 pi 4 fpow / :> k
  x 0.5 <
  [ 1.0 k x _band-low * - ]
  [ k 0.0 0 80 range [ 80 swap - int>num x swap _band-term + ] each * ] if ;

: black-body-fraction ( wavelength:str temperature:str="300[K]" from:str="0" -- str )
  "The share of all the radiation of a black body that lies at wavelengths up to the given one, from 0 to 1: at 5800[K] it is 0.4917 up to 0.7[um]. from set to a shorter wavelength gives the share between the two, such as the visible light from 0.4[um] to 0.7[um]. It follows from Planck's law with no fit, and depends only on the wavelength times the temperature. A wavelength without a unit is in metres and a temperature without one in kelvins; degC and degF work too." doc
  "Equations" category
  wavelength "m" "the wavelength" _read "the wavelength" _positive :> to-here
  temperature "K" "the temperature" _read "the temperature" _positive :> t
  from "m" "from" _read :> start
  start 0.0 < start to-here > or [ "from must be a wavelength from 0 up to the data input" fail-range ] when
  to-here t * _band start t * _band - math:show ;

META: black-body-fraction
  use-when "You want to know how much of the heat or light of a hot body lies in a range of wavelengths." ;
  param temperature "The temperature of the body, such as 5800[K] or 500[degC]." ;
  param from "The shorter end of the range; 0 for everything up to the wavelength." ;
  expects "A wavelength such as 0.7[um]" ;
  see-also silicon-density eqlib:evaluate ;
;

\ ---- silicon ----

: silicon-density ( temperature:str -- str )
  "How many free electrons a cubic centimetre of pure silicon holds, and as many holes: its intrinsic carrier density, the ni of the semiconductor equations. 300[K] gives 9.7e9[1/cm^3]; older books have 1.45e10. It is the formula that Misiakos and Tsamakis fitted to their measurements from 78 to 340 K, good to about 1 percent at 300 K; any other temperature is E_RANGE. A temperature without a unit is in kelvins; degC and degF work too." doc
  "Equations" category
  temperature "K" "the temperature" _read 78.0 340.0 "the formula was measured from 78 K to 340 K (-195 to 66 degC) and is not used outside it" _within :> t
  5.29e19 t 300.0 / 2.54 fpow * -6726.0 t / exp * "1/cm^3" qty:make math:show ;

META: silicon-density
  use-when "You need the intrinsic carrier density of silicon at a temperature, for a junction or a sensor." ;
  expects "A temperature such as 300[K] or 27[degC]" ;
  see-also eqlib:evaluate ;
;
