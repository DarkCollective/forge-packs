\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ finance: time value of money, cash flows, amortisation and a few business sums (MATH.md section 8). A calculation aid,
\ not financial advice: lenders and accountants may use other day-count, payment and rounding rules.
\
\ This one file is the whole of the pack's FL. It uses only core words and public words of the math and symbolic packs, so
\ it also loads unchanged as an untrusted user unit (the proof pack of MATH.md, work package M5.4).
\
\ Sign convention (the cash-flow convention of OpenFormula, spreadsheets and financial calculators): money you receive is
\ positive, money you pay is negative. With v the present value, p the level payment, w the future value, r the rate per
\ period, n the number of periods, d = 0 for payments at the end of a period and 1 for payments at the start:
\
\   v (1+r)^n + p (1 + r d) ((1+r)^n - 1) / r + w = 0          and, when r = 0,   v + p n + w = 0
\
\ Numbers are read exactly from text and results are exact wherever they are rational. The word _inexact holds the whole
\ policy for a result with no exact form (MATH.md, MD10).
\
\   finance:present-value finance:future-value finance:payment finance:number-of-periods finance:rate-per-period
\   finance:effective-rate finance:nominal-rate finance:compound finance:simple-interest finance:net-present-value
\   finance:internal-rate finance:amortisation finance:amortisation-totals finance:percent-change finance:break-even
\   finance:lib (a library of the relations as expressions) and finance:with-functions (helpers, not ops)
IN: finance

\ ---- private: numbers in ----

: _trim ( t:str -- str )
  t [ space? ] trim-start [ space? ] trim-end ;

: _bad ( t:str -- )
  t len 40 > [ t 0 40 slice "..." cat ] [ t ] if "not a number: " swap cat fail-coerce ;

: _digits ( s:str t:str -- int )
  s len 0 = s str>codes [ dec-digit? ] all? not or [ t _bad ] when
  s str>int ;

: _decimal ( s:str t:str -- any )
  s "." split :> parts
  parts len 2 > [ t _bad ] when
  parts 0 nth t _digits :> whole
  parts len 1 =
  [ whole ]
  [ parts 1 nth t _digits drop parts "" join str>int 10 parts 1 nth len pow rat:make ] if ;

: _term ( s:str t:str -- any )
  s "%" ends-with? [ s 0 s len 1 - slice t _decimal 100 rat:ratio ] [ s t _decimal ] if ;

: _quotient ( parts:list t:str -- any )
  parts 0 nth t _term :> a
  parts len 1 = [ a ] [
    parts 1 nth t _term :> b
    b 0 = [ t _bad ] when
    a b rat:ratio
  ] if ;

: _number ( text:str -- any )
  text _trim :> s
  s len 10000 > [ "a number may have at most 10000 characters" fail-range ] when
  s "-" starts-with? s "+" starts-with? or [ s 1 s len slice ] [ s ] if "/" split :> parts
  parts len 2 > [ s _bad ] when
  parts s _quotient :> v
  s "-" starts-with? [ v neg ] [ v ] if ;

: _whole ( text:str what:str lo:int hi:int -- int )
  text _number :> v
  v type "int" <> [ what " must be a whole number" cat fail-range ] when
  v lo hi what check-int-range
  v ;

: _rate ( text:str -- any )
  text _number :> r
  r -1 <= [ "the rate must be above -100%" fail-range ] when
  r ;

: _nper ( text:str -- int )
  text "the number of periods" 0 1200 _whole ;

: _due ( timing:str -- int )
  timing "begin" = [ 1 ] [ 0 ] if ;

\ Commas, semicolons, tabs and line breaks all separate cash flows.
: _flows ( text:str -- list )
  text "," split " " join ";" split " " join "\t" split " " join "\r" split " " join "\n" split " " join
  " " split [ len 0 > ] filter :> tokens
  tokens len 0 = [ "no cash flows" fail-coerce ] when
  tokens len 600 > [ "at most 600 cash flows" fail-range ] when
  tokens [ _number ] map ;

\ ---- private: numbers out ----

\ The integer n over 10^k, written with k digits after the point.
: _point ( n:int k:int -- str )
  n abs k 1 + zero-pad :> s
  s len k - :> at
  k 0 = [ s ] [ s 0 at slice "." cat s at s len slice cat ] if :> body
  n 0 < [ "-" body cat ] [ body ] if ;

\ How often the prime p divides d, and what is left.
: _strip ( d:int p:int -- int int )
  d 0 [ over p mod 0 = ] [ 1 + swap p div swap ] while ;

\ An exact number: an integer, the terminating decimal if there is one, else n/d.
: _exact-text ( x:any -- str )
  x rat:den :> d
  d 2 _strip :> twos :> rest
  rest 5 _strip :> fives :> other
  other 1 =
  [ twos fives max :> k x rat:num 10 k pow * d div k _point ]
  [ x rat:num int>str "/" cat d int>str cat ] if ;

\ x times 10^p, rounded to an integer, halves away from zero.
: _units ( x:any p:int -- int )
  x rat:num abs 10 p pow * :> n
  x rat:den :> d
  n 2 * d + d 2 * div :> q
  x rat:num 0 < [ q neg ] [ q ] if ;

\ places empty: exact. Else rounded to that many places, halves away from zero.
: _show ( x:any places:str -- str )
  places _trim "" =
  [ x _exact-text ]
  [ places "places" 0 20 _whole :> p x p _units p _point ] if ;

\ THE POLICY for a result with no exact form (MATH.md, MD10), in this one word: in exact mode an error that says what to
\ set, in approx mode the decimal, marked with a leading ~.
: _inexact ( x:num what:str -- str )
  math:mode "approx" =
  [ x 0 value>json "~" swap cat ]
  [ what " has no exact result: set the option \"Exact or approximate\" (math.mode) to approx" cat fail-range "" ] if ;

\ ---- private: level payments ----

: _growth ( r:any n:int -- any )
  1 r + n pow ;

\ The sum 1 + (1+r) + ... + (1+r)^(n-1).
: _series ( r:any n:int -- any )
  r 0 = [ n ] [ r n _growth 1 - r rat:ratio ] if ;

\ The payment's factor (1 + r d) times the series.
: _annuity ( r:any n:int due:int -- any )
  1 r due * + r n _series * ;

: _payment ( v:any w:any r:any n:int due:int -- any )
  n 0 = [ "there is no payment with no periods" fail-range ] when
  v r n _growth * w + neg r n due _annuity rat:ratio ;

\ ---- private: roots of the polynomial in x = 1 + rate ----

: _sign ( v:any -- int )
  v 0 > [ 1 ] [ v 0 < [ -1 ] [ 0 ] if ] if ;

: _changes ( cs:list -- int )
  cs [ _sign ] map [ 0 <> ] filter :> s
  s len 2 < [ 0 ] [ 1 s len range [ :> i s i nth s i 1 - nth <> ] filter len ] if ;

: _horner ( cs:list x:any -- any )
  cs 0 [ swap x * + ] reduce ;

\ The value of the polynomial (coefficients from the constant up) at x, scaled by x^-n above 1 so that it cannot overflow.
: _value-at ( cs:list x:num -- num )
  x 1.0 <= [ cs rev x _horner ] [ cs 1.0 x / _horner ] if ;

: _bisect ( cs:list lo:num hi:num below:int left:int -- num )
  lo hi + 2.0 / :> m
  left 0 = m lo = or m hi = or [ m ] [
    cs m _value-at _sign :> s
    {
      [ s 0 = ] [ m ]
      [ s below = ] [ cs m hi below left 1 - recurse ]
      [ cs lo m below left 1 - recurse ]
    } cond
  ] if ;

\ A whole number above every positive root (Cauchy's bound).
: _bound ( cs:list -- int )
  cs last abs :> lead
  cs 0 [ abs lead rat:ratio max ] reduce ceil 1 + ;

: _bits ( x:any -- int )
  x rat:num abs 2 int>str-radix len x rat:den 2 int>str-radix len max ;

\ Whether x is a root, by substitution. A candidate whose powers would be very large is not tried.
: _root? ( cs:list x:any -- bool )
  cs len 1 - x _bits * 12000 <= [ cs rev x _horner 0 = ] [ false ] if ;

\ The simplest fraction in [lo, hi], by continued fractions; 0 < lo <= hi.
: _simplest ( lo:any hi:any -- any )
  lo floor :> f
  {
    [ lo f = ] [ f ]
    [ f 1 + hi <= ] [ f 1 + ]
    [ f 1 1 hi f - rat:ratio 1 lo f - rat:ratio recurse rat:ratio + ]
  } cond ;

: _try ( cs:list q:any digits:int -- list )
  1 10 digits pow rat:make :> w
  q w - 0 <= [ { } ] [
    q w - q w + _simplest :> x
    cs x _root? [ { x } ] [ { } ] if
  ] if ;

\ { x } when a simple fraction near the estimate solves the polynomial exactly, else { }.
: _near-root ( cs:list estimate:num -- list )
  estimate 1000000000000000.0 * round 1000000000000000 rat:make :> q
  cs q _root? [ { q } ] [
    { 14 12 10 9 } { } [ :> digits :> found found len 0 > [ found ] [ cs q digits _try ] if ] reduce
  ] if ;

\ As _near-root, trying first the whole number next to the estimate (large rates have no 15 decimal places).
: _exact-root ( cs:list estimate:num -- list )
  estimate round :> whole
  whole int>num estimate - abs 0.000000001 estimate abs 1.0 max * <=
  [ cs whole _root? ] [ false ] if
  [ { whole } ] [ cs estimate _near-root ] if ;

\ ---- private: counting several roots (Sturm's theorem) ----

: _trim-poly ( p:list -- list )
  p [ dup len 0 > [ dup last 0 = ] [ false ] if ] [ dup len 1 - 0 swap slice ] while ;

\ One step of the polynomial remainder of a by b.
: _reduce-step ( a:list b:list -- list )
  a last b last rat:ratio :> f
  a len b len - :> shift
  0 a len 1 - range [ :> i i shift < [ a i nth ] [ a i nth f b i shift - nth * - ] if ] map
  _trim-poly ;

: _remainder ( a:list b:list -- list )
  a [ dup len b len >= ] [ b _reduce-step ] while ;

\ p divided by the size of its leading coefficient, times sign: a scaling that keeps the signs Sturm counts.
: _scaled ( p:list sign:int -- list )
  p len 0 = [ p ] [
    p last abs :> lead
    p [ sign * lead rat:ratio ] map
  ] if ;

: _chain ( a:list b:list acc:list -- list )
  b len 0 = [ acc ] [ b a b _remainder -1 _scaled acc b append recurse ] if ;

: _sturm ( p:list -- list )
  1 p len range [ :> i p i nth i * ] map 1 _scaled :> d
  p d { } p append _chain ;

: _variations ( chain:list x:any -- int )
  chain [ rev x _horner ] map _changes ;

\ A point between lo and m that is not a root.
: _split ( cs:list lo:any m:any -- any )
  cs rev m _horner 0 = [ cs lo lo m + 2 rat:ratio recurse ] [ m ] if ;

\ Estimates of the n distinct roots in (lo, hi].
: _isolate ( chain:list cs:list lo:any hi:any n:int -- list )
  n 0 = [ { } ] [
    hi lo - 70368744177664 * 1 lo max <=
    [
      n 1 > [ "two rates are too close together to be told apart" fail-range ] when
      { lo hi + 2 rat:ratio math:>num }
    ] [
      cs lo lo hi + 2 rat:ratio _split :> m
      chain lo _variations chain m _variations - :> below
      chain cs lo m below recurse chain cs m hi n below - recurse cat
    ] if
  ] if ;

: _one-root ( p:list -- list )
  p [ math:>num ] map 0.0 p _bound math:>num p first _sign 200 _bisect :> x
  { x } ;

: _many-roots ( p:list -- list )
  p len 31 > [
    "the rates cannot be counted: the signs change more than once over more than 30 periods" fail-range
  ] when
  p _sturm :> chain
  p _bound :> hi
  chain p 0 hi chain 0 _variations chain hi _variations - _isolate ;

\ Estimates of every root x > 0, that is of every rate above -100%.
: _positive-roots ( cs:list -- list )
  cs [ 0 <> ] find :> low
  low 0 < [ "every rate solves this" fail-range ] when
  cs low cs len cs rev [ 0 <> ] find - slice :> p
  p _changes :> k
  {
    [ k 0 = ] [ { } ]
    [ k 1 = ] [ p _one-root ]
    [ p _many-roots ]
  } cond ;

: _rate-text ( cs:list x:num places:str what:str -- str )
  cs x _exact-root :> found
  found len 0 > [ found first 1 - places _show ] [ x 1.0 - what _inexact ] if ;

: _solve-rates ( cs:list places:str what:str plural:str -- str )
  cs _positive-roots :> xs
  xs len 0 = [ "there is no " what cat " above -100%" cat fail-range ] when
  xs len 1 = [ what ] [ "one of the " xs len int>str cat " " cat plural cat ] if :> name
  xs [ :> x cs x places name _rate-text ] map :> texts
  texts len 1 > [ 1 texts len range [ :> i texts i nth texts i 1 - nth = ] any? ] [ false ] if
  [ "two rates are too close together to be told apart" fail-range ] when
  texts len 1 = [ texts first ] [
    "several " plural cat " (" cat texts len int>str cat "):\n" cat texts "\n" join cat
  ] if ;

\ The coefficients, from the constant up, of the level-payment equation as a polynomial in x = 1 + r, for n of 1 or more.
: _coefficients ( v:any p:any w:any n:int due:int -- list )
  0 n 1 + range [
    :> i
    {
      [ i 0 = ] [ due 0 = [ p w + ] [ w ] if ]
      [ i n = ] [ due 0 = [ v ] [ v p + ] if ]
      [ p ]
    } cond
  ] map ;

\ ---- private: logarithms and powers near 1 ----

\ { term sum k done } of the series of atanh(v) and of e^y - 1.
: _atanh-step ( st:list v2:num -- list )
  st 0 nth v2 * :> t
  st 2 nth 2 + :> k
  st 1 nth t k int>num / + :> s
  { t s k st 1 nth s = } ;

: _expm1-step ( st:list y:num -- list )
  st 2 nth 1 + :> k
  st 0 nth y * k int>num / :> t
  st 1 nth t + :> s
  { t s k st 1 nth s = } ;

\ ln x of an exact x above 0, accurate also near 1: 2 atanh((x - 1) / (x + 1)) there, from the exact difference.
: _ln ( x:any -- num )
  x 1 - math:>num :> u
  u abs 0.4 < [
    u u 2.0 + / :> v
    v v * :> v2
    { v v 1 false } [ dup 3 nth not ] [ v2 _atanh-step ] while 1 nth 2.0 *
  ] [ x math:>num ln ] if ;

\ e^y - 1, accurate also near 0.
: _expm1 ( y:num -- num )
  y abs 0.5 < [ { y y 1 false } [ dup 3 nth not ] [ y _expm1-step ] while 1 nth ] [ y exp 1.0 - ] if ;

\ ---- private: the number of periods ----

: _solves-power? ( g:any x:any estimate:num den:int -- bool )
  estimate den int>num * round :> k
  k 0 >= k 14400 <= and k x _bits * 12000 <= and den g _bits * 12000 <= and
  [ x k pow g den pow = ] [ false ] if ;

\ n with x^n = g, for x and g positive, x not 1 and g on the same side of 1 as x.
: _log-periods ( g:any x:any places:str -- str )
  g _ln x _ln / :> estimate
  1 13 range [ :> den g x estimate den _solves-power? ] find 1 + :> den
  den 0 >
  [ estimate den int>num * round den rat:make places _show ]
  [ estimate "the number of periods" _inexact ] if ;

: _zero-rate-periods ( v:any p:any w:any places:str -- str )
  p 0 = [
    v w + 0 = [ "every number of periods solves this" ] [ "no number of periods solves this" ] if fail-range
  ] when
  v w + neg p rat:ratio :> n
  n 0 < [ "no number of periods of 0 or more solves this" fail-range ] when
  n places _show ;

: _periods ( v:any p:any w:any r:any due:int places:str -- str )
  p 1 r due * + * r rat:ratio :> q
  v q + :> a
  q w - :> b
  a 0 = [
    b 0 = [ "every number of periods solves this" ] [ "no number of periods solves this" ] if fail-range
  ] when
  b a rat:ratio :> g
  1 r + :> x
  g 1 = [ 0 places _show ] [
    g 0 <= g 1 > x 1 > <> or [ "no number of periods of 0 or more solves this" fail-range ] when
    g x places _log-periods
  ] if ;

\ ---- private: amortisation ----

\ One period, in units of the last decimal place: emits { period payment interest principal balance } and leaves the
\ new balance. The period that would pay more than is owed, and the last one, pay off exactly.
: _row ( balance:int t:int pay:int r:any n:int -- int )
  balance 0 = [ 0 ] [
    balance r * 0 _units :> interest
    pay interest - :> principal
    t n = principal balance >= or [
      { t balance interest + interest balance 0 } emit
      0
    ] [
      principal 0 <= [ "the rounded payment does not cover the interest: use more places" fail-range ] when
      { t pay interest principal balance principal - } emit
      balance principal -
    ] if
  ] if ;

: _schedule ( amount:str rate:str nper:str places:int -- list )
  amount _number :> v
  rate _rate :> r
  nper "the number of periods" 1 600 _whole :> n
  v 0 <= [ "the amount of a loan must be above 0" fail-range ] when
  v 10 places pow * :> units
  units rat:den 1 <> [ "the amount has more decimal places than the schedule" fail-range ] when
  r 0 = [ v n rat:ratio ] [ v 0 r n 0 _payment neg ] if places _units :> pay
  [ 1 n 1 + range units [ :> t t pay r n _row ] reduce drop ] collect ;

: _places ( places:str -- int )
  places "places" 0 10 _whole ;

: _row-text ( row:list places:int -- str )
  { row first int>str row 1 nth places _point row 2 nth places _point row 3 nth places _point
    row 4 nth places _point } " " join ;

: _column-total ( rows:list i:int -- int )
  rows [ i nth ] map sum ;

\ ---- the library ----

MEMO: lib ( -- ext{symlib} )
  "The time value of money relations as a rule library. Section fn defines growth, fvalue, fvdue, pvalue, pmtvalue, nperiods and effrate (rate r per period, not 0; cash-flow sign convention); finance:with-functions puts them into a sym:eval environment. Section tvm rewrites each call into its formula. Section d lets calculus:deriv-with differentiate a call once the library is merged with calculus:lib." doc
  "Finance" category
  "
[fn]
fn growth(?r, ?n) = (1 + ?r)^?n
fn fvalue(?pv, ?pmt, ?r, ?n) = -(?pv*(1 + ?r)^?n + ?pmt*((1 + ?r)^?n - 1)/?r)
fn fvdue(?pv, ?pmt, ?r, ?n) = -(?pv*(1 + ?r)^?n + ?pmt*(1 + ?r)*((1 + ?r)^?n - 1)/?r)
fn pvalue(?fv, ?pmt, ?r, ?n) = -(?fv + ?pmt*((1 + ?r)^?n - 1)/?r)/(1 + ?r)^?n
fn pmtvalue(?pv, ?fv, ?r, ?n) = -(?pv*(1 + ?r)^?n + ?fv)*?r/((1 + ?r)^?n - 1)
fn nperiods(?pv, ?pmt, ?fv, ?r) = ln((?pmt/?r - ?fv)/(?pv + ?pmt/?r))/ln(1 + ?r)
fn effrate(?j, ?m) = (1 + ?j/?m)^?m - 1
[tvm]
growth(?r, ?n) -> (1 + ?r)^?n
fvalue(?pv, ?pmt, ?r, ?n) -> -(?pv*(1 + ?r)^?n + ?pmt*((1 + ?r)^?n - 1)/?r)
fvdue(?pv, ?pmt, ?r, ?n) -> -(?pv*(1 + ?r)^?n + ?pmt*(1 + ?r)*((1 + ?r)^?n - 1)/?r)
pvalue(?fv, ?pmt, ?r, ?n) -> -(?fv + ?pmt*((1 + ?r)^?n - 1)/?r)/(1 + ?r)^?n
pmtvalue(?pv, ?fv, ?r, ?n) -> -(?pv*(1 + ?r)^?n + ?fv)*?r/((1 + ?r)^?n - 1)
nperiods(?pv, ?pmt, ?fv, ?r) -> ln((?pmt/?r - ?fv)/(?pv + ?pmt/?r))/ln(1 + ?r)
effrate(?j, ?m) -> (1 + ?j/?m)^?m - 1
[d]
d(growth(?r, ?n), ?x) -> d((1 + ?r)^?n, ?x)
d(fvalue(?pv, ?pmt, ?r, ?n), ?x) -> d(-(?pv*(1 + ?r)^?n + ?pmt*((1 + ?r)^?n - 1)/?r), ?x)
d(fvdue(?pv, ?pmt, ?r, ?n), ?x) -> d(-(?pv*(1 + ?r)^?n + ?pmt*(1 + ?r)*((1 + ?r)^?n - 1)/?r), ?x)
d(pvalue(?fv, ?pmt, ?r, ?n), ?x) -> d(-(?fv + ?pmt*((1 + ?r)^?n - 1)/?r)/(1 + ?r)^?n, ?x)
d(pmtvalue(?pv, ?fv, ?r, ?n), ?x) -> d(-(?pv*(1 + ?r)^?n + ?fv)*?r/((1 + ?r)^?n - 1), ?x)
d(nperiods(?pv, ?pmt, ?fv, ?r), ?x) -> d(ln((?pmt/?r - ?fv)/(?pv + ?pmt/?r))/ln(1 + ?r), ?x)
d(effrate(?j, ?m), ?x) -> d((1 + ?j/?m)^?m - 1, ?x)
" symlib:parse ;

META: lib
  helper ;
;

\ Pattern variables of a library entry as plain names.
: _plain ( s:str -- str )
  s "?" split "" join ;

: with-functions ( env:record -- record )
  "The environment env (a record for sym:eval) with the functions of section fn of finance:lib defined, so that sym:eval expands calls such as fvalue(-1000, -100, r, 10)." doc
  "Finance" category
  lib "fn" symlib:rules env [
    :> entry :> acc
    acc entry "name" get entry "params" get [ _plain ] map entry "body" get sym:>str _plain sym:parse sym:define
  ] reduce ;

META: with-functions
  helper ;
;

\ ---- ops ----

: present-value ( fv:str rate:str nper:str pmt:str="0" timing:choice{end|begin}=end places:str="" -- str )
  "The present value of a future value and level payments: the input is the future value. Sign convention: money received is positive, money paid negative, so what you must pay in today for a future receipt of 1000 is negative. (The convention of spreadsheets and financial calculators: one equation then serves loans and savings and agrees with cash flows.) The rate is per period (0.05, 5% or 6%/12, above -100%) and nper is a whole number from 0 to 1200. A % belongs to the one number it follows, so 67/10% is 67 divided by 10%: write 67/10 percent as 6.7% or 67%/10. timing says whether payments fall at the end or the start of each period. Exact; places rounds to that many decimals, halves away from zero. A calculation aid, not financial advice." doc
  "Finance" category
  fv _number :> w
  rate _rate :> r
  nper _nper :> n
  w pmt _number r n timing _due _annuity * + neg r n _growth rat:ratio places _show ;

META: present-value
  use-when "You want what a future sum, with or without regular payments, is worth today at a given rate." ;
  expects "The future value, such as 10000" ;
  see-also future-value payment ;
;

: future-value ( pv:str rate:str nper:str pmt:str="0" timing:choice{end|begin}=end places:str="" -- str )
  "The future value of a present value and level payments: the input is the present value. Sign convention: money received is positive, money paid negative, so paying 1000 into savings (-1000) gives a positive result. The rate is per period (0.05, 5% or 6%/12, above -100%) and nper is a whole number from 0 to 1200; with no periods the result is the present value with the sign changed. timing says whether payments fall at the end or the start of each period. Exact; places rounds to that many decimals. A calculation aid, not financial advice." doc
  "Finance" category
  pv _number :> v
  rate _rate :> r
  nper _nper :> n
  v r n _growth * pmt _number r n timing _due _annuity * + neg places _show ;

META: future-value
  use-when "You want what savings and regular deposits grow to after a number of periods." ;
  expects "The present value, such as -1000 for money paid in" ;
  see-also present-value compound ;
;

: payment ( pv:str rate:str nper:str fv:str="0" timing:choice{end|begin}=end places:str="" -- str )
  "The level payment per period that takes the present value (the input) to the future value. Sign convention: money received is positive, money paid negative, so the payments of a loan you receive (positive) are negative. The rate is per period and nper is a whole number from 1 to 1200 (no periods is E_RANGE). Exact; places rounds to that many decimals, halves away from zero. A calculation aid, not financial advice: lenders may round and count days differently." doc
  "Finance" category
  pv _number fv _number rate _rate nper _nper timing _due _payment places _show ;

META: payment
  use-when "You want the regular payment of a loan, or the deposit that reaches a savings goal." ;
  expects "The present value: a loan amount such as 200000" ;
  see-also amortisation number-of-periods ;
;

: number-of-periods ( pv:str rate:str pmt:str fv:str="0" timing:choice{end|begin}=end places:str="" -- str )
  "How many periods take the present value (the input) to the future value with the given payment and rate per period. Sign convention: money received is positive, money paid negative. The answer need not be a whole number: it is exact when it can be proved by substitution (always for a rate of 0); otherwise it is E_RANGE in exact mode and a decimal marked with ~ when the option \"Exact or approximate\" (math.mode) is set to approx. No solution of 0 or more periods, or every number solving it, is E_RANGE. places rounds exact results only." doc
  "Finance" category
  pv _number :> v
  pmt _number :> p
  fv _number :> w
  rate _rate :> r
  r 0 = [ v p w places _zero-rate-periods ] [ v p w r timing _due places _periods ] if ;

META: number-of-periods
  use-when "You want how long it takes to repay a loan or to reach a savings goal." ;
  expects "The present value, such as 5000" ;
  see-also payment rate-per-period ;
;

: rate-per-period ( pv:str nper:str pmt:str fv:str="0" timing:choice{end|begin}=end places:str="" -- str )
  "The rate per period at which the present value (the input), nper level payments and the future value balance. Sign convention: money received is positive, money paid negative. Every rate above -100% is searched. An exact rate proved by substitution (such as 0.1) is given in both modes; any other is E_RANGE in exact mode and a decimal marked with ~ in approx mode. A rate is written as a number: 0.1 is 10%. places rounds exact results only; a ~ decimal is printed in full. It is found as 1 + rate in floating point, so its error is absolute, under 1e-15 measured for a single rate: a rate close to 0 has fewer correct digits. No rate, every rate, or nper of 0 is E_RANGE; Several rates are all listed, never one picked (counted for at most 30 periods when the signs change more than once). The exact rate is recognised when it is a fraction with a small denominator or at most 15 decimal places." doc
  "Finance" category
  pv _number :> v
  pmt _number :> p
  fv _number :> w
  nper _nper :> n
  n 0 = [ "with no periods there is no rate to find" fail-range ] when
  v p w n timing _due _coefficients places "rate per period" "rates per period" _solve-rates ;

META: rate-per-period
  use-when "You know the amount, the payments and the term and want the interest rate they imply." ;
  expects "The present value, such as 1000" ;
  see-also internal-rate payment ;
;

: effective-rate ( nominal:str compounds:str="12" places:str="" -- str )
  "The effective annual rate of a nominal annual rate compounded compounds times a year (1 to 1000): (1 + j/m)^m - 1, exact. Rates are written 0.06 or 6%. A % belongs to the one number it follows, so 67/10% is 67 divided by 10%: write 67/10 percent as 6.7% or 67%/10. j/m must be above -100%. places rounds the result." doc
  "Finance" category
  nominal _number :> j
  compounds "compounds" 1 1000 _whole :> m
  j m rat:ratio :> r
  r -1 <= [ "the rate per period must be above -100%" fail-range ] when
  r m _growth 1 - places _show ;

META: effective-rate
  use-when "You want what a nominal yearly rate compounded monthly or daily really earns or costs." ;
  expects "A nominal annual rate such as 6%" ;
  see-also nominal-rate ;
;

: nominal-rate ( effective:str compounds:str="12" places:str="" -- str )
  "The nominal annual rate, compounded compounds times a year (1 to 1000), that has the given effective annual rate: m ((1 + e)^(1/m) - 1). It is exact when the root is a fraction (proved by substitution); otherwise E_RANGE in exact mode and a decimal marked with ~ in approx mode (measured relative error under 1e-14). e must be above -100%. places rounds exact results only." doc
  "Finance" category
  effective _rate :> e
  compounds "compounds" 1 1000 _whole :> m
  0 m 1 + range [ :> i { [ i 0 = ] [ -1 e - ] [ i m = ] [ 1 ] [ 0 ] } cond ] map :> cs
  1 e + math:>num 1.0 m int>num / fpow :> y
  cs y _exact-root :> found
  found len 0 > [ found first 1 - m * places _show ] [
    1 e + _ln m int>num / _expm1 m int>num * "the nominal rate" _inexact
  ] if ;

META: nominal-rate
  use-when "You know the effective yearly rate and want the nominal rate for monthly or other compounding." ;
  expects "An effective annual rate such as 0.21" ;
  see-also effective-rate ;
;

: compound ( amount:str rate:str nper:str places:str="" -- str )
  "Compound growth of a single amount: amount (1 + rate)^nper, keeping the sign of the amount. The rate is per period, above -100%, and nper a whole number from 0 to 1200. A % belongs to the one number it follows, so 67/10% is 67 divided by 10%: write 67/10 percent as 6.7% or 67%/10. Exact; places rounds the result." doc
  "Finance" category
  amount _number rate _rate nper _nper _growth * places _show ;

META: compound
  use-when "You want what one sum grows (or shrinks) to at a steady rate." ;
  expects "An amount such as 1000" ;
  see-also future-value simple-interest ;
;

: simple-interest ( principal:str rate:str time:str places:str="" -- str )
  "Simple interest, principal x rate x time, and the total with the principal, on two lines. Both keep the sign of the principal (positive for money lent or deposited as you write it). The rate is per unit of time, above -100%; time is 0 or more and may be a fraction such as 90/365 (the day count is yours to choose). Exact; places rounds each line." doc
  "Finance" category
  principal _number :> v
  time _number :> t
  t 0 < [ "the time must be 0 or more" fail-range ] when
  v rate _rate * t * :> interest
  "interest: " interest places _show cat "\ntotal: " cat v interest + places _show cat ;

META: simple-interest
  use-when "You want interest that is not compounded, for example for a few months or days." ;
  expects "The principal, such as 1000" ;
  see-also compound ;
;

: net-present-value ( flows:str rate:str places:str="" -- str )
  "The net present value of cash flows at a rate per period (above -100%): the sum of flow t / (1 + rate)^t. The FIRST flow is at time 0 and is not discounted (spreadsheets' NPV discounts it). Flows are separated by commas, semicolons, spaces or line breaks (no thousands separators), at most 600; money received is positive, money paid negative. No flows is E_COERCE. Exact; places rounds the result." doc
  "Finance" category
  flows _flows :> cs
  1 1 rate _rate + rat:ratio :> y
  cs rev y _horner places _show ;

META: net-present-value
  use-when "You want what a series of future cash flows is worth today at a required rate." ;
  expects "Cash flows, one per period, such as -1000, 500, 700" ;
  see-also internal-rate ;
;

: internal-rate ( flows:str places:str="" -- str )
  "The internal rate of return per period: the rate at which the net present value of the flows (the first at time 0) is 0. Every rate above -100% is searched. One rate is given as a number (0.1 is 10%): exact when substitution proves it, else E_RANGE in exact mode and a decimal marked with ~ in approx mode. Several rates are all listed, never one picked (only for at most 31 flows when the signs change more than once, else E_RANGE). An exact rate is recognised when it is a fraction with a small denominator or at most 15 decimal places. A ~ rate is found as 1 + rate in floating point, so its error is absolute, under 1e-15 measured for a single rate: a rate close to 0 has fewer correct digits. No rate, or every rate (all flows 0), is E_RANGE. places rounds exact results only." doc
  "Finance" category
  flows _flows rev places "internal rate of return" "internal rates of return" _solve-rates ;

META: internal-rate
  use-when "You want the return of an investment from its cash flows." ;
  expects "Cash flows, one per period, such as -1000, 500, 700" ;
  see-also net-present-value rate-per-period ;
;

: amortisation ( amount:str rate:str nper:str places:str="2" -- str )
  "The repayment schedule of a loan of the given amount (above 0) at a rate per period, over nper periods (1 to 600) with payments at the end of each: one line per period with period, payment, interest, principal and balance, all positive for a loan. Rounding: the level payment and each period's interest are rounded to places decimals (0 to 10), halves away from zero; the last payment (or an earlier one that would overpay) is balance plus interest, so the balance ends at exactly 0. A payment that does not cover the interest is E_RANGE. A calculation aid, not financial advice: lenders may round and count days differently." doc
  "Finance" category
  places _places :> p
  amount rate nper p _schedule [ p _row-text ] map :> lines
  "period payment interest principal balance\n" lines "\n" join cat ;

META: amortisation
  use-when "You want the month by month split of a loan's payments into interest and principal." ;
  expects "The amount of the loan, such as 10000" ;
  see-also amortisation-totals payment ;
;

: amortisation-totals ( amount:str rate:str nper:str places:str="2" -- str )
  "The totals of the schedule that amortisation gives, with the same rounding: the number of payments, the level payment, the last payment, and the total paid, interest and principal. The principal total is the amount of the loan." doc
  "Finance" category
  places _places :> p
  amount rate nper p _schedule :> rows
  { "periods: " rows len int>str cat
    "payment: " rows first 1 nth p _point cat
    "last payment: " rows last 1 nth p _point cat
    "total paid: " rows 1 _column-total p _point cat
    "total interest: " rows 2 _column-total p _point cat
    "total principal: " rows 3 _column-total p _point cat
  } "\n" join ;

META: amortisation-totals
  use-when "You want the total interest and the total paid on a loan without reading the whole schedule." ;
  expects "The amount of the loan, such as 10000" ;
  see-also amortisation ;
;

: percent-change ( old:str new:str places:str="" -- str )
  "The change from the input to new as a percentage of the size of the input: (new - old) / |old| x 100, written with %. From 80 to 100 is 25%. An old value of 0 is E_RANGE. places rounds the percentage." doc
  "Finance" category
  old _number :> a
  a 0 = [ "there is no percentage change from 0" fail-range ] when
  new _number a - 100 * a abs rat:ratio places _show "%" cat ;

META: percent-change
  use-when "You want how much a value rose or fell, in percent." ;
  expects "The old value, such as 80" ;
;

: break-even ( fixed:str price:str variable:str places:str="" -- str )
  "The number of units at which sales cover the fixed costs (the input): fixed / (price - variable cost per unit). It is not rounded up to a whole unit. The price must be above the variable cost and the fixed costs 0 or more, else E_RANGE." doc
  "Finance" category
  fixed _number :> f
  price _number variable _number - :> margin
  f 0 < [ "the fixed costs must be 0 or more" fail-range ] when
  margin 0 <= [ "the price must be above the variable cost" fail-range ] when
  f margin rat:ratio places _show ;

META: break-even
  use-when "You want how many units must be sold to cover fixed costs." ;
  expects "The fixed costs, such as 5000" ;
;
