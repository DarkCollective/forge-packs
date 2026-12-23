\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ fieldpoly: polynomials over GF(p) and the elements of GF(p^n). A polynomial is the list of its coefficients, the
\ constant term first, each from 0 to p - 1, with no zeros at the high end: the zero polynomial is the empty list. The
\ prime p is the last argument of every word. An element of GF(p^n) is a polynomial of degree below n, and the field is
\ given by its reducing polynomial f. Internal.
IN: fieldpoly

USING: fieldnum ;

: deg ( a:list -- int )
  "The degree; -1 for the zero polynomial." doc
  "Finite fields" category
  a len 1 - ;

: _zeros-at-top ( a:list -- int )
  a rev [ 0 = ] count-leading ;

: trim ( a:list -- list )
  "The list without the zeros at its high end." doc
  "Finite fields" category
  a 0 a len a _zeros-at-top - slice ;

: from-ints ( cs:list p:int -- list )
  "The polynomial of the integer coefficients cs, the constant term first, reduced mod p." doc
  "Finite fields" category
  cs [ p mod ] map trim ;

: _at ( a:list i:int -- int )
  i a len < [ a i nth ] [ 0 ] if ;

: add ( a:list b:list p:int -- list )
  "a + b." doc
  "Finite fields" category
  0 a len b len max range [ :> i a i _at b i _at + p mod ] map trim ;

: sub ( a:list b:list p:int -- list )
  "a - b." doc
  "Finite fields" category
  0 a len b len max range [ :> i a i _at b i _at - p mod ] map trim ;

: scale ( a:list c:int p:int -- list )
  "Every coefficient times c." doc
  "Finite fields" category
  a [ c * p mod ] map trim ;

: _term ( a:list b:list k:int -- int )
  0 k b len 1 - - max k 1 + a len min range 0 [ :> i a i nth b k i - nth * + ] reduce ;

: mul ( a:list b:list p:int -- list )
  "a times b." doc
  "Finite fields" category
  a len 0 = b len 0 = or
  [ { } ] [ 0 a len b len + 1 - range [ :> k a b k _term p mod ] map ] if ;

\ One step of the long division of r by b: emit the quotient coefficient and return the shorter remainder.
: _reduce-top ( r:list b:list inv:int p:int -- list )
  r last inv * p mod :> c
  c emit
  r len b len - :> low
  c 0 = [ r 0 r len 1 - slice ] [
    r 0 low slice r low r len 1 - slice b zip [ :> q q 0 nth c q 1 nth * - p mod ] map cat
  ] if ;

: _division ( a:list b:list p:int -- list )
  b len 0 = [ "division by the zero polynomial" fail-range ] when
  b last p invmod :> inv
  a [ dup len b len >= ] [ b inv p _reduce-top ] while ;

\ The quotient coefficients, highest first, and then the remainder as the last element.
: _long ( a:list b:list p:int -- list )
  [ a b p _division trim emit ] collect ;

: divmod ( a:list b:list p:int -- list list )
  "The quotient and the remainder of a divided by b; a zero b is E_RANGE." doc
  "Finite fields" category
  a b p _long :> r
  r 0 r len 1 - slice rev trim r last ;

: rem ( a:list b:list p:int -- list )
  "The remainder of a divided by b." doc
  "Finite fields" category
  a b p _long last ;

: monic ( a:list p:int -- list )
  "The polynomial divided by its leading coefficient; zero stays zero." doc
  "Finite fields" category
  a len 0 = [ a ] [ a a last p invmod p scale ] if ;

: gcd-poly ( a:list b:list p:int -- list )
  "The monic greatest common divisor; zero when both are zero." doc
  "Finite fields" category
  { a b } [ dup 1 nth len 0 > ] [ :> s { s 1 nth s 0 nth s 1 nth p rem } ] while
  0 nth p monic ;

: mulmod ( a:list b:list f:list p:int -- list )
  "a times b, reduced by f." doc
  "Finite fields" category
  a b p mul f p rem ;

\ Square and multiply from the highest bit of e.
: _pow-bit ( r:list bit:int base:list f:list p:int -- list )
  r r f p mulmod :> sq
  bit 49 = [ sq base f p mulmod ] [ sq ] if ;

: pow-mod ( a:list e:int f:list p:int -- list )
  "a to the power e, 0 or more, reduced by f." doc
  "Finite fields" category
  a f p rem :> base
  e 2 int>str-radix str>codes { 1 } f p rem [ base f p _pow-bit ] reduce ;

\ The extended Euclidean algorithm on { r0 r1 t0 t1 }, keeping t_i a = r_i modulo f.
: _inverse-step ( s:list p:int -- list )
  s 0 nth s 1 nth p divmod :> r :> q
  { s 1 nth r s 3 nth s 2 nth q s 3 nth p mul p sub } ;

: inverse ( a:list f:list p:int -- list )
  "The inverse of a modulo the irreducible polynomial f; the zero element is E_RANGE." doc
  "Finite fields" category
  a len 0 = [ "0 has no inverse" fail-range ] when
  { f a { } { 1 } } [ dup 1 nth len 0 > ] [ p _inverse-step ] while :> s
  s 0 nth len 1 <> [ "the element has no inverse" fail-range ] when
  s 2 nth s 0 nth 0 nth p invmod p scale ;

: _x ( -- list )
  { 0 1 } ;

\ Rabin's test needs gcd (x^(p^k) - x, f) = 1 for k = n / q, q a prime divisor of n. The same holds for every k
\ below n, so the small k are tried too: that turns away most reducible polynomials early (Ben-Or).
: _check? ( k:int n:int qs:list -- bool )
  k n < k 4 <= and qs [ n swap div k = ] any? or ;

: _coprime? ( h:list f:list p:int -- bool )
  h _x f p rem p sub f p gcd-poly { 1 } = ;

\ Raising to the power p is linear over GF(p): h^p = h(x^p). So x^p mod f is raised once, its powers are kept as the
\ rows of the map, and each further x^(p^k) is a sum of rows, far cheaper than another power.
: _rows ( xp:list n:int f:list p:int -- list )
  0 n 1 - range { { 1 } } [ drop dup last xp f p mulmod append ] reduce ;

: _combine ( h:list rows:list p:int -- list )
  0 h len range { } [ :> i :> acc h i nth 0 = [ acc ] [ acc rows i nth h i nth p scale p add ] if ] reduce ;

: _frobenius ( h:list k:int rows:list f:list n:int qs:list p:int -- list bool )
  h rows p _combine :> y
  k n qs _check? [ y f p _coprime? ] [ true ] if :> fine
  y fine ;

\ From x^p, the first Frobenius power, up to x^(p^n), which is x again for an irreducible f.
: _rabin ( xp:list f:list n:int qs:list p:int -- bool )
  xp n f p _rows :> rows
  { xp 2 true } [ dup 2 nth over 1 nth n <= and ] [
    :> s
    s 0 nth s 1 nth rows f n qs p _frobenius :> ok :> y
    { y s 1 nth 1 + ok }
  ] while :> end
  end 2 nth [ end 0 nth _x f p rem = ] [ false ] if ;

: irreducible? ( f:list p:int -- bool )
  "Rabin's test: whether the polynomial f, of degree 1 or more, is irreducible over GF(p)." doc
  "Finite fields" category
  f deg :> n
  n 1 < [ "irreducibility is defined for degree 1 or more" fail-range ] when
  n 1 = [ true ] [
    _x p f p pow-mod :> xp
    xp f p _coprime? [ xp f n n factors p _rabin ] [ false ] if
  ] if ;

\ ---- the default reducing polynomial ----

: _digits ( k:int p:int n:int -- list )
  0 n range [ :> i k p i pow div p mod ] map ;

: _candidate ( k:int p:int n:int -- list )
  k p n _digits 1 append ;

\ Whether some x^n - c is irreducible over GF(p). When none is, the search can start after the p binomials.
: _binomials? ( p:int n:int -- bool )
  n factors [ p 1 - swap mod 0 = ] all?
  n 4 mod 0 <> p 4 mod 1 = or and ;

: _value-at ( high:list x:int p:int -- int )
  high 0 [ :> c :> acc acc x * c + p mod ] reduce ;

\ For a small p, whether f has a root: trying every x is far cheaper than Rabin's test and turns away most candidates.
: _root? ( f:list p:int -- bool )
  p 256 > [ false ] [
    f rev :> high
    0 p range [ :> x high x p _value-at 0 = ] any?
  ] if ;

: _fits? ( f:list p:int -- bool )
  f p _root? [ false ] [ f p irreducible? ] if ;

: _search ( k:int p:int n:int left:int -- list )
  left 0 = [ "no default reducing polynomial found: give one" fail-range ] when
  k p n _candidate :> f
  k p mod 0 <> [ f p _fits? ] [ false ] if
  [ f ] [ k 1 + p n left 1 - recurse ] if ;

: default-modulus ( p:int n:int -- list )
  "The reducing polynomial chosen for GF(p^n), n of 2 or more: the monic irreducible x^n + c(x) whose c, read as a number in base p, is the smallest. For p = 2 and n = 8 it is x^8 + x^4 + x^3 + x + 1, the polynomial of AES." doc
  "Finite fields" category
  p n _binomials? [ 0 ] [ p ] if p n 2000 _search ;

\ ---- text ----

: _term-text ( c:int i:int var:str -- str )
  i 0 = [ c int>str ] [
    c 1 = [ "" ] [ c int>str ] if var cat
    i 1 = [ ] [ "^" cat i int>str cat ] if
  ] if ;

: show ( a:list -- str )
  "The polynomial written in x, highest power first, such as x^2 + 2x + 1; zero is 0." doc
  "Finite fields" category
  a len 0 = [ "0" ] [
    [ 0 a len range rev [ :> i a i nth 0 <> [ a i nth i "x" _term-text emit ] when ] each ] collect " + " join
  ] if ;
