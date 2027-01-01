\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ solve: the engine of the solving topic pack (MATH.md M5.2), in FL over the words of sym, matrix, rat, cplx and math.
\ Internal: a pipeline reaches it through solving:*. An equation is an ext{sym} (an expression alone means expression = 0)
\ and an unknown is named by a str.
\
\   solve:isolate    ( eq:ext{sym} v:str -- record )       { status solutions reason conditions notes }
\   solve:quadratic  ( eq:ext{sym} v:str -- record )       the same shape, degree exactly 2
\   solve:polynomial ( eq:ext{sym} v:str -- record )       the same shape, exact rational coefficients
\   solve:roots      ( eq:ext{sym} v:str sweeps:int -- record )  all complex roots, numeric (Durand-Kerner)
\   solve:root       ( eq:ext{sym} v:str lo:any hi:any steps:int -- num )  one real root in a bracket
\   solve:linear     ( eqs:list vars:list -- record )      a linear system
\
\ A solution is a record { value conditions multiplicity notes }: value is an expression, conditions a list of sym
\ predicates that must hold for it (MATH.md MD9: neq(a,b) means a is not equal to b; principal_sqrt(r) and its kin mean r
\ lies in the range of that principal function), notes a list of str naming solutions that are not listed (the other
\ periods of a periodic function) and the roots left out because a denominator is zero there. status is "solutions", "none" (reason says why)
\ or "all" (every value, under conditions). Every solution is checked by substitution before it is returned: exactly with
\ sym:zero?, else numerically (at fixed sample values of the other letters) to a relative residual of 1e-8; one that
\ fails is E_RANGE.
\
\ A rational equation (v below a fraction line and more than once) is written as P/Q, P and Q polynomials in v, and
\ P = 0 is solved. A root of P where a denominator of the equation as written is zero is no solution: with exact number
\ coefficients the factors P shares with the denominators are divided out by gcd before solving; else the zeros of the
\ denominators of degree 1 are divided out, and each candidate is held against every denominator. Decimals are solved
\ as the fractions they write. polynomial, quadratic and roots refuse such an equation.
IN: solve

\ ---- small helpers ----

: _s ( x:any -- any )
  x sym:>sym ;

: _str ( x:any -- str )
  x sym:>str ;

: _p ( t:str -- any )
  t sym:parse ;

: _add ( a:any b:any -- any )
  a _s b + ;

: _sub ( a:any b:any -- any )
  a _s b - ;

: _mul ( a:any b:any -- any )
  a _s b * ;

: _div ( a:any b:any -- any )
  a _s b / ;

: _neg ( a:any -- any )
  -1 a _mul ;

: _nothing ( -- record )
  { } >record ;

: _bind ( env:record name:str value:any -- record )
  env name value put ;

: _zero-int? ( x:any -- bool )
  x type "int" = [ x 0 = ] [ false ] if ;

\ ---- the text of an expression ----

: _letter? ( c:int -- bool )
  { [ c 97 122 between? ] [ true ] [ c 65 90 between? ] [ true ] [ c 95 = ] [ true ] [ c 127 > ] } cond ;

\ One character of the scan for names: the state is { token depth names }.
: _keep-name? ( tok:str depth:int c:int acc:list -- bool )
  tok len 0 > [
    tok 0 1 slice str>codes first dec-digit? not depth 0 = and c 40 <> and
    acc tok contains? not and
    tok "pi" <> and tok "e" <> and tok "i" <> and
  ] [ false ] if ;

: _end-name ( tok:str depth:int c:int acc:list -- list )
  tok depth c acc _keep-name? [ acc tok append ] [ acc ] if :> names
  { [ c 91 = ] [ depth 1 + ] [ c 93 = ] [ depth 1 - ] [ depth ] } cond :> next
  { "" next names } ;

: _name-step ( st:list c:int -- list )
  c _letter? c dec-digit? or
  [ { st first c cp>str cat st second st 2 nth } ] [ st first st second c st 2 nth _end-name ] if ;

\ The names of the unknowns in the text of an expression, in the order of their first occurrence: a name followed by ( is a
\ function, pi e i are constants and the inside of [ ] is a unit.
: _names ( t:str -- list )
  t " " cat str>codes { "" 0 { } } [ _name-step ] reduce 2 nth ;

: _constant? ( x:any -- bool )
  x _str _names len 0 = ;

\ How often the name v stands in the text t as an unknown.
: _occurrences ( t:str v:str -- int )
  t " " cat str>codes { "" 0 } [
    :> c
    :> st
    st first :> tok
    { [ c _letter? c dec-digit? or ] [ { tok c cp>str cat st second } ]
      [ { "" st second tok v = c 40 <> and [ 1 + ] when } ]
    } cond
  ] reduce second ;

\ The indexes of the characters of codes that stand at bracket depth 0 and are one of the codes in ops.
: _top ( codes:list ops:str -- list )
  ops str>codes :> set
  0 codes len range { 0 { } } [
    :> i
    :> st
    codes i nth :> c
    st first :> d
    { [ c 40 = c 91 = or ] [ { d 1 + st second } ]
      [ c 41 = c 93 = or ] [ { d 1 - st second } ]
      [ d 0 = set c contains? and ] [ { d st second i append } ]
      [ st ]
    } cond
  ] reduce second ;

\ Whether the + or - at index i separates two terms: it does not at the start, after an operator or in 1e+22.
: _binary-sign? ( codes:list i:int -- bool )
  i 0 = [ false ] [
    codes i 1 - nth :> prev
    "^*(+-,=[" str>codes prev contains? [ false ] [
      prev 101 = i 2 >= and [ codes i 2 - nth dec-digit? not ] [ true ] if
    ] if
  ] if ;

: _cuts ( t:str at:list skip:int -- list )
  at { 0 } [ append ] reduce :> froms
  at t len append :> tos
  0 froms len range [
    :> k
    froms k nth k 0 > [ skip + ] when :> from
    t from tos k nth slice
  ] map ;

\ The terms of the sum that a canonical text writes, each with its sign; one term when it is not a sum.
: _terms ( t:str -- list )
  t str>codes :> codes
  codes "+-" _top [ :> i codes i _binary-sign? ] filter :> at
  at { 0 } [ append ] reduce :> froms
  at t len append :> tos
  0 froms len range [
    :> k
    t froms k nth tos k nth slice :> piece
    piece "+" starts-with? [ piece 1 piece len slice ] [ piece ] if
  ] map ;

: _factors ( t:str -- list )
  t t str>codes "*" _top 1 _cuts ;

: _wrapped? ( t:str -- bool )
  t "(" starts-with? [
    t str>codes :> codes
    codes ")" _top len 0 = [
      \ no ) at depth 0 other than the one that closes the first (: check the depth never returns to 0 before the end
      1 codes len 1 - range { 1 true } [
        :> i
        :> st
        codes i nth :> c
        c 40 = [ st first 1 + ] [ c 41 = [ st first 1 - ] [ st first ] if ] if :> d
        { d st second d 0 > and }
      ] reduce second
    ] [ false ] if
  ] [ false ] if ;

: _equation-sides ( t:str -- list )
  t "=" index-of :> at
  at 0 < [ { t "0" } ] [ { t 0 at slice t at 1 + t len slice } ] if ;

: _pow-split ( t:str -- list )
  t str>codes "^" _top :> at
  at len 0 = [ { t } ] [ at first :> i { t 0 i slice t i 1 + t len slice } ] if ;

\ ---- input ----

: names-of ( t:str -- list )
  "The names of the unknowns in the text of an equation as it is written, also one that sym:parse drops, as y in 0*y." doc
  "Solving" category
  t _names ;

META: names-of
  helper ;
;

: condition-text ( c:any -- str )
  "A condition on a solution as text, with a condition that something is not 0 written as x != 0." doc
  "Solving" category
  c sym:>str :> t
  t "neq(" starts-with? t ",0)" ends-with? and [ t 4 t len 3 - slice " != 0" cat ] [ t ] if ;

META: condition-text
  helper ;
;

: half-turn ( -- num )
  "Half a turn in the unit of the angle option, as a decimal: 180 in degrees, 200 in gradians, else pi." doc
  "Solving" category
  math:half-turn :> h h 0 > [ h int>num ] [ pi ] if ;

META: half-turn
  helper ;
;

: number-text ( x:num -- str )
  "The text of a decimal, without the .0 of a whole one." doc
  "Solving" category
  x value:to-text :> t
  t ".0" ends-with? [ t 0 t len 2 - slice ] [ t ] if ;

META: number-text
  helper ;
;

: _sides ( eq:ext{sym} -- any any )
  eq _str :> t
  t len 2000 > [ "the equation is over 2000 characters" fail-range ] when
  t "[" index-of 0 >= [ "quantities with units are not supported" fail-range ] when
  t _equation-sides :> p
  p first _p p second _p ;

: _unknown ( v:str -- str )
  v sym:var _str ;

\ Decimals in a system, and in a rational equation, are the fractions they write: 0.5 is 1/2 and 2.5e-2 is 1/40. The
\ text has been parsed once, so a number is digits, an optional .digits and an optional exponent, and it does not stand
\ inside a name.

: _digit-at? ( c:list i:int -- bool )
  i c len < [ c i nth dec-digit? ] [ false ] if ;

: _name-code? ( c:int -- bool )
  { [ c 97 122 between? ] [ true ] [ c 65 90 between? ] [ true ] [ c dec-digit? ] [ true ] [ c 95 = c 127 > or ] } cond ;

: _digits-end ( c:list i:int -- int )
  i [ :> j c j _digit-at? [ j 1 + true ] [ j false ] if ] loop ;

\ The index after the number that starts at i.
: _number-end ( c:list i:int -- int )
  c i _digits-end :> a
  a c len < [ c a nth 46 = c a 1 + _digit-at? and ] [ false ] if [ c a 1 + _digits-end ] [ a ] if :> b
  b c len < [ c b nth 101 = c b nth 69 = or ] [ false ] if [
    b 1 + c len < [ c b 1 + nth 43 = c b 1 + nth 45 = or ] [ false ] if [ b 2 + ] [ b 1 + ] if :> d
    c d _digit-at? [ c d _digits-end ] [ b ] if
  ] [ b ] if ;

\ The fraction text of one number; a whole number stays as written.
: _fraction-of ( n:str -- str )
  n "." index-of 0 < n "e" index-of 0 < and n "E" index-of 0 < and [ n ] [
    n "E" split "e" join :> t
    t "e" index-of :> at
    at 0 < [ t ] [ t 0 at slice ] if :> m
    at 0 < [ "0" ] [ t at 1 + t len slice ] if :> e
    e "+" starts-with? [ e 1 e len slice ] [ e ] if :> es
    es len 4 > m len 41 > or [ "a decimal number with too many digits or too large an exponent" fail-range ] when
    m "." index-of :> dot
    dot 0 < [ 0 ] [ m len dot - 1 - ] if :> places
    es str>int places - :> scale
    es str>int abs 30 > [ "a decimal number with an exponent over 30" fail-range ] when
    m "." split "" join :> whole
    scale 0 < [ "(" whole cat "/10^" cat scale neg int>str cat ")" cat ]
    [ "(" whole cat "*10^" cat scale int>str cat ")" cat ] if
  ] if ;

\ One step over the codes of a line: the state is { index text }.
: _rewrite-step ( c:list st:list -- list )
  st first :> i
  c i nth dec-digit? i 0 = [ true ] [ c i 1 - nth _name-code? not ] if and [
    c i _number-end :> j
    { j st second c i j slice [ cp>str ] map "" join _fraction-of cat }
  ] [ { i 1 + st second c i nth cp>str cat } ] if ;

: exact-decimals ( t:str -- str )
  "The text t with each decimal number written as the fraction it says." doc
  "Solving" category
  t str>codes :> c
  { 0 "" } [ :> st st first c len < [ c st _rewrite-step true ] [ st false ] if ] loop second ;

META: exact-decimals
  helper ;
;

\ ---- conditions ----

\ u^-n is not zero exactly when u is not.
: _unpowered ( x:any -- any )
  x
  [
    :> y y _str _pow-split :> pw
    pw len 2 = pw first _wrapped? pw first _names len 1 = or and y _str _terms len 1 = and
    y _str _factors len 1 = and y _str "-" starts-with? not and
    [ pw second "-" starts-with? ] [ false ] if
    [ pw first _p true ] [ y false ] if
  ] loop ;

\ k*a is not zero exactly when a is not zero, for a number k other than 0: the other factors of a product.
: _nonzero-core ( x:any -- any )
  x _str :> t
  t _terms len 1 > [ x ] [
    t "-" starts-with? [ t 1 t len slice ] [ t ] if _factors :> fs
    fs [ _p _constant? not ] filter :> letters
    letters len 0 = fs len 1 = t "-" starts-with? not and or [ x ] [ letters 1 [ _p _mul ] reduce ] if
  ] if ;

: _cond ( name:str arg:any extra:str -- record )
  { { "name" name } { "arg" arg } { "extra" extra } } >record ;

: _neq0 ( arg:any -- record )
  "neq" arg _nonzero-core _unpowered "0" _cond ;

: _pred ( name:str arg:any -- record )
  name arg "" _cond ;

: _half-turn ( -- any )
  math:half-turn :> h h 0 > [ h ] [ "pi" _p ] if ;

: _value ( x:any env:record -- any )
  x _s env sym:eval math:>num ;

: _close ( a:num b:num -- bool )
  a b - abs 1.0e-9 <= ;

: _re ( z:any -- num )
  z math:re math:>num ;

: _im ( z:any -- num )
  z math:im math:>num ;

\ A range condition holds exactly when f(f^-1(r)) = r: it is the range of the principal value, with the edges that the
\ branch cuts of the math pack give an exact operand (its zero part counts as +0). r is compared as a float, so a part
\ within 1.0e-14 of an edge is read as on the edge. The tolerance at 0 is relative to the size of r.
: _tiny ( re:num im:num -- num )
  re abs im abs + 1.0e-14 * ;

: _at? ( v:num edge:num -- bool )
  v edge - abs edge abs 1.0 max 1.0e-14 * <= ;

\ Whether v lies between lo and hi; lo-ok and hi-ok say whether it may be on that edge.
: _between-edges? ( v:num lo:num hi:num lo-ok:bool hi-ok:bool -- bool )
  { [ v lo _at? ] [ lo-ok ] [ v hi _at? ] [ hi-ok ] [ v lo > v hi < and ] } cond ;

\ The half turn in which the real part of an angle r is given: that of math.angle for a real r, else radians (MD19).
: _turn-of ( im:num t:num -- num )
  im abs t <= [ half-turn ] [ pi ] if ;

\ Re in [-half/2, half/2]; on either edge Im >= 0.
: _asin-range? ( re:num im:num t:num -- bool )
  im t _turn-of 2.0 / :> h
  im t neg >= :> up
  re h neg h up up _between-edges? ;

\ Re in [0, half]; on either edge Im <= 0.
: _acos-range? ( re:num im:num t:num -- bool )
  im t <= :> down
  re 0.0 im t _turn-of down down _between-edges? ;

\ Re in (-half/2, half/2]; on the upper edge Im != 0 (Im = 0 there is the pole of tan).
: _atan-range? ( re:num im:num t:num -- bool )
  im t _turn-of 2.0 / :> h
  re h neg h false im abs t > _between-edges? ;

\ Im in [-pi/2, pi/2]; on the upper edge Re >= 0, on the lower one Re <= 0.
: _asinh-range? ( re:num im:num t:num -- bool )
  im pi 2.0 / neg pi 2.0 / re t <= re t neg >= _between-edges? ;

\ Im in [-pi/2, pi/2]; on the upper edge Re < 0, on the lower one Re > 0.
: _atanh-range? ( re:num im:num t:num -- bool )
  im pi 2.0 / neg pi 2.0 / re t > re t neg < _between-edges? ;

\ Im in (-pi, pi], as for ln.
: _ln-range? ( im:num -- bool )
  im pi neg pi false true _between-edges? ;

\ Re > 0, or Re = 0 with Im >= 0.
: _right-half? ( re:num im:num t:num -- bool )
  { [ re abs t <= ] [ im t neg >= ] [ re 0.0 > ] } cond ;

\ Re > 0 with Im as for ln, or Re = 0 with Im in [0, pi].
: _acosh-range? ( re:num im:num t:num -- bool )
  im _ln-range? re im t _right-half? and ;

\ Whether z is a principal n-th root: it is 0, or its argument lies in (-pi/n, pi/n].
: _principal-root? ( z:any n:int -- bool )
  z abs 0.0 = [ true ] [
    pi n int>num / :> w
    z _im z _re atan2 w neg w false true _between-edges?
  ] if ;

\ Whether a decimal is what rounding leaves of terms that cancel, such as 0.1+0.2-0.3, or 0. Numbers that are not tiny
\ differ by a multiple of a power of 2 that is not tiny either, here of 2^-76, while a tiny number that was written, such
\ as 3e-13, is no such multiple.
: _residue? ( x:num -- bool )
  x 75557863725914323419136.0 * :> g
  x abs 1.0e-12 <= g g round = and ;

: _is-zero? ( z:any -- bool )
  z math:exact? [ z _s sym:zero? ] [ z _re _residue? z _im _residue? and ] if ;

\ Whether the numeric value z satisfies the predicate of this name (extra is the root order of principal_root).
: _holds? ( name:str z:any extra:str -- bool )
  z _re :> re
  z _im :> im
  re im _tiny :> t
  name {
    "neq" [ z _is-zero? not ]
    "principal_sqrt" [ re im t _right-half? ]
    "principal_root" [ z extra str>int _principal-root? ]
    "principal_ln" [ im _ln-range? ]
    "principal_asin" [ re im t _asin-range? ]
    "principal_acos" [ re im t _acos-range? ]
    "principal_atan" [ re im t _atan-range? ]
    "principal_asinh" [ re im t _asinh-range? ]
    "principal_acosh" [ re im t _acosh-range? ]
    "principal_atanh" [ re im t _atanh-range? ]
  } case ;

\ A condition as a sym predicate: neq(a,0), principal_sqrt(r), principal_root(r,3).
: _predicate ( c:record -- any )
  c "arg" get _str :> a
  c "extra" get :> x
  x "" = [ c "name" get "(" cat a cat ")" cat ] [ c "name" get "(" cat a cat "," cat x cat ")" cat ] if _p ;

\ Why a candidate with a false condition is not a solution.
: _false-reason ( c:record -- str )
  c "name" get "neq" = [ c "arg" get _str " != 0" cat ] [ c _predicate _str ] if :> what
  "it needs " what cat ", which is false" cat ;

\ Whether a condition holds at the values of env. A product is 0 when a factor is, and only a factor shows a residue.
: _cond-holds? ( c:record env:record -- bool )
  c "name" get c "arg" get env _value c "extra" get _holds?
  c "name" get "neq" = [
    c "arg" get _str :> t
    t _terms len 1 = [ t _factors [ _p env _value _is-zero? ] any? not and ] when
  ] when ;

\ A condition whose argument holds no unknown is decided now; one that does is kept. The result is
\ { false-reason kept } where false-reason is "" unless a condition is false.
: _decide-step ( st:list c:record -- list )
  c "arg" get :> a
  a _constant? [
    c _nothing _cond-holds?
    [ st ] [ { c _false-reason st second } ] if
  ] [ { st first st second c _predicate append } ] if ;

: _decide ( conds:list -- list )
  conds { "" { } } [ _decide-step ] reduce ;

\ The predicates of a list, each once.
: _unique ( items:list -- list )
  items { } [ :> x :> acc acc [ _str x _str = ] any? [ acc ] [ acc x append ] if ] reduce ;

\ ---- verification ----

: _z ( re:num im:num -- any )
  re im cplx:make ;

: _samples ( -- list )
  { 0.7 0.3 _z 1.3 2.9 -1.1 _z 0.35 5.2 0.8 _z -1.7 0.9 _z 2.6 0.45 -0.25 _z 4.5 1.1 1.7 _z 0.8 -0.6 -0.4 _z } ;

\ With math.angle deg or grad a complex angle is read in radians (MD19), so 180 - asin(y) is a solution only where asin(y) is a
\ real angle: an equation that holds the unknown in a trigonometric function or an inverse one is sampled at real values
\ of the other letters. A plain number has no complex arc sine or square root, so no angle there is complex.
: _real-samples ( -- list )
  { 0.7 -0.35 0.12 0.93 -0.8 0.45 0.05 1.7 2.6 29.0 0.6 -0.15 4.5 } ;

: _sample-env ( params:list samples:list k:int -- record )
  0 params len range _nothing [
    :> j
    :> env
    env params j nth samples k j 5 * + samples len mod nth _bind
  ] reduce ;

\ The fraction that a float is.
: _dyadic ( x:num -- any )
  { x 1 } [
    :> st
    st first :> y
    y y round = [ st false ] [ { y 2.0 * st second 2 * } true ] if
  ] loop :> st
  st first num>int st second rat:ratio ;

\ The float value of a candidate as an exact number. A candidate is exact, so a zero part of it counts as +0, while its
\ float value may give such a part a -0.0 or a rounding residue, either of which names a side of a cut: a part within
\ 1.0e-14 of 0, relative to the size, is 0. An exact argument also has a complex square root and logarithm.
: _as-exact ( x:any -- any )
  x math:exact? [ x ] [
    x _re :> re
    x _im :> im
    re im _tiny :> t
    re abs t <= [ 0 ] [ re _dyadic ] if im abs t <= [ 0 ] [ im _dyadic ] if cplx:make
  ] if ;

\ "pass" when the two sides agree with v = x, else "fail".
: _compare-sides ( l:any r:any v:str x:any env:record -- str )
  env v x _bind :> env2
  l env2 _value :> a
  r env2 _value :> b
  a _s b - _nothing _value abs
  a abs b abs max 1.0 max 1.0e-8 * <= [ "pass" ] [ "fail" ] if ;

\ More values, further out and on both axes, for a condition that none of the others satisfies. They are exact numbers:
\ asin of an exact 3/2 has its complex value, which the same as a float has not.
: _half-of ( n:int -- any ) n 2 rat:make ;

: _more-real-samples ( -- list )
  { -241 -61 -17 -7 -3 -2 -1 0 1 2 3 7 17 61 241 } [ _half-of ] map ;

: _more-samples ( -- list )
  _more-real-samples
  { { 0 1 } { 0 -4 } { 0 11 } { 0 -23 } { -50 6 } { -50 -6 } { 50 6 } { 50 -6 } }
  [ :> z z 0 nth _half-of z 1 nth _half-of cplx:make ] map cat ;

\ { letter offset scale } for a condition whose argument is offset + scale * letter with constants, else an empty list.
: _linear-in ( c:record p:str -- list )
  [ c "arg" get p sym:coeffs ] [ drop { } ] try :> cs
  cs len 2 = [ cs [ _constant? ] all? ] [ false ] if
  [ { p cs 0 nth _nothing _value cs 1 nth _nothing _value } ] [ { } ] if ;

\ The environment with the letter of l set so that the condition argument takes the value w.
: _solve-env ( env:record l:list w:any -- record )
  env l 0 nth w l 1 nth - l 2 nth / _bind ;

\ Environments beyond the usual ones: more values for every letter, and, where the argument of a condition is linear in
\ a letter, values of that letter which give the argument each of them.
: _more-envs ( params:list conds:list samples:list -- list )
  0 samples len range [ :> k params samples k _sample-env ] map :> plain
  conds [ :> c params [ :> p c p _linear-in ] map [ len 0 > ] filter ] map { } [ cat ] reduce :> linear
  plain linear [
    :> l
    0 samples len range [ :> k params samples k _sample-env l samples k nth _solve-env ] map
  ] map { } [ cat ] reduce cat ;

\ One sample: "skip" when a condition is false there or a side has no value, else "pass" or "fail". The float value of v
\ is tried first; when the sides do not agree with it, or have no value, its exact form decides.
: _try-sample ( l:any r:any v:str value:any conds:list env:record -- str )
  [
    conds [ env _cond-holds? ] all? [
      [ l r v value env _value env _compare-sides ] [ drop "skip" ] try :> first
      first "pass" = [ first ] [
        [ l r v value env _value _as-exact env _compare-sides ] [ drop first ] try
      ] if
    ] [ "skip" ] if
  ] [ drop "skip" ] try ;

: _exact-zero? ( l:any r:any v:str value:any -- bool )
  [
    _nothing v value _bind :> env
    l _s env sym:where r _s env sym:where _sub :> d
    d sym:zero? [ true ] [ d _nothing sym:eval _s sym:zero? ] if
  ] [ drop false ] try ;

: _others ( l:any r:any value:any v:str -- list )
  l _str " " cat r _str cat " " cat value _str cat _names [ v <> ] filter ;

: _fail-check ( v:str value:any why:str -- )
  "cannot return " v cat " = " cat value _str cat ": " cat why cat fail-range ;

\ ---- denominators: conditions from powers with a negative exponent ----

: _call? ( t:str -- bool )
  t "(" index-of 0 > t ")" ends-with? and [
    t 0 t "(" index-of slice str>codes [ :> c c _letter? c dec-digit? or ] all?
    t t "(" index-of t len slice _wrapped? and
  ] [ false ] if ;

: _inner ( t:str -- str )
  t 1 t len 1 - slice ;

: _args ( t:str -- list )
  t "(" index-of :> at
  t at 1 + t len 1 - slice :> body
  body body str>codes "," _top 1 _cuts ;

\ The text of a base raised to a negative number, as a list of none or one.
: _pole-base ( base:str e:str -- list )
  e "-" starts-with? e "(-" starts-with? or [ { base } ] [ { } ] if ;

\ The expressions directly inside the text t: the terms, factors, base and exponent or arguments. A second list holds the
\ pole bases that t itself writes.
: _parts ( t:str -- list list )
  t _terms :> terms
  t "-" starts-with? terms len 1 = and [ { t 1 t len slice } ] [ t _factors ] if :> fs
  t _pow-split :> pw
  {
    [ terms len 1 > ] [ terms { } ]
    [ t "-" starts-with? fs len 1 > or ] [ fs { } ]
    [ pw len 2 = ] [ pw pw first pw second _pole-base ]
    [ t _wrapped? ] [ { t _inner } { } ]
    [ t _call? ] [ t _args { } ]
    [ { } { } ]
  } cond ;

\ Every expression inside the text t, t itself included.
: _subterms ( t:str -- list )
  { t } { }
  [
    :> found :> todo
    todo len 0 > [
      todo first _parts drop :> below
      todo 1 todo len slice below cat found todo first append true
    ] [ todo found false ] if
  ] loop nip ;

: _trig-call? ( t:str v:str -- bool )
  t _call? [
    { "sin" "cos" "tan" "asin" "acos" "atan" } t 0 t "(" index-of slice contains?
    [ t _p v sym:free-of not ] [ false ] if
  ] [ false ] if ;

\ Whether the unknown stands in a trigonometric function or an inverse one somewhere in the text t.
: _in-trig? ( t:str v:str -- bool )
  t _subterms [ v _trig-call? ] any? ;

\ "pass" when the sample values of the other letters show the value right, "fail" when one shows it wrong, else "skip".
: _sampled ( l:any r:any v:str value:any conds:list -- str )
  l r value v _others :> params
  params len 0 = [ 1 ] [ 12 ] if :> n
  math:half-turn 0 > [ l _str v _in-trig? r _str v _in-trig? or ] [ false ] if [ _real-samples ] [ _samples ] if
  :> samples
  0 n range [ :> k l r v value conds params samples k _sample-env _try-sample ] map :> results
  results "pass" contains? results "fail" contains? or params len 0 = or [ results ] [
    params conds math:half-turn 0 > [ _more-real-samples ] [ _more-samples ] if _more-envs
    [ :> env l r v value conds env _try-sample ] map
  ] if :> checked
  { [ checked "fail" contains? ] [ "fail" ] [ checked "pass" contains? ] [ "pass" ] [ "skip" ] } cond ;

\ Fail unless the value satisfies the equation, at sample values of the other letters or else exactly. The exact
\ substitution comes second: on powers of radicals it can cost more than the step limit.
: _verify ( l:any r:any v:str value:any conds:list -- )
  l r v value conds _sampled :> found
  found "pass" = [ true ] [ l r v value _exact-zero? ] if [ ] [
    v value
    found "fail" = [ "it does not satisfy the equation" ] [ "it could not be checked by substitution" ] if _fail-check
  ] if ;

\ The bases raised to a negative number anywhere in the expression text t.
: _denominators ( t:str -- list )
  { t } { }
  [
    :> found :> todo
    todo len 0 > [
      todo first _parts :> here :> below
      todo 1 todo len slice below cat found here cat true
    ] [ todo found false ] if
  ] loop nip ;

: _dens ( l:any r:any -- list )
  l _str _denominators r _str _denominators cat ;

\ Whether the text t, at the values of env, is nothing but the rounding of the terms that make it: as a sum, or in a
\ factor or the base of a power of it.
: _cancels? ( t:str env:record -- bool )
  t _terms :> terms
  terms [ _p env _value ] map :> parts
  t "-" starts-with? [ t 1 t len slice ] [ t ] if :> u
  u _factors :> fs
  u _pow-split :> pw
  {
    [ parts 0 [ + ] reduce abs parts 0.0 [ abs + ] reduce 1.0e-9 * <= ] [ true ]
    [ terms len 1 > ] [ false ]
    [ fs len 1 > ] [ fs [ env recurse ] any? ]
    [ pw len 2 = ] [ pw second "-" starts-with? not [ pw first env recurse ] [ false ] if ]
    [ t _wrapped? ] [ t _inner env recurse ]
    [ false ]
  } cond ;

\ Whether z is 0 whatever the letters in it are, as far as sample values show: some of them give it a value and none of
\ those a value apart from 0. sym:zero? does not see this where it takes a polynomial gcd.
: _vanishes? ( z:any -- bool )
  z _str _names :> params
  params len 0 = [ false ] [
    0 12 range [
      :> k
      [ z _str params _samples k _sample-env _cancels? [ "zero" ] [ "not" ] if ] [ drop "skip" ] try
    ] map :> found
    found "zero" contains? found "not" contains? not and
  ] if ;

\ Each denominator, with the unknown replaced by value, as a condition; the pair { bad conds }.
: _den-conds ( dens:list v:str value:any -- list )
  _nothing v value _bind :> env
  dens { "" { } } [
    :> d
    :> st
    [
      d _p env sym:where :> z
      z _s sym:zero? [ true ] [ z _vanishes? ] if [ { "the denominator " d cat " is zero" cat st second } ]
      [ { st first st second z _neq0 append } ] if
    ] [ drop { "the denominator " d cat " is zero" cat st second } ] try
  ] reduce ;

\ ---- exact square and n-th roots of a rational ----

\ The pair { s m } with n = s*s*m, the square factors up to 10000 and a final whole square taken out.
: _square-part ( n:int -- list )
  n 1 <= [ { 1 n } ] [
    { 2 1 n }
    [
      :> st
      st first :> k
      st 2 nth :> m
      k k * m <= k 10000 <= and [
        m k k * mod 0 = [ { k st second k * m k k * div } ] [ { k 1 + st second m } ] if true
      ] [ st false ] if
    ] loop :> st
    st 2 nth :> m
    m util:isqrt :> root
    root root * m = [ { st second root * 1 } ] [ { st second m } ] if
  ] if ;

\ The square root of an int or a rat as an expression: 2*sqrt(2), 1/2*i*sqrt(3), 3/4.
: _sqrt-q ( x:any -- any )
  x rat:num :> n
  x rat:den :> d
  n d * abs _square-part :> sq
  sq first d rat:ratio _s
  sq second 1 = [ ] [ "sqrt(" sq second int>str cat ")" cat _p * ] if
  n 0 < [ "i" _p * ] when ;

\ The integer n-th root of a non-negative integer, or -1 when there is none.
: _iroot ( x:int n:int -- int )
  x 2 < [ x ] [
    { 0 x 1 + }
    [
      :> st
      st first :> lo
      st second :> hi
      hi lo - 1 > [
        lo hi + 2 div :> mid
        mid n pow x <= [ { mid hi } ] [ { lo mid } ] if true
      ] [ st false ] if
    ] loop
    first :> r
    r n pow x = [ r ] [ -1 ] if
  ] if ;

\ ---- the n n-th roots ----

: _unity-exp ( n:int k:int -- str )
  "exp(" k 2 * int>str cat "*pi*i/" cat n int>str cat ")" cat ;

: _unity-general ( n:int -- list )
  0 n range [ n swap _unity-exp ] map ;

: _unity ( n:int -- list )
  n {
    1 [ { "1" } ]
    2 [ { "1" "-1" } ]
    3 [ { "1" "-1/2+1/2*i*sqrt(3)" "-1/2-1/2*i*sqrt(3)" } ]
    4 [ { "1" "-1" "i" "-i" } ]
    6 [
      { "1" "-1" "1/2+1/2*i*sqrt(3)" "1/2-1/2*i*sqrt(3)" "-1/2+1/2*i*sqrt(3)" "-1/2-1/2*i*sqrt(3)" }
    ]
    [ n _unity-general ]
  } case [ _p ] map ;

\ Whether r is a constant real below zero.
: _negative? ( r:any -- bool )
  r _constant? [
    r _nothing _value :> z
    z _im 0.0 = [ z _re 0.0 < ] [ false ] if
  ] [ false ] if ;

\ One n-th root of r: exact when r is an exact perfect power, else r^(1/n), rotated for a negative real r.
: _principal-root ( r:any n:int -- any )
  r rat:number? [
    r rat:num :> p
    r rat:den :> q
    p abs n _iroot :> a
    q n _iroot :> b
    a 0 >= b 0 > and p 0 >= n 2 mod 1 = or and [ a b rat:ratio p 0 < [ _neg ] when _s ] [ false ] if
  ] [ false ] if
  :> exact
  exact type "bool" = [
    r _negative? [
      "(" r _neg _str cat ")^(1/" cat n int>str cat ")" cat _p :> mag
      n 2 mod 1 = [ mag _neg ] [ mag "exp(i*pi/" n int>str cat ")" cat _p _mul ] if
    ] [ "(" r _str cat ")^(1/" cat n int>str cat ")" cat _p ] if
  ] [ exact ] if ;

: _roots-of ( x:any n:int -- list )
  x _s _nothing sym:eval :> r
  r _s sym:zero? [ { 0 } ] [
    n 2 = r rat:number? and [ r _sqrt-q :> s { s s _neg } ] [
      n 2 = [ "sqrt(" r _str cat ")" cat _p :> s { s s _neg } ] [
        r n _principal-root :> base
        n _unity [ :> w w base _mul ] map
      ] if
    ] if
  ] if ;

\ ---- branches: { value conditions multiplicity notes dead } ----

: _branch ( value:any conds:list notes:list dead:str -- record )
  { { "value" value } { "conditions" conds } { "multiplicity" 1 } { "notes" notes } { "dead" dead } } >record ;

: _dead ( why:str conds:list notes:list -- record )
  0 conds notes why _branch ;

: _periodic ( u:str value:any period:str v:str -- str )
  u " = " cat value _str cat " + " cat period cat "*k" cat :> family
  u v = [ "for every integer k, " family cat " is also a solution (not listed)" cat ] [
    "not listed: the other periods, " family cat " for integer k (solutions only where this has one)" cat
  ] if ;

\ Whether the text of an angle names pi where the evaluator counts it: in a sum, a product, the base of a power, abs or
\ sqrt. Such an argument of sin, cos or tan is in radians whatever math.angle says (MATH.md 6.3).
: _names-pi? ( t:str -- bool )
  t _terms :> terms
  t "-" starts-with? terms len 1 = and [ t 1 t len slice ] [ t ] if :> u
  u _factors :> fs
  u _pow-split :> pw
  {
    [ terms len 1 > ] [ terms [ recurse ] any? ]
    [ fs len 1 > ] [ fs [ recurse ] any? ]
    [ pw len 2 = ] [ pw first recurse ]
    [ u _wrapped? ] [ u _inner recurse ]
    [ u _call? u "abs(" starts-with? u "sqrt(" starts-with? or and ] [ u _args first recurse ]
    [ u "pi" = ]
  } cond ;

: _turns ( halves:int rad:bool -- str )
  math:half-turn 0 > rad not and [ halves math:half-turn * int>str ] [ halves 1 = [ "pi" ] [ halves int>str "*pi" cat ] if ] if ;

\ The inverse of a function of one argument: a list of { value conditions period } for f(u) = r.
: _way ( value:any conds:list period:str -- record )
  { { "value" value } { "conditions" conds } { "period" period } } >record ;

: _app ( f:str x:any -- any )
  f "(" cat x _str cat ")" cat _p ;

\ A range condition on a right side. A letter may be complex, so the condition is kept for it.
: _ranged ( name:str r:any -- list )
  { name r _pred } ;

: _plain-way ( value:any period:str -- record )
  value { } period _way ;

: _ranged-way ( f:str name:str r:any -- record )
  f r _app name r _ranged "" _way ;

: _half ( rad:bool -- any )
  rad [ "pi" _p ] [ _half-turn ] if ;

\ f(r) for an inverse trigonometric f; in radians (in deg mode) for an argument that names pi.
: _arc ( f:str r:any rad:bool -- any )
  f r _app :> a
  math:half-turn 0 > rad and [ a "pi/" math:half-turn int>str cat _p _mul ] [ a ] if ;

: _sin-ways ( r:any rad:bool -- list )
  "asin" r rad _arc :> a
  { a 2 rad _turns _plain-way rad _half a _sub 2 rad _turns _plain-way } ;

: _sinh-ways ( r:any -- list )
  "asinh" r _app :> a
  { a "2*pi*i" _plain-way "i*pi" _p a _sub "2*pi*i" _plain-way } ;

: _even-ways ( f:str r:any period:str -- list )
  f r _app :> a
  { a period _plain-way a _neg period _plain-way } ;

: _cos-ways ( r:any rad:bool -- list )
  "acos" r rad _arc :> a
  2 rad _turns :> period
  { a period _plain-way a _neg period _plain-way } ;

: _tan-ways ( r:any rad:bool -- list )
  { "atan" r rad _arc { r _s 2 pow 1 _add _neq0 } 1 rad _turns _way } ;

: _no-inverse ( what:str -- )
  "cannot isolate the unknown: " what cat fail-range ;

\ In deg and grad mode an inverse function cannot equal an angle written with pi: the sin of it would be read in radians.
: _degrees-only ( r:any -- )
  math:half-turn 0 > r _str _names-pi? and
  [ "with the option \"Angle unit\" (math.angle) set to " math:angle cat ", an inverse function that equals an angle written with pi: write the angle in that unit" cat _no-inverse ]
  when ;

: _inverses ( f:str r:any rad:bool -- list )
  f { "asin" "acos" "atan" } swap contains? [ r _degrees-only ] when
  f {
    "sqrt" [ { r _s 2 pow "principal_sqrt" r _ranged "" _way } ]
    "exp" [ { "ln" r _app { r _neq0 } "2*pi*i" _way } ]
    "ln" [ { "exp" "principal_ln" r _ranged-way } ]
    "log10" [ { "10" _p r _s pow "principal_ln" r "ln(10)" _p _mul _ranged "" _way } ]
    "sin" [ r rad _sin-ways ]
    "cos" [ r rad _cos-ways ]
    "tan" [ r rad _tan-ways ]
    "asin" [ { "sin" "principal_asin" r _ranged-way } ]
    "acos" [ { "cos" "principal_acos" r _ranged-way } ]
    "atan" [ { "tan" "principal_atan" r _ranged-way } ]
    "sinh" [ r _sinh-ways ]
    "cosh" [ "acosh" r "2*pi*i" _even-ways ]
    "tanh" [ { "atanh" r _app { r _s 2 pow 1 _sub _neq0 } "pi*i" _way } ]
    "asinh" [ { "sinh" "principal_asinh" r _ranged-way } ]
    "acosh" [ { "cosh" "principal_acosh" r _ranged-way } ]
    "atanh" [ { "tanh" "principal_atanh" r _ranged-way } ]
    [ "cannot invert the function " f cat ", so the unknown cannot be isolated" cat fail-range { } ]
  } case ;

\ Two ways with the same value are one (sin(u) = 1 has one principal angle).
: _distinct-ways ( ways:list -- list )
  ways { } [
    :> w
    :> acc
    acc [ "value" get w "value" get _sub sym:zero? ] any? [ acc ] [ acc w append ] if
  ] reduce ;

: _product ( items:list -- any )
  items 1 [ _p _mul ] reduce ;

\ A goal is an equation u = r still to be undone: u a text that holds the unknown, r an expression.
: _goal ( u:str r:any conds:list notes:list -- record )
  { { "u" u } { "r" r } { "conditions" conds } { "notes" notes } } >record ;

: _free? ( t:str v:str -- bool )
  t _p v sym:free-of ;

: _sum-step ( terms:list r:any v:str conds:list notes:list -- list )
  terms [ v _free? not ] filter :> with
  with len 1 = [ ] [ "it stands in more than one term" _no-inverse ] if
  terms [ v _free? ] filter 0 [ _p _add ] reduce :> others
  { with first r others _sub sym:collect conds notes _goal } ;

: _product-step ( fs:list r:any v:str conds:list notes:list -- list )
  fs [ v _free? not ] filter :> with
  with len 1 = [ ] [ "it stands in more than one factor" _no-inverse ] if
  fs [ v _free? ] filter _product sym:collect :> k
  k _s sym:zero? [ "its coefficient is 0" _no-inverse ] when
  { with first r k _div sym:collect conds k _neq0 append notes _goal } ;

\ Whether none of the conditions is already false.
: _possible? ( conds:list -- bool )
  conds _decide first "" = ;

\ Whether r^q = b^p exactly, for positive rationals r and b.
: _same-power? ( r:any b:any p:int q:int -- bool )
  p abs :> m
  r rat:num q pow b p 0 < [ rat:num ] [ rat:den ] if m pow *
  r rat:den q pow b p 0 < [ rat:den ] [ rat:num ] if m pow * = ;

\ ln(r)/ln(b) as a fraction p/q with q <= 64 and |p| <= 1024 when it is one, proved by r^q = b^p, else false.
: _log-ratio ( r:any b:any -- any )
  r _nothing sym:eval :> x
  b _nothing sym:eval :> y
  x rat:number? y rat:number? and [ x rat:num 0 > y rat:num 0 > and y rat:num y rat:den <> and ] [ false ] if [
    "ln" x _app _nothing _value "ln" y _app _nothing _value / :> v
    1 65 range [
      :> q
      v q int>num * :> t
      t t round - abs 1.0e-9 <= t abs 1024.5 < and
      [ x y t round num>int q _same-power? ] [ false ] if
    ] find :> at
    at 0 < [ false ] [ v at 1 + int>num * round num>int at 1 + rat:ratio _s ] if
  ] [ false ] if ;

\ b^e = r with the unknown in the exponent e: the principal logarithm, and the other periods as a note.
: _exponent-step ( b:str e:str r:any v:str conds:list notes:list -- list )
  "ln" r _app :> top
  b "e" = [ false ] [ r b _p _log-ratio ] if :> ratio
  b "e" = [ top ] [ ratio type "bool" = [ top "ln" b _p _app _div ] [ ratio ] if ] if :> y
  b "e" = [ "2*pi*i" ] [ "2*pi*i/ln(" b cat ")" cat ] if :> period
  b "e" = [ { r _neq0 } ] [ { r _neq0 b _p _neq0 b _p 1 _sub _neq0 } ] if :> extra
  conds extra cat _possible? [ notes e y period v _periodic append ] [ notes ] if :> more
  { e y conds extra cat more _goal } ;

: _integer-power-step ( b:str n:int r:any conds:list notes:list -- list )
  n 12 > [ "an exponent over 12" _no-inverse ] when
  r n _roots-of [ :> y b y conds notes _goal ] map ;

: _negative-power-step ( b:str n:int r:any conds:list notes:list -- list )
  r _s sym:zero? [ { "a power with a negative exponent is never 0" conds notes _dead } ] [
    n 1 = [ b ] [ "(" b cat ")^" cat n int>str cat ] if :> inner
    { inner 1 r _div conds r _neq0 append notes _goal }
  ] if ;

: _root-power-step ( b:str n:int r:any conds:list notes:list -- list )
  n 2 = [ "principal_sqrt" r _ranged ] [ { "principal_root" r n int>str _cond } ] if :> extra
  { b r _s n pow conds extra cat notes _goal } ;

: _unwrap ( t:str -- str )
  t _wrapped? [ t _inner ] [ t ] if ;

\ The fraction with a denominator of at most 64 that a decimal exponent writes, else the number as it is.
: _as-fraction ( k:any -- any )
  k type "num" = [
    1 65 range [ int>num k * :> t t t round - abs 1.0e-12 <= ] find :> at
    at 0 < [ k ] [ k at 1 + int>num * round num>int at 1 + rat:ratio ] if
  ] [ k ] if ;

\ u = base^exponent with the unknown in the base.
: _base-step ( b:str e:str r:any conds:list notes:list -- list )
  e _unwrap _p _nothing sym:eval _as-fraction :> k
  k rat:number? [ ] [ "an exponent that is not a fixed rational number" _no-inverse ] if
  k rat:num :> kn
  k rat:den :> kd
  b _unwrap :> bt
  {
    [ kd 1 = kn 0 > and ] [ bt kn r conds notes _integer-power-step ]
    [ kd 1 = kn 0 < and ] [ bt kn neg r conds notes _negative-power-step ]
    [ kn 1 = kd 1 > and ] [ bt kd r conds notes _root-power-step ]
    [ "a fractional power other than 1/n" _no-inverse { } ]
  } cond ;

: _power-step ( b:str e:str r:any v:str conds:list notes:list -- list )
  b v _free? :> bfree
  e v _free? :> efree
  {
    [ bfree efree not and ] [ b e r v conds notes _exponent-step ]
    [ efree ] [ b e r conds notes _base-step ]
    [ "it stands in both the base and the exponent" _no-inverse { } ]
  } cond ;

: _way-goal ( a:str w:record v:str conds:list notes:list -- record )
  w "period" get :> period
  period "" = conds w "conditions" get cat _possible? not or
  [ notes ] [ notes a w "value" get period v _periodic append ] if :> more
  a w "value" get conds w "conditions" get cat more _goal ;

: _call-step ( u:str r:any v:str conds:list notes:list -- list )
  u 0 u "(" index-of slice :> f
  u _args :> args
  args len 1 = [ ] [ "a function of several arguments" _no-inverse ] if
  args first :> a
  a _names-pi? :> rad
  f r rad _inverses _distinct-ways [ :> w a w v conds notes _way-goal ] map ;

\ One step of undoing: the list of goals (and dead branches) that u = r leads to.
: _step ( g:record v:str -- list )
  g "u" get :> u
  g "r" get :> r
  g "conditions" get :> conds
  g "notes" get :> notes
  u _terms :> terms
  u "-" starts-with? [ u 1 u len slice _factors { "-1" } swap cat ] [ u _factors ] if :> fs
  u _pow-split :> pw
  {
    [ terms len 1 > ] [ terms r v conds notes _sum-step ]
    [ fs len 1 > ] [ fs r v conds notes _product-step ]
    [ pw len 2 = ] [ pw first pw second r v conds notes _power-step ]
    [ u _wrapped? ] [ { u _inner r conds notes _goal } ]
    [ u _call? u "atan2(" starts-with? not and ] [ u r v conds notes _call-step ]
    [ "the form " u cat " has no inverse here" cat _no-inverse { } ]
  } cond ;

: _expand-goal ( g:record v:str -- list )
  g "u" has-key? [
    g "u" get v = [ { g "r" get g "conditions" get g "notes" get "" _branch } ] [ g v _step ] if
  ] [ { g } ] if ;

: _open-goal? ( g:record -- bool )
  g "u" has-key? ;

\ Undo the operations around the unknown in the text u, which equals r. The result is a list of branches.
: _peel ( u:str r:any v:str conds:list notes:list -- list )
  { u r conds notes _goal }
  [ :> goals goals [ _open-goal? ] any? [ goals [ v _expand-goal ] map { } [ cat ] reduce true ] [ goals false ] if ]
  loop
  :> done
  done len 64 > [ "over 64 branches" fail-range ] when
  done ;

\ ---- results ----

: _result ( status:str solutions:list reason:str conds:list -- record )
  { { "status" status } { "solutions" solutions } { "reason" reason } { "conditions" conds } { "notes" { } } }
  >record ;

: _none ( reason:str -- record )
  "none" { } reason { } _result ;

\ Simplify a candidate, keeping it as it is when simplifying has no value (a pole).
: _tidy ( x:any -- any )
  [ x _s _nothing sym:eval sym:simplify ] [ drop x ] try ;

\ Decide the conditions of one branch, add the denominators, check it by substitution.
: _finish-branch ( b:record l:any r:any v:str dens:list -- record )
  b "dead" get "" <> [ b ] [
    b "value" get :> raw
    dens v raw _den-conds :> dc
    b "conditions" get dc second cat _decide :> d
    dc first "" = [ d first ] [ dc first ] if :> bad
    bad "" <> [ b "dead" bad put ] [
      raw _tidy :> value
      d second _unique :> kept
      l r v raw b "conditions" get dc second cat [ "arg" get _constant? not ] filter _verify
      b "value" value put "conditions" kept put
    ] if
  ] if ;

: _same-branch? ( a:record b:record -- bool )
  a "value" get _str b "value" get _str =
  a "conditions" get [ _str ] map b "conditions" get [ _str ] map = and ;

\ Branches with the same value and conditions are one, their multiplicities added.
: _merge ( items:list -- list )
  items { } [
    :> b
    :> acc
    acc [ b _same-branch? ] find :> at
    at 0 < [ acc b append ] [
      acc at acc at nth "multiplicity" acc at nth "multiplicity" get b "multiplicity" get + put set-nth
    ] if
  ] reduce ;

: _strings ( lists:list -- list )
  lists { } [ cat ] reduce { } [ :> x :> acc acc x contains? [ acc ] [ acc x append ] if ] reduce ;

\ A candidate that fails a condition is not dropped silently: the result says which and why.
: _excluded ( b:record -- str )
  "rejected branch " b "value" get _str cat ": " cat b "dead" get cat ;

\ Join the branches of one equation. Candidates that are not solutions are named in the notes; when a periodic function
\ leaves no principal solution the other periods may still hold one, so the status stays "solutions".
: _finish ( branches:list l:any r:any v:str -- record )
  l r _dens :> dens
  branches [ l r v dens _finish-branch ] map :> done
  done [ "dead" get "" = ] filter :> good
  done [ "dead" get "" <> ] filter :> bad
  good _merge :> live
  done [ "notes" get ] map _strings :> periods
  live len 0 = periods len 0 = and [
    bad len 0 = [ "no solution" ] [ bad [ "dead" get ] map { } swap append _strings "; " join ] if _none
  ] [ "solutions" live "" { } _result "notes" bad [ _excluded ] map periods cat put ] if ;

\ ---- polynomials ----

\ The collected coefficients of l - r in v, constant first, without trailing zeros (an empty list is the zero polynomial).
: _trim-zeros ( cs:list -- list )
  cs
  [ :> a a len 0 > [ a last _s sym:zero? [ a 0 a len 1 - slice true ] [ a false ] if ] [ a false ] if ] loop ;

: _coeffs-of ( x:any v:str -- list )
  x v sym:coeffs [ sym:collect ] map _trim-zeros ;

: _poly-of ( l:any r:any v:str -- list )
  l r _sub v _coeffs-of ;

: _cx ( re:num im:num -- any )
  re im cplx:make ;

: _horner ( cs:list z:any -- any )
  cs rev 0 [ :> c :> acc acc z * c + ] reduce ;

\ The scale of the backward error at z: the sum of |a_k| |z|^k.
: _scale ( cs:list z:any -- num )
  z abs :> m
  cs rev 0.0 [ :> c :> acc acc m * c abs + ] reduce ;

: _quadratic-exact ( a:any b:any c:any -- list )
  b _s b _mul 4 a _mul c _mul _sub :> disc0
  disc0 _nothing sym:eval :> disc
  b _neg 2 a _mul _div :> mid
  disc rat:number? a rat:number? and b rat:number? and [
    disc _sqrt-q 2 a _mul abs _div :> off
    { mid off _sub mid off _add }
  ] [
    "sqrt(" disc _s sym:simplify _str cat ")" cat _p 2 a _mul _div :> off
    { mid off _sub mid off _add }
  ] if ;

: _float? ( x:any -- bool )
  x _constant? [ x math:exact? not ] [ false ] if ;

\ The stable formula for float coefficients: q = -(b + sign*sqrt(D))/2, roots q/a and c/q.
: _quadratic-float ( a:any b:any c:any -- list )
  b _s b _mul 4 a _mul c _mul _sub _nothing _value :> d
  d _re 0.0 < d _im 0.0 = and [ 0.0 d _re neg sqrt cplx:make ] [ d _im 0.0 = [ d _re sqrt ] [ d sqrt ] if ] if :> s
  b _nothing _value :> bn
  bn _re s math:re math:>num * bn _im s math:im math:>num * + 0.0 < [ s neg ] [ s ] if :> signed
  bn signed + neg 2.0 / :> q
  q abs 0.0 = [ { 0.0 0.0 } ] [
    { q a _nothing _value / c _nothing _value q / }
  ] if :> found
  { c b a } [ _nothing _value ] map :> p
  found [ :> z p z _horner abs p z _scale 1.0e-10 * <= ] all?
  [ found ] [ "the roots did not pass the residual bound" fail-range { } ] if ;

\ Number coefficients of which one at least is a decimal.
: _numeric-coeffs? ( cs:list -- bool )
  cs [ _float? ] any? cs [ _constant? ] all? and ;

: _quadratic-values ( cs:list -- list )
  cs first :> c
  cs second :> b
  cs 2 nth :> a
  cs _numeric-coeffs?
  [ a b c _quadratic-float ] [ a b c _quadratic-exact ] if ;

: _lead-conds ( a:any -- list )
  a _constant? [ { } ] [ { a _neq0 } ] if ;

: _plain ( value:any conds:list -- record )
  value conds { } "" _branch ;

\ A branch whose value is a numeric root, already checked by the residual bound on its polynomial: _finish-roots does
\ not substitute it again. Every other branch is finished there, with decimals or without.
: _numeric-branch ( b:record -- record )
  b "checked" true put ;

: _quadratic-branches ( cs:list -- list )
  cs 2 nth _lead-conds :> conds
  cs _numeric-coeffs? :> numeric
  cs _quadratic-values [ conds _plain numeric [ _numeric-branch ] when ] map ;

\ ---- rational roots ----

: _divisors ( n:int -- list )
  n 10000000000 > [ "a coefficient is over 10^10: the rational-root search is not attempted, use solving:roots" fail-range ] when
  1 n util:isqrt 1 + range [ :> d n d mod 0 = ] filter :> low
  low low [ :> d n d div ] map cat ;

\ The value of the integer polynomial cs (constant first) at p/q, times q^degree.
: _horner-int ( cs:list p:int q:int -- int )
  cs rev { 0 1 } [
    :> c
    :> st
    { st first p * c st second * + st second q * }
  ] reduce first ;

: _to-integers ( cs:list -- list )
  cs 1 [ rat:den util:lcm ] reduce :> m
  cs [ :> c c rat:num m c rat:den div * ] map ;

\ Synthetic division of the rational list cs (constant first) by (x - root): the quotient.
: _deflate ( cs:list root:any -- list )
  cs rev { { } 0 } [
    :> c
    :> st
    st second root _mul c _add _nothing sym:eval :> next
    { st first next append next }
  ] reduce first :> q
  q 0 q len 1 - slice rev ;

: _try-root ( st:list p:int q:int -- list )
  st first :> cs
  cs len 1 > p abs q gcd 1 = and [
    cs _to-integers p q _horner-int 0 = [
      p q rat:ratio :> root
      { cs root _deflate st second root append }
    ] [ st ] if
  ] [ st ] if ;

\ { rest roots } for a square-free polynomial with rational coefficients.
: _rational-roots ( cs:list -- list )
  cs first _zero-int? [ { cs 1 cs len slice { 0 } } ] [ { cs { } } ] if :> parts
  parts first :> f
  parts second :> found
  f len 2 < [ { f found } ] [
    f _to-integers :> ints
    ints first abs _divisors :> ps
    ints last abs _divisors :> qs
    ps len qs len * 2000 > [ "the rational-root search has over 4000 candidates: use solving:roots" fail-range ] when
    ps [ :> p qs [ :> q { p q } ] map ] map { } [ cat ] reduce :> pairs
    pairs { f found } [
      :> pq
      :> st
      st pq first pq second _try-root pq first neg pq second _try-root
    ] reduce
  ] if ;

: _derivative ( cs:list -- list )
  1 cs len range [ :> k cs k nth k _mul _nothing sym:eval ] map ;

: _poly ( cs:list v:str -- any )
  cs v sym:from-coeffs ;

: _degree ( x:any v:str -- int )
  x v sym:coeffs len 1 - ;

\ Yun's square-free factorisation: a list of { factor multiplicity } with factor of degree at least 1.
: _square-free ( cs:list v:str -- list )
  cs v _poly :> f
  f cs _derivative v _poly v sym:poly-gcd :> g
  f g v sym:poly-divmod drop :> w
  { w g 1 { } }
  [
    :> st
    st first :> a
    st second :> b
    st 2 nth :> i
    a v _degree 0 > [
      a b v sym:poly-gcd :> y
      a y v sym:poly-divmod drop :> z
      z v _degree 0 > [ st 3 nth { z i } append ] [ st 3 nth ] if :> acc
      { y b y v sym:poly-divmod drop i 1 + acc } true
    ] [ st false ] if
  ] loop 3 nth ;

\ ---- Durand-Kerner ----

\ The product of (x - z) for each z, constant first, monic.
: _expand-roots ( zs:list -- list )
  zs { 1.0 } [
    :> z
    :> p
    0 p len 1 + range [
      :> k
      k 0 > [ p k 1 - nth ] [ 0.0 ] if
      k p len < [ z p k nth * - ] when
    ] map
  ] reduce ;

: _dk-sweep ( cs:list zs:list -- list )
  0 zs len range { zs 0.0 } [
    :> i
    :> st
    st first :> cur
    cur i nth :> z
    0 cur len range 1.0 [ :> j :> acc j i = [ acc ] [ acc z cur j nth - * ] if ] reduce :> den
    den abs 0.0 = [ { cur i z 1.0e-6 0.7e-6 _cx + set-nth st second 1.0 max } ] [
      cs z _horner den / :> delta
      { cur i z delta - set-nth st second delta abs z abs 1.0 max / max }
    ] if
  ] reduce ;

: _dk-small? ( cs:list zs:list -- bool )
  zs [ :> z cs z _horner abs cs z _scale 1.0e-15 * <= ] all? ;

: _dk-start ( cs:list -- list )
  cs len 1 - :> n
  0 n range 0.0 [
    :> k
    :> acc
    cs k nth abs :> m
    m 0.0 = [ acc ] [ acc m 1.0 n k - int>num / fpow max ] if
  ] reduce :> radius
  0 n range [
    :> k
    6.283185307179586 k int>num * n int>num / 0.4 + :> th
    radius th cos * radius th sin * _cx
  ] map ;

\ Iterate the monic polynomial cs: stop when the corrections or the backward errors are at rounding level.
: _dk ( cs:list sweeps:int -- list )
  { cs _dk-start 0 false }
  [
    :> st
    st second sweeps < st 2 nth not and [
      cs st first _dk-sweep :> r
      { r first st second 1 + r second 1.0e-15 <= cs r first _dk-small? or } true
    ] [ st false ] if
  ] loop first ;

: _dk-fail ( sweeps:int -- )
  "Durand-Kerner did not converge in " sweeps int>str cat " sweeps" cat fail-range ;

: _check-roots ( cs:list zs:list sweeps:int -- )
  zs [ :> z cs z _horner abs cs z _scale 1.0e-10 * <= ] all? [ ] [ sweeps _dk-fail ] if
  zs _expand-roots :> got
  zs [ abs neg ] map _expand-roots :> bound
  0 cs len range [ :> k got k nth cs k nth - abs bound k nth abs 1.0 max 1.0e-4 * <= ] all?
  [ ] [ sweeps _dk-fail ] if ;

\ A part at rounding level is made exactly zero, when the residual bound still holds.
: _snap ( cs:list z:any -- any )
  z _im :> im
  z _re :> re
  z abs 1.0 max 1.0e-12 * :> eps
  im abs eps <= [ re ] [ re abs eps <= [ 0.0 im _cx ] [ z ] if ] if :> w
  cs w _horner abs cs w _scale 1.0e-10 * <= [ w ] [ z ] if ;

: _by-parts ( zs:list -- list )
  zs [ _im ] sort-by [ _re ] sort-by ;

\ All roots of a numeric coefficient list (constant first, degree at least 1); zeros first taken out exactly.
: _numeric-roots ( cs:list sweeps:int -- list )
  cs [ abs 0.0 = not ] find :> zeros
  cs zeros cs len slice :> rest
  0 zeros range [ drop 0.0 ] map :> out
  rest len 2 < [ out ] [
    rest last :> lead
    rest [ lead / ] map :> monic
    monic sweeps _dk :> zs
    monic zs sweeps _check-roots
    out zs [ monic swap _snap ] map cat
  ] if _by-parts ;

\ The coefficients as numbers, E_TYPE when one holds a letter.
: _num-coeffs ( cs:list -- list )
  cs [ :> c c _constant? [ ] [ "the coefficients must be numbers for a numeric root search" fail-range ] if c _nothing _value ] map ;

\ ---- exact polynomial roots ----

: _degree-cap ( n:int -- )
  n 32 > [ "the degree is over 32" fail-range ] when ;

: _root-branch ( value:any m:int -- record )
  value { } _plain "multiplicity" m put ;

: _unsolved ( f:list v:str m:int -- )
  "this op cannot find an exact form for the factor " f v _poly _str cat " (multiplicity " cat m int>str cat
  "): rational roots, the quadratic formula, two rational quadratics and a substitution y = x^k or y = (x+s)^2 do not solve it; " cat
  "set the option \"Exact or approximate\" (math.mode) to approx, or use solving:roots" cat
  fail-range ;

\ The value of the arithmetic text t with the names of env.
: _calc ( t:str env:record -- any )
  t _p env sym:where _nothing sym:eval ;

\ The square root of a rational that is a square, else false.
: _rat-sqrt ( x:any -- any )
  x rat:num :> n
  n 0 < [ false ] [
    n 2 _iroot :> a
    x rat:den 2 _iroot :> b
    a 0 >= b 0 >= and [ a b rat:ratio _s ] [ false ] if
  ] if ;

: _no? ( x:any -- bool )
  x type "bool" = ;

\ t^4 + p t^2 + r = (t^2 + u t + v)(t^2 - u t + w) with rational u v w, as { u v w }, or { }.
: _split-even ( p:any r:any -- list )
  _nothing "p" p _bind "r" r _bind :> env
  "p^2-4*r" env _calc _rat-sqrt :> d
  d _no? [
    r _rat-sqrt :> root
    root _no? [ { } ] [
      { root root _neg } [ :> v "2*v-p" env "v" v _bind _calc _rat-sqrt :> u u _no? [ { } ] [ { u v v } ] if ] map
      [ len 0 > ] filter :> found
      found len 0 = [ { } ] [ found first ] if
    ] if
  ] [
    env "d" d _bind :> env2
    { 0 "(p-d)/2" env2 _calc "(p+d)/2" env2 _calc }
  ] if ;

\ The value of z^3 + a z^2 + b z + c.
: _cubic-at ( a:int b:int c:int z:int -- int )
  z a + z * b + z * c + ;

\ Halve [lo, hi], where the cubic is monotone and changes sign, down to neighbours or to a root; fl is its value at lo.
: _cubic-halve ( a:int b:int c:int lo:int hi:int fl:int -- list )
  { lo hi { } }
  [
    :> st
    st 0 nth :> m
    st 1 nth :> n
    n m - 1 > st 2 nth len 0 = and [
      m n + 2 div :> mid
      a b c mid _cubic-at :> f
      {
        [ f 0 = ] [ { m n { mid } } ]
        [ f 0 < fl 0 < = ] [ { mid n { } } ]
        [ { m mid { } } ]
      } cond true
    ] [ st false ] if
  ] loop 2 nth ;

\ The integer root in [lo, hi] of that cubic, monotone there, as a list of at most one.
: _cubic-bisect ( a:int b:int c:int lo:int hi:int -- list )
  lo hi > [ { } ] [
    a b c lo _cubic-at :> fl
    a b c hi _cubic-at :> fh
    {
      [ fl 0 = ] [ { lo } ]
      [ fh 0 = ] [ { hi } ]
      [ fl 0 < fh 0 < = ] [ { } ]
      [ a b c lo hi fl _cubic-halve ]
    } cond
  ] if ;

\ The positive integer roots of z^3 + a z^2 + b z + c: between the turning points, where it is monotone, by halving,
\ and near each turning point one by one.
: _cubic-roots ( a:int b:int c:int -- list )
  a abs b abs max c abs max 1 + :> top
  a a * 3 b * - :> d
  d 0 > [ d util:isqrt ] [ 0 ] if :> s
  a neg s - 3 div :> first
  a neg s + 3 div :> second
  { -3 -2 -1 0 1 2 3 } [ :> k first k + ] map
  { -3 -2 -1 0 1 2 3 } [ :> k second k + ] map cat
  [ :> z z 0 > [ a b c z _cubic-at 0 = ] [ false ] if ] filter :> near
  near
  a b c 1 first 3 - _cubic-bisect cat
  a b c first 3 + 1 max second 3 - _cubic-bisect cat
  a b c second 3 + 1 max top _cubic-bisect cat ;

\ The squares u^2 = z of rationals u that are roots of the resolvent cubic. With t = w/l the quartic has integer
\ coefficients, and a factor t^2 + u t + v of it has an integer u l (Gauss).
: _square-roots-of-resolvent ( p:any q:any r:any -- list )
  { p q r } 1 [ rat:den util:lcm ] reduce :> l
  l l * :> l2
  p rat:num l2 * p rat:den div :> pi
  q rat:num l2 * l * q rat:den div :> qi
  r rat:num l2 * l2 * r rat:den div :> ri
  pi 2 * pi pi * 4 ri * - qi qi * neg _cubic-roots
  [ :> z z 2 _iroot 0 >= ] filter [ l2 rat:ratio ] map ;

\ The same with a term q t, q not 0: u^2 is a rational root of the resolvent cubic.
: _split-general ( p:any q:any r:any -- list )
  _nothing "p" p _bind "q" q _bind "r" r _bind :> env
  p q r _square-roots-of-resolvent :> squares
  squares len 0 = [ { } ] [
    squares first :> z
    env "z" z _bind "u" z _rat-sqrt _bind :> env2
    { "u" env2 _calc "(p+z-q/u)/2" env2 _calc "(p+z+q/u)/2" env2 _calc }
  ] if ;

\ The two rational quadratics (coefficient lists, constant first) of a quartic, or { } when it has none.
: _two-quadratics ( cs:list -- list )
  _nothing "l" cs 4 nth _bind "a0" cs 3 nth _bind "b0" cs 2 nth _bind "c0" cs 1 nth _bind "d0" cs 0 nth _bind :> raw
  raw "a" "a0/l" raw _calc _bind "b" "b0/l" raw _calc _bind "c" "c0/l" raw _calc _bind "d" "d0/l" raw _calc _bind :> env
  env "s" "a/4" env _calc _bind :> env2
  "b-6*s^2" env2 _calc :> p
  "c-2*b*s+8*s^3" env2 _calc :> q
  "d-c*s+b*s^2-3*s^4" env2 _calc :> r
  q rat:num 0 = [ p r _split-even ] [ p q r _split-general ] if :> found
  found len 0 = [ { } ] [
    env2 "u" found first _bind "v" found second _bind "w" found 2 nth _bind :> env3
    {
      { "s^2+u*s+v" env3 _calc "2*s+u" env3 _calc 1 }
      { "s^2-u*s+w" env3 _calc "2*s-u" env3 _calc 1 }
    }
  ] if ;

\ The roots of a polynomial in x^k (k >= 2) whose polynomial in y = x^k has degree 1 or 2, or { } when it is not one.
: _power-roots ( cs:list -- list )
  cs len 1 - :> n
  0 cs len range [ :> i cs i nth _s sym:zero? not ] filter 0 [ gcd ] reduce :> g
  g n = [ n ] [ n 2 mod 0 = g n 2 div mod 0 = and [ n 2 div ] [ 1 ] if ] if :> k
  k 2 >= k 12 <= and [
    k n = [ { "-c0/c1" _nothing "c0" cs first _bind "c1" cs last _bind _calc } ]
    [ { cs first cs k nth cs last } _quadratic-values ] if
    [ k _roots-of ] map { } [ cat ] reduce
  ] [ { } ] if ;

\ The roots of a quartic whose coefficients but the constant one are rational and which is a quadratic in (x + s)^2,
\ s = a3/(4 a4), such as (x^2+2*x+3)^2 - d; else { }.
: _shifted-roots ( cs:list -- list )
  cs len 5 = [ cs 1 5 slice [ rat:number? ] all? ] [ false ] if [
    _nothing "a0" cs 0 nth _bind "a1" cs 1 nth _bind "a2" cs 2 nth _bind "a3" cs 3 nth _bind "l" cs 4 nth _bind :> env
    env "s" "a3/(4*l)" env _calc _bind :> env2
    "a1/l-2*(a2/l)*s+8*s^3" env2 _calc :> q
    q _s sym:zero? [
      { "a0/l-(a1/l)*s+(a2/l)*s^2-3*s^4" "a2/l-6*s^2" "1" } [ env2 _calc ] map _quadratic-values
      [ 2 _roots-of [ env2 "y" rot _bind "y-s" swap _calc ] map ] map { } [ cat ] reduce
    ] [ { } ] if
  ] [ { } ] if ;

\ Exact roots of a factor of degree over 2 that has no rational root, or { }.
: _structured-roots ( cs:list -- list )
  cs len 5 = [ cs _two-quadratics ] [ { } ] if :> pairs
  pairs len 0 > [ pairs [ _quadratic-values ] map { } [ cat ] reduce ] [
    cs _power-roots :> powers
    powers len 0 = [ cs _shifted-roots ] [ powers ] if
  ] if ;

\ The branches of the part of a factor that has no rational root and is of degree over 2.
: _hard-branches ( rest:list m:int v:str -- list )
  rest _structured-roots :> exact
  {
    [ exact len 0 > ] [ exact [ m _root-branch ] map ]
    [ math:mode "approx" = ] [ rest _num-coeffs 500 _numeric-roots [ _s m _root-branch _numeric-branch ] map ]
    [ rest v m _unsolved { } ]
  } cond ;

\ The branches of one square-free factor of multiplicity m: rational roots, then the quadratic formula, two rational
\ quadratics or a substitution y = x^k.
: _factor-branches ( factor:any m:int v:str -- list )
  factor v sym:coeffs _rational-roots :> parts
  parts first :> rest
  parts second [ :> root root _s m _root-branch ] map :> found
  {
    [ rest len 2 < ] [ found ]
    [ rest len 3 = ] [ found rest _quadratic-values [ m _root-branch ] map cat ]
    [ found rest m v _hard-branches cat ]
  } cond ;

: _rational-solve ( cs:list v:str -- list )
  cs len 1 - _degree-cap
  cs v _square-free [ :> fm fm first fm second v _factor-branches ] map { } [ cat ] reduce :> all
  all 0 [ "multiplicity" get + ] reduce cs len 1 - = [ ] [ "a root was lost" fail-range ] if
  all ;

\ ---- the unknown is missing from the polynomial ----

\ The two sides differ by d, which does not hold v.
: _constant-result ( d:any l:any r:any v:str -- record )
  d _s sym:zero? [
    "all" { } "" l r _dens [ _p _neq0 _predicate ] map _unique _result
  ] [
    d _constant? [ "the two sides differ by " d _str cat " for every " cat v cat _none ] [
      v " does not occur in the equation: it holds only if " cat d _str cat " = 0" cat fail-range _nothing
    ] if
  ] if ;

\ ---- letters in the lower coefficients ----

\ Exact roots when the leading coefficient is a number and letters stand below it: a quadratic in x^k, or in
\ (x + s)^2; else { }.
: _lettered-roots ( cs:list -- list )
  cs last _constant? [
    cs _power-roots :> p
    p len 0 > [ p ] [ cs _shifted-roots ] if
  ] [ { } ] if ;

\ ---- isolate ----

: _linear-branches ( cs:list -- list )
  cs second :> a
  { cs first _neg a _div a _lead-conds _plain } ;

\ The same equation with a leading coefficient that is not written with a minus sign.
: _upright ( cs:list -- list )
  cs len 0 = [ cs ] [ cs last _str "-" starts-with? [ cs [ _neg ] map ] [ cs ] if ] if ;

\ Whether z is a zero of the text d with v = z, or cannot be told from one by the size of the terms of d.
: _near-zero? ( d:str v:str z:any -- bool )
  [ d _nothing v z _bind _cancels? ] [ drop true ] try ;

\ The denominators of l and r that hold v, each once.
: _poles ( l:any r:any v:str -- list )
  l r _dens [ _p v sym:free-of not ] filter { } [ :> x :> acc acc x contains? [ acc ] [ acc x append ] if ] reduce ;

\ A root that _finish-branch does not check, or one of an equation that holds i or a radical beside v, is held against
\ each denominator without other letters in decimals: one that cannot be told from a zero of it is refused, never listed or dropped.
: _check-poles ( poles:list v:str value:any -- )
  poles [ _names [ v <> ] filter len 0 = ] filter [ :> d d v value _near-zero? [
    v value "it cannot be told from a zero of the denominator " d cat _fail-check
  ] when ] each ;

\ Finish each branch, substituting it back, but for a numeric root, which was checked by the residual bound. Where a
\ denominator holds v a numeric root is checked against it and against the equation as written too.
: _finish-roots ( branches:list l:any r:any v:str -- record )
  branches [ "checked" has-key? ] filter :> numeric
  branches [ "checked" has-key? not ] filter l r v _finish :> res
  l r v _poles :> poles
  poles len 0 > [
    numeric [ "value" get :> z poles v z _check-poles l r v z { } _verify ] each
  ] when
  res "solutions" get numeric cat :> all
  numeric len 0 = [ res ] [ res "status" "solutions" put "solutions" all put ] if ;

\ x^n = -c0/cn when only the first and the last coefficient are not zero.
: _binomial? ( cs:list -- bool )
  cs 1 cs len 1 - slice [ _zero-int? ] all? ;

: _binomial-branches ( cs:list -- list )
  cs len 1 - :> n
  n 12 > [ "the degree is over 12: use solving:roots" fail-range ] when
  cs last :> a
  cs first _neg a _div n _roots-of [ a _lead-conds _plain ] map ;

: _peel-side ( l:any r:any v:str -- list )
  l v sym:free-of [ r _str l v { } { } _peel ] [ l _str r v { } { } _peel ] if ;

\ A polynomial of degree over 2 with decimal coefficients has numeric roots only.
: _decimal-branches ( cs:list v:str -- list )
  cs len 1 - _degree-cap
  math:mode "approx" = [ cs _num-coeffs 500 _numeric-roots [ _s 1 _root-branch _numeric-branch ] map ] [
    "cannot isolate " v cat
    ": a polynomial of degree over 2 with decimal coefficients: set the option \"Exact or approximate\" (math.mode) to approx, or use solving:roots" cat
    fail-range { }
  ] if ;

: _from-coeffs ( cs:list l:any r:any v:str occ:int -- record )
  cs len 2 < [ cs len 0 = [ 0 ] [ cs first ] if l r v _constant-result ] [
    cs _upright :> cs2
    cs len 3 > occ 1 = not and [ cs [ _constant? ] all? not ] [ false ] if [ cs2 _lettered-roots ] [ { } ] if :> lettered
    {
      [ occ 1 = ] [ l r v _peel-side ]
      [ cs len 2 = ] [ cs2 _linear-branches ]
      [ cs len 3 = ] [ cs2 _quadratic-branches ]
      [ cs _binomial? ] [ cs2 _binomial-branches ]
      [ cs [ rat:number? ] all? ] [ cs v _rational-solve ]
      [ cs [ _constant? ] all? ] [ cs v _decimal-branches ]
      [ lettered len 0 > ] [ lettered [ { } _plain ] map ]
      [ "cannot isolate " v cat ": a polynomial of degree over 2 with letters in its coefficients" cat fail-range { } ]
    } cond
    :> found
    found l r v _finish-roots
  ] if ;

\ ---- rational equations: the unknown in denominators ----

\ Whether the text of an exponent is a whole number.
: _whole? ( e:str -- bool )
  [ e str>int drop true ] [ drop false ] try ;

\ Whether t is made of v and of expressions without v by + - * and whole-number powers only.
: _rational-in? ( t:str v:str -- bool )
  t v _free? [ true ] [
    t _terms :> terms
    t "-" starts-with? [ t 1 t len slice _factors ] [ t _factors ] if :> fs
    t _pow-split :> pw
    {
      [ t v = ] [ true ]
      [ terms len 1 > ] [ terms [ v recurse ] all? ]
      [ fs len 1 > ] [ fs [ v recurse ] all? ]
      [ t "-" starts-with? ] [ t 1 t len slice v recurse ]
      [ pw len 2 = ] [ pw second _unwrap _whole? [ pw first v recurse ] [ false ] if ]
      [ t _wrapped? ] [ t _inner v recurse ]
      [ false ]
    } cond
  ] if ;

\ Polynomials in v as coefficient lists, constant first, without trailing zeros.
: _coeff ( c:any -- any )
  c _s sym:expand sym:collect ;

: _nth0 ( p:list k:int -- any )
  k p len < [ p k nth ] [ 0 ] if ;

: _poly-add ( a:list b:list -- list )
  0 a len b len max range [ :> k a k _nth0 b k _nth0 _add _coeff ] map _trim-zeros ;

: _poly-mul ( a:list b:list -- list )
  a len 0 = b len 0 = or [ { } ] [
    a len b len + 2 - :> n
    n _degree-cap
    0 n 1 + range [
      :> k
      0 a len range [ :> i k i - :> j j 0 >= j b len < and [ a i nth b j nth _mul ] [ 0 ] if ] map
      0 [ _add ] reduce _coeff
    ] map _trim-zeros
  ] if ;

: _poly-product ( ps:list -- list )
  ps { 1 } [ _poly-mul ] reduce ;

: _rats? ( p:list -- bool )
  p [ rat:number? ] all? ;

\ The quotient, and the monic gcd, of two polynomials with rational coefficients.
: _poly-quo ( a:list b:list v:str -- list )
  a v _poly b v _poly v sym:poly-divmod drop v _coeffs-of ;

: _poly-common ( a:list b:list v:str -- list )
  a v _poly b v _poly v sym:poly-gcd v _coeffs-of ;

\ A fraction: a numerator and the list of the factors of its denominator.
: _frac ( n:list d:list -- record )
  { { "n" n } { "d" d } } >record ;

: _key ( p:list -- str )
  p [ _str ] map "," join ;

\ The factors of a that b does not have, each as often as a has more of it.
: _without ( a:list b:list -- list )
  b a [
    :> f
    :> acc
    acc [ _key f _key = ] find :> at
    at 0 < [ acc ] [ acc 0 at slice acc at 1 + acc len slice cat ] if
  ] reduce ;

\ The least common denominator of two, of exact numbers: the fraction of the sum.
: _add-exact ( x:record y:record v:str -- record )
  x "d" get _poly-product :> qx
  y "d" get _poly-product :> qy
  qx qy v _poly-common :> g
  qy g v _poly-quo :> mx
  qx g v _poly-quo :> my
  x "n" get mx _poly-mul y "n" get my _poly-mul _poly-add :> n
  qx mx _poly-mul :> q
  q len 1 = [ n [ q first _div _coeff ] map { } _frac ] [ n { q } _frac ] if ;

\ The sum of two fractions over a common denominator: the least one where the factors are of exact numbers, else the
\ product with the factors the two share taken once.
: _frac-add ( x:record y:record v:str -- record )
  x "d" get :> dx
  y "d" get :> dy
  dx dy cat [ _rats? ] all? [ x y v _add-exact ] [
    dy dx _without :> more
    x "n" get more _poly-product _poly-mul y "n" get dx dy _without _poly-product _poly-mul _poly-add
    dx more cat _frac
  ] if ;

: _frac-mul ( x:record y:record -- record )
  x "n" get y "n" get _poly-mul x "d" get y "d" get cat _frac ;

\ 1 over the fraction x of the text t.
: _frac-inverse ( x:record t:str -- record )
  x "n" get :> n
  n len 0 = [ "no value of the unknown gives " t cat " a value other than 0, so it cannot divide" cat fail-range ] when
  x "d" get _poly-product :> top
  n len 1 = [ top [ n first _div _coeff ] map { } _frac ] [ top { n } _frac ] if ;

: _frac-power ( x:record k:int t:str -- record )
  k abs 32 > [ "the degree is over 32" fail-range ] when
  k 0 < [ x t _frac-inverse ] [ x ] if :> base
  0 k abs range { 1 } { } _frac [ drop base _frac-mul ] reduce ;

\ The text t, which _rational-in? accepts, as a fraction of polynomials in v.
: _fraction ( t:str v:str -- record )
  t v _free? [ { t _p _coeff } _trim-zeros { } _frac ] [
    t _terms :> terms
    t "-" starts-with? [ t 1 t len slice _factors ] [ t _factors ] if :> fs
    t _pow-split :> pw
    {
      [ t v = ] [ { 0 1 } { } _frac ]
      [ terms len 1 > ] [ terms { } { } _frac [ v recurse v _frac-add ] reduce ]
      [ fs len 1 > t "-" starts-with? not and ] [ fs { 1 } { } _frac [ v recurse _frac-mul ] reduce ]
      [ t "-" starts-with? ] [ t 1 t len slice v recurse { -1 } { } _frac _frac-mul ]
      [ pw len 2 = ] [ pw first v recurse pw second _unwrap str>int pw first _frac-power ]
      [ t _inner v recurse ]
    } cond
  ] if ;

\ Take out of the numerator p every root that a denominator has: the pair { rest excluded }, where excluded is a list
\ of { denominator common-factor }.
: _strip-poles ( p:list poles:list v:str -- list )
  poles { p { } } [
    :> d
    :> st
    d v _fraction "n" get :> q
    st first q v _poly-common :> g
    g len 2 < [ st ] [
      st first [ :> a a q v _poly-common :> h h len 2 < [ a false ] [ a h v _poly-quo true ] if ] loop :> rest
      { rest st second { d g } append }
    ] if
  ] reduce ;

\ Whether the polynomial p, with letters in it, is 0 at r.
: _zero-at? ( p:list r:any -- bool )
  p rev 0 [ :> c :> acc acc r _mul c _add ] reduce _coeff _s sym:zero? ;

\ The factors with v of a denominator, and the bases of their powers: it is 0 exactly where one of them is.
: _pole-factors ( t:str v:str -- list )
  t _terms len 1 > [ { t } ] [
    t "-" starts-with? [ t 1 t len slice ] [ t ] if :> u
    u _factors :> fs
    u _pow-split :> pw
    {
      [ fs len 1 > ] [ fs [ v recurse ] map { } [ cat ] reduce ]
      [ pw len 2 = ] [ pw first v recurse ]
      [ u _wrapped? ] [ u _inner v recurse ]
      [ u v _free? ] [ { } ]
      [ { u } ]
    } cond
  ] if ;

\ { denominator factor } for each factor of each denominator.
: _pole-pairs ( poles:list v:str -- list )
  poles [ :> d d v _pole-factors [ :> f { d f } ] map ] map { } [ cat ] reduce ;

\ The same as _strip-poles where there are letters, i or a radical, and no gcd: the zero of a denominator of degree 1
\ is divided out of p as often as p is 0 there. Where its leading coefficient is 0 for some letters, so is the
\ condition that the denominator is not 0 at the root.
: _strip-linear ( p:list poles:list v:str -- list )
  poles v _pole-pairs { p { } } [
    :> pair
    :> st
    pair first :> d
    pair second v _fraction "n" get :> q
    q len 2 = [
      q first _neg q second _div _coeff :> r
      st first [ :> a a len 1 > [ a r _zero-at? ] [ false ] if [ a r _deflate [ _coeff ] map true ] [ a false ] if ] loop
      :> rest
      rest len st first len < [ { rest st second { d q } append } ] [ st ] if
    ] [ st ] if
  ] reduce ;

: _excluded-note ( e:list v:str -- str )
  e second :> g
  g len 2 = [ "rejected branch " g first _neg g second _div _tidy _str cat ]
  [ "rejected the roots of " g v _poly _str cat " = 0" cat ] if
  ": the denominator " cat e first cat " is zero" cat ;

: _pole-reason ( e:list -- str )
  "the denominator " e first cat " is zero" cat ;

\ The reasons for what was taken out, each once.
: _pole-reasons ( gone:list -- str )
  gone [ _pole-reason ] map { } [ :> x :> acc acc x contains? [ acc ] [ acc x append ] if ] reduce "; " join ;

\ A root of an equation that was written with decimals is shown as one.
: _decimal-value ( b:record -- record )
  b "value" get :> x
  x _constant? [ b "value" x _s _nothing sym:eval math:>num _s put ] [ b ] if ;

\ 0 as the only root of a numerator a*v^n.
: _zero-root ( n:int l:any r:any v:str -- record )
  { 0 { } _plain "multiplicity" n put } l r v _finish ;

\ A quadratic whose roots are two, not a double one.
: _distinct-pair? ( p:list -- bool )
  p len 3 = [ p second _s p second _mul 4 p first _mul p 2 nth _mul _sub sym:zero? not ] [ false ] if ;

\ _rational-solve on a numerator. solving:roots refuses the equation as typed, so an error that advises it says to give
\ it the polynomial; any other error is raised again as it was.
: _solve-numerator ( p:list v:str -- list )
  [ p v _rational-solve ] [ "message" get ] try :> got
  {
    [ got type "str" = not ] [ got ]
    [ got "solving:roots" split len 1 = ] [ p v _rational-solve ]
    [
      got ", or use solving:roots" split " for decimals (solving:roots takes that factor, but not this equation)" join
      "use solving:roots" split "give solving:roots the numerator " p v _poly _str cat join fail-range { }
    ]
  } cond ;

\ The roots of the numerator p, of degree at least 1, which has none where a denominator is 0.
: _numerator-roots ( p:list l:any r:any v:str decimal:bool -- record )
  p len 1 - :> n
  n _degree-cap
  p _rats? :> exact
  {
    [ decimal exact and p _distinct-pair? and ] [ p [ _s _nothing sym:eval math:>num ] map l r v 2 _from-coeffs ]
    [ n 2 > p _binomial? and p first _s sym:zero? and ] [ n l r v _zero-root ]
    [ n 2 > exact and ] [ p v _solve-numerator l r v _finish-roots ]
    [ p l r v 2 _from-coeffs ]
  } cond ;

\ The numerator has no v left: every candidate was a zero of a denominator, or there never was one.
: _no-root ( c:any gone:list v:str -- record )
  {
    [ gone len 0 > ] [ gone _pole-reasons _none ]
    [ c _constant? ] [ "with the denominators cleared it says " c _str cat " = 0" cat _none ]
    [ v " cancels when the denominators are cleared: it holds only if " cat c _str cat " = 0" cat fail-range { } ]
  } cond ;

\ The result for the numerator p of degree at least 1, with the candidates that were taken out of it named.
: _with-excluded ( p:list gone:list l:any r:any v:str decimal:bool -- record )
  p l r v decimal _numerator-roots :> res
  decimal [ res "solutions" res "solutions" get [ _decimal-value ] map put ] [ res ] if :> shown
  {
    [ gone len 0 = ] [ shown ]
    [ shown "status" get "solutions" = ]
    [ shown "notes" gone [ v _excluded-note ] map shown "notes" get cat put ]
    [ shown "reason" shown "reason" get "; " cat gone first _pole-reason cat put ]
  } cond ;

\ Hold each constant value of the result against the denominators; the result is left as it is.
: _check-constants ( res:record poles:list v:str -- record )
  res "solutions" get [ "value" get :> z z _constant? [ poles v z _check-poles ] when ] each
  res ;

\ Solve l = r, where the unknown stands in denominators, through the numerator of l - r as one fraction.
: _rational-result ( l:any r:any v:str decimal:bool -- record )
  l r _sub _str v _fraction "n" get :> p
  l r v _poles :> poles
  poles [ v _fraction "n" get len 0 = ] filter :> never
  p _rats? poles [ v _fraction "n" get _rats? ] all? and :> exact
  never len 0 = p len 0 > and [ exact [ p poles v _strip-poles ] [ p poles v _strip-linear ] if ] [ { p { } } ] if :> st
  st first :> rest
  {
    [ never len 0 > ] [ "the denominator " never first cat " is zero" cat _none ]
    [ p len 0 = ] [ "all" { } "" l r _dens [ _p _neq0 _predicate ] map _unique _result ]
    [ rest len 2 < ] [ rest first st second v _no-root ]
    [ rest st second l r v decimal _with-excluded exact [ ] [ poles v _check-constants ] if ]
  } cond ;

\ The result for a rational equation in v, or false when the equation is not one with v in a denominator. Decimals are
\ solved as the fractions they write, so that no rounding makes or loses a root.
: _rational ( l:any r:any v:str -- any )
  l r v _poles len 0 > [ l _str v _rational-in? r _str v _rational-in? and ] [ false ] if [
    l _str exact-decimals :> lt
    r _str exact-decimals :> rt
    lt _p rt _p v lt l _str <> rt r _str <> or _rational-result
  ] [ false ] if ;

\ v stands more than once and the difference d of the sides is not a polynomial: undo the operations around it where d
\ has it once, else clear the denominators. What neither does keeps the error of the first.
: _many ( d:any l:any r:any v:str -- record )
  [ d _str 0 v { } { } _peel l r v _finish ] [ drop false ] try :> peeled
  peeled type "bool" = [ l r v _rational ] [ peeled ] if :> found
  found type "bool" = [ d _str 0 v { } { } _peel l r v _finish ] [ found ] if ;

\ Refuse a rational equation in the ops that take polynomials only.
: _polynomials-only ( l:any r:any v:str -- )
  l r v _poles len 0 > [
    v " stands in a denominator, so this is not a polynomial equation: use solving:isolate" cat fail-range
  ] when ;

\ Solve the equation for v.
: isolate ( eq:ext{sym} v:str -- record )
  "Solve the equation for the unknown named v: a record { status solutions reason conditions notes }. status is solutions, none or all. Each solution is { value conditions multiplicity notes }: conditions is a list of sym predicates that must hold, notes name the solutions of periodic functions that are not listed. A rational equation is solved through the numerator of its one fraction, without the roots where a denominator is zero. A form that cannot be inverted is E_RANGE." doc
  "Solving" category
  v _unknown :> x
  eq _sides :> r :> l
  l _str "=" cat r _str cat x _occurrences :> occ
  occ 0 = [ l r _sub sym:collect l r x _constant-result ] [
    [ l r x _poly-of ] [ drop false ] try :> cs
    cs type "list" = [ cs l r x occ _from-coeffs ] [
      occ 1 = l x sym:free-of r x sym:free-of or and [ l r x _peel-side l r x _finish ] [
        l r _sub sym:collect :> d
        d x sym:free-of [ d l r x _constant-result ] [ d l r x _many ] if
      ] if
    ] if
  ] if ;

META: isolate
  helper ;
;

\ The roots of an equation of degree exactly 2 in v.
: quadratic ( eq:ext{sym} v:str -- record )
  "The roots of an equation of degree exactly 2 in v, in the record shape of isolate; another degree is E_RANGE." doc
  "Solving" category
  v _unknown :> x
  eq _sides :> r :> l
  l r x _polynomials-only
  l r x _poly-of :> cs
  cs len 3 = [ ] [ "not a quadratic in " x cat fail-range ] if
  cs _upright _quadratic-branches :> found
  found l r x _finish-roots ;

META: quadratic
  helper ;
;

\ ---- polynomial ----

\ All roots of a polynomial with exact rational coefficients, exactly, with multiplicities.
: polynomial ( eq:ext{sym} v:str -- record )
  "The exact roots, with multiplicities, of a polynomial with integer or fraction coefficients, in the record shape of isolate. A factor this word cannot solve exactly is E_RANGE (decimals with the option \"Exact or approximate\" (math.mode) set to approx)." doc
  "Solving" category
  v _unknown :> x
  eq _sides :> r :> l
  l r x _polynomials-only
  l r x _poly-of :> cs
  cs len 2 < [ cs len 0 = [ 0 ] [ cs first ] if l r x _constant-result ] [
    cs [ rat:number? ] all? [ cs x _rational-solve l r x _finish-roots ] [
      math:mode "approx" = [
        cs _num-coeffs 500 _numeric-roots [ _s 1 _root-branch ] map "solutions" swap "" { } _result
      ] [
        "the coefficients must be exact integers or fractions; use solving:roots for numeric roots, or solving:isolate for letters" fail-range
        _nothing
      ] if
    ] if
  ] if ;

META: polynomial
  helper ;
;

\ ---- numeric ----

\ All complex roots of a polynomial, numerically.
: roots ( eq:ext{sym} v:str sweeps:int -- record )
  "All complex roots of a polynomial with number coefficients by Durand-Kerner, at most sweeps iterations, in the record shape of isolate; no convergence is E_RANGE." doc
  "Solving" category
  v _unknown :> x
  eq _sides :> r :> l
  l r x _polynomials-only
  l r x _poly-of :> cs
  cs len 2 < [ cs len 0 = [ 0 ] [ cs first ] if l r x _constant-result ] [
    cs len 1 - _degree-cap
    cs _num-coeffs sweeps _numeric-roots [ { } _plain ] map "solutions" swap "" { } _result
  ] if ;

META: roots
  helper ;
;

\ f at the number t, which has to be real.
: _at ( f:any v:str t:num -- num )
  f _nothing v t _bind _value :> z
  z _constant? [ ] [ "the equation has letters besides the unknown" fail-range ] if
  z _im 0.0 = [ z _re ] [ "the equation has no real value at " v cat " = " cat t value:to-text cat fail-range 0.0 ] if ;

: _real ( x:any what:str -- num )
  x _constant? [ ] [ what " must be a number" cat fail-range ] if
  x _nothing _value :> z
  z _im 0.0 = [ z _re ] [ what " must be a real number" cat fail-range 0.0 ] if ;

\ One step of safeguarded Newton on the state { a b fa x dxold steps done }, with a < b and f(a), f(b) of opposite sign.
: _root-step ( f:any v:str st:list -- list )
  st first :> a
  st second :> b
  st 2 nth :> fa
  st 3 nth :> x
  st 4 nth :> old
  st 5 nth 1 + :> count
  f v x _at :> fx
  fx 0.0 = [ { a b fa x 0.0 count true } ] [
    fx 0.0 < fa 0.0 < = :> left
    left [ x ] [ a ] if :> a2
    left [ b ] [ x ] if :> b2
    left [ fx ] [ fa ] if :> fa2
    x abs 1.0 max :> size
    size 1.0e-7 * :> h
    [ f v x h + _at f v x h - _at - h 2.0 * / ] [ drop 0.0 ] try :> slope
    slope 0.0 = [ a2 ] [ x fx slope / - ] if :> guess
    slope 0.0 = guess a2 <= or guess b2 >= or fx abs 2.0 * old slope * abs > or
    [ a2 b2 + 2.0 / ] [ guess ] if :> next
    next x - :> dx
    dx abs size 4.0e-16 * <= b2 a2 - size 4.0e-16 * <= or :> done
    { a2 b2 fa2 done [ x ] [ next ] if dx count done }
  ] if ;

: _bracket-search ( f:any v:str lo:num hi:num flo:num steps:int -- num )
  { lo hi flo lo hi + 2.0 / hi lo - 0 false }
  [
    :> st
    st 5 nth steps < st 6 nth not and [ f v st _root-step true ] [ st false ] if
  ] loop :> end
  end 6 nth [ end 3 nth ] [ "the root search did not converge in " steps int>str cat " steps" cat fail-range 0.0 ] if ;

\ One real root of the equation in [lo, hi], where the two sides' difference changes sign.
: root ( eq:ext{sym} v:str lo:any hi:any steps:int -- any )
  "One real root of the equation between lo and hi, where the difference of the sides changes sign, as a num, by safeguarded Newton with bisection in at most steps steps." doc
  "Solving" category
  v _unknown :> x
  eq _sides :> r :> l
  l r _sub :> f
  f _str _names x contains? [ ] [ x " does not occur in the equation" cat fail-range ] if
  lo "the lower end" _real :> a
  hi "the upper end" _real :> b
  a b < [ ] [ "the lower end must be below the upper end" fail-range ] if
  f x a _at :> fa
  f x b _at :> fb
  {
    [ fa 0.0 = ] [ a ]
    [ fb 0.0 = ] [ b ]
    [ fa 0.0 < fb 0.0 < = ] [ "no sign change between the ends of the bracket, so no root is bracketed" fail-range 0.0 ]
    [ f x a b fa steps _bracket-search ]
  } cond :> found
  f x found _at abs fa abs fb abs min 1.0e-6 * <= [ found ] [
    "the sides do not meet at " found value:to-text cat ": the sign changes across a pole or a jump, not a root" cat
    fail-range 0.0
  ] if ;

META: root
  helper ;
;

\ ---- linear systems ----

: _not-linear ( -- )
  "not a linear system with number coefficients" fail-range ;

: _coefficient ( d:any v:str -- any )
  [ d v sym:coeffs [ sym:collect ] map _trim-zeros ] [ drop false ] try :> cs
  cs type "list" = [ ] [ _not-linear ] if
  cs len 2 > [ _not-linear ] when
  cs len 2 = [ cs second _s _nothing sym:eval ] [ 0 ] if :> c
  c _constant? [ ] [ _not-linear ] if
  c math:exact? [ ] [ "decimal coefficients are not accepted in a system: write a fraction such as 1/10" fail-range ] if
  c ;

: _row ( eq:ext{sym} vars:list -- list )
  eq _sides :> r :> l
  l r _sub :> d
  vars [ d swap _coefficient ] map :> row
  vars _nothing [ 0 _bind ] reduce :> zeros
  d zeros sym:where _nothing sym:eval :> k
  k _constant? [ ] [ _not-linear ] if
  k math:exact? [ ] [ "decimal numbers are not accepted in a system: write a fraction such as 1/10" fail-range ] if
  row k _neg append ;

: _solve-matrix ( rows:list n:int -- record )
  rows len n < [ rows 0 n rows len - range [ drop 0 n 1 + range [ drop 0 ] map ] map cat ] [ rows ] if :> full
  full [ 0 n slice ] map matrix:from-list :> a
  full [ n nth ] map matrix:from-list :> b
  [ "unique" a b matrix:solve matrix:to-list { } >record "x" rot put "status" rot put ]
  [
    "detail" get "reason" get :> why
    why {
      "singular" [ { { "status" "many" } } >record ]
      "inconsistent" [ { { "status" "none" } } >record ]
      [ "the system could not be solved: " why cat fail-range _nothing ]
    } case
  ] try ;

: _check-row ( l:any r:any env:record -- )
  l _s env sym:where r _s env sym:where _sub sym:zero?
  [ ] [ "a solution of the system failed the check by substitution" fail-range ] if ;

\ Solve the equations eqs (each a sym) for the names vars (all the names used when vars is empty).
\ The record has status unique (with names and values), many (infinitely many solutions) or none.
: linear ( eqs:list vars:list -- record )
  "Solve the linear equations eqs (a list of sym) for the names vars (all names used when empty): a record with status unique (and names and values), many or none." doc
  "Solving" category
  eqs len 0 = [ "no equations" fail-range ] when
  eqs len 32 > [ "over 32 equations" fail-range ] when
  eqs [ _str _names ] map { } [ cat ] reduce { } [ :> x :> acc acc x contains? [ acc ] [ acc x append ] if ] reduce :> used
  vars len 0 = [ used sort ] [ vars [ _unknown ] map ] if :> names
  used [ names swap contains? ] all? [ ] [ "the equations use a name that is not among the unknowns" fail-range ] if
  names len 0 = [ "there is no unknown in the equations" fail-range ] when
  names len 16 > [ "over 16 unknowns" fail-range ] when
  eqs [ names _row ] map names len _solve-matrix :> res
  res "status" get "unique" = [
    res "x" get :> values
    0 names len range _nothing [ :> i :> env env names i nth values i nth _bind ] reduce :> env
    eqs [ :> eq eq _sides :> r :> l l r env _check-row ] each
    res "names" names put "values" values put
  ] [ res ] if ;

META: linear
  helper ;
;
