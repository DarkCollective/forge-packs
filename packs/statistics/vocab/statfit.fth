\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ statfit: curves with two parameters fitted to x y pairs, in decimals. The models are
\   linear y = a + b x     logarithmic y = a + b ln(x)     exponential y = a b^x     power y = a x^b
\ `direct` makes the sum of the squares of the gaps in y least. `logs` fits a straight line to ln(y) instead, as pocket
\ calculators and spreadsheets do. r-squared is of y itself in both, so that the models can be compared.
\ A fit is a record { model a b r2 }; for the exponential model b is the logarithm of the base. Internal.
IN: statfit

: _sum ( xs:list -- num ) xs 0.0 [ + ] reduce ;
: _mean ( xs:list -- num ) xs _sum xs len int>num / ;

: _plain ( t:str -- str ) t ".0" ends-with? [ t 0 t len 2 - slice ] [ t ] if ;

\ x to 10 digits, for an x whose first digit stands at 10^e.
: _rounded ( x:num e:num -- num )
  9.0 e - :> k
  k 0.0 >= [ x 10.0 k fpow * round 10.0 k fpow / ] [ x 10.0 k neg fpow / round 10.0 k neg fpow * ] if ;

: short ( x:num -- str )
  "A decimal rounded to 10 significant digits." doc
  "Statistics" category
  x 0.0 = [ "0" ] [
    x abs ln 2.302585092994046 / floor :> e
    e -6.0 < e 15.0 > or [
      x e 2.302585092994046 * neg exp * 0.0 _rounded value:to-text _plain "e" cat e num>int int>str cat
    ] [ x e _rounded value:to-text _plain ] if
  ] if ;

\ { a b } of the least-squares line.
: _line ( us:list ys:list -- list )
  us _mean :> mu
  ys _mean :> my
  us [ mu - ] map :> ds
  ds ys zip [ :> p p first p second my - * ] map _sum ds [ dup * ] map _sum / :> b
  { my b mu * - b } ;

\ ---- y = a exp(k t), the gaps in y made least: for each k the best a is known, so that k alone is searched for ----

\ { P P' Q Q' } for P = sum of y e, Q = sum of e^2 with e = exp(k t), and their derivatives by k.
: _sums ( ts:list ys:list k:num -- list )
  0 ts len range { 0.0 0.0 0.0 0.0 } [
    :> i :> s
    ts i nth :> t
    ys i nth :> y
    k t * exp :> e
    y e * :> ye
    e e * :> ee
    { s first ye + s second ye t * + s 2 nth ee + s 3 nth 2.0 t * ee * + }
  ] reduce ;

\ How much of the sum of squares of y the curve takes up, to be made greatest, and the sign of its slope.
: _taken ( s:list -- num ) s first dup * s 2 nth / ;
: _slope ( s:list -- num ) s first 2.0 s second * s 2 nth * s first s 3 nth * - * ;

: _rate ( j:int -- num ) j int>num 8.0 / sinh 74.20321057778875 / 40.0 * ;

\ The rate between lo and hi at which the slope is 0, by the Illinois rule: a straight line between the ends gives the next
\ point, and an end that stays twice counts half. The state is { lo slope-lo hi slope-hi side }.
: _narrowed ( st:list m:num f:num -- list )
  f 0.0 > [
    { m f st 2 nth st 3 nth st 4 nth 1 = [ 2.0 / ] when 1 }
  ] [
    { st first st second st 4 nth -1 = [ 2.0 / ] when m f -1 }
  ] if ;

: _flat-point ( ts:list ys:list lo:num hi:num -- num )
  { lo ts ys lo _sums _slope hi ts ys hi _sums _slope 0 }
  1 100 range swap [
    drop :> st
    st first :> a
    st 2 nth :> b
    b a - abs a abs b abs max 1.0e-15 * 1.0e-15 + <= st second st 3 nth = or [ st ] [
      b st 3 nth b a - * st 3 nth st second - / - a max b min :> m
      st m ts ys m _sums _slope _narrowed
    ] if
  ] reduce :> st
  st second abs st 3 nth abs < [ st first ] [ st 2 nth ] if ;

\ At most 200 points, spread evenly over the list.
: _sample ( xs:list -- list )
  xs len 200 <= [ xs ] [ 0 200 range [ xs len * 200 div xs swap nth ] map ] if ;

\ The step j of the scan at which the curve takes up most: from the best of a sample, uphill over all points.
: _summit ( ts:list ys:list -- int )
  ts _sample :> t1
  ys _sample :> y1
  -40 41 range [ :> j t1 y1 j _rate _sums _taken ] map :> gs
  gs gs first [ max ] reduce :> top
  gs [ top = ] find 40 - :> start
  [ :> j ts ys j _rate _sums _taken ] :> height
  { start start height call }
  [
    :> st
    st first :> j
    { -1 1 } [ j + ] map [ abs 40 <= ] filter [ :> k { k k height call } ] map [ second st second > ] filter :> up
    up len 0 = [ st false ] [ up up first [ :> a :> b a second b second > [ a ] [ b ] if ] reduce true ] if
  ] loop first ;

\ { factor*exp(power) k }, or a text when the number cannot be written, as for a power of calendar years.
: _factor ( factor:num power:num k:num -- any )
  power abs 600.0 > k abs 600.0 > or [ "its numbers are too large or small: subtract a starting value from x first" ] [
    { factor power exp * k }
  ] if ;

: _unscaled ( k:num ts:list ys:list c:num scale:num -- any )
  ts ys k _sums :> s
  k scale / :> rate
  s first s 2 nth / rate c * neg rate _factor ;

\ { a k }, or a text that says why there is none.
: _direct-exponential ( us:list ys:list -- any )
  us _mean :> c
  us 0.0 [ c - abs max ] reduce :> scale
  us [ c - scale / ] map :> ts
  ys [ 0.0 = ] all? [ 0 ] [ ts ys _summit ] if :> j
  {
    [ ys [ 0.0 = ] all? ] [ { 0.0 0.0 } ]
    [ j abs 40 = ] [ "no curve of this kind comes closest" ]
    [ ts ys j 1 - _rate j 1 + _rate _flat-point ts ys c scale _unscaled ]
  } cond ;

\ ---- the models ----

: models ( -- list )
  "The names of the models, the simplest first." doc
  "Statistics" category
  { "linear" "logarithmic" "exponential" "power" } ;

: _x-logs? ( model:str -- bool ) model "logarithmic" = model "power" = or ;
: _y-logs? ( model:str -- bool ) model "exponential" = model "power" = or ;

: value ( fit:record x:num -- num )
  "The y of a fitted curve at x." doc
  "Statistics" category
  fit "model" get :> model
  fit "a" get :> a
  fit "b" get :> b
  model _x-logs? [ x ln ] [ x ] if :> u
  model _y-logs? [ b u * exp a * ] [ a b u * + ] if ;

\ 1 - (squares of the gaps)/(squares about the mean), or "undefined" when y is constant.
: _r-squared ( fit:record xs:list ys:list -- any )
  ys _mean :> m
  ys [ m - dup * ] map _sum :> total
  total 0.0 = [ "undefined" ] [
    1.0 xs ys zip [ :> p p second fit p first value - dup * ] map _sum total / -
  ] if ;

\ Why a model cannot be fitted, or "".
: _unfit ( model:str xs:list ys:list method:str -- str )
  {
    [ model _x-logs? xs [ 0.0 <= ] any? and ] [ "needs every x above 0" ]
    [ model _y-logs? method "logs" = and ys [ 0.0 <= ] any? and ] [ "needs every y above 0 when fitted by logs" ]
    [ "" ]
  } cond ;

: _exp-first ( p:list -- any ) 1.0 p first p second _factor ;

: _parameters ( model:str xs:list ys:list method:str -- any )
  model _x-logs? [ xs [ ln ] map ] [ xs ] if :> us
  {
    [ model _y-logs? not ] [ us ys _line ]
    [ method "logs" = ] [ us ys [ ln ] map _line _exp-first ]
    [ us ys _direct-exponential ]
  } cond ;

: attempt ( model:str xs:list ys:list method:str -- any )
  "The fit of a model to decimals, a record { model a b r2 }, or a text that says why there is none. method is direct or logs." doc
  "Statistics" category
  model xs ys method _unfit :> why
  why len 0 > [ why ] [
    model xs ys method _parameters :> p
    p type "str" = [ p ] [
      { { "model" model } { "a" p first } { "b" p second } } >record :> fit
      fit "r2" fit xs ys _r-squared put
    ] if
  ] if ;

: _score ( fit:record -- num ) fit "r2" get dup type "str" = [ drop 1.0 ] when ;

: best ( fits:list -- record )
  "Of a list of fits, the one with the greatest r-squared; the earlier of two that are equal to 12 digits." doc
  "Statistics" category
  fits fits first [ :> f :> top f _score top _score 0.000000000001 + > [ f ] [ top ] if ] reduce ;

: inverse ( fit:record y:num -- num )
  "The x at which a fitted curve has the value y; E_RANGE when there is none or every x has it." doc
  "Statistics" category
  fit "model" get :> model
  fit "a" get :> a
  fit "b" get :> b
  b 0.0 = [ "the fitted curve is constant, so it gives no x" fail-range ] when
  model _y-logs? [
    a 0.0 = [ true ] [ y a / 0.0 <= ] if [ "the fitted curve never reaches y = " y short cat fail-range ] when
    y a / ln b /
  ] [ y a - b / ] if :> u
  model _x-logs? [ u exp ] [ u ] if ;

: _signed ( x:num -- str ) x short :> t t "-" starts-with? [ t ] [ "+" t cat ] if ;

: equation ( fit:record -- str )
  "A fitted curve as text, such as y = 3*2^x, its numbers to 10 digits." doc
  "Statistics" category
  fit "a" get short :> a
  fit "b" get :> b
  "y = " fit "model" get {
    "linear" [ a b _signed cat "*x" cat ]
    "logarithmic" [ a b _signed cat "*ln(x)" cat ]
    "exponential" [ a "*" cat b exp short cat "^x" cat ]
    [ a "*x^" cat b short cat ]
  } case cat ;
