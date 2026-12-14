\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ gf: arithmetic in the Galois field GF(2^m) for m from 2 to 8, and polynomials over it, for the Reed-Solomon and BCH codes
\ (reedsolomon, bch). This vocabulary is internal (the manifest marks it `internal`): its words are callable from the other
\ vocabularies of the pack (gf:name) but never listed in the catalogue. A field is made at run time from a primitive
\ polynomial by `field`, which gives a record of the log and exp tables; every other word takes that record last. Elements
\ are the integers 0 to 2^m - 1 (the bits are the coefficients of the polynomial basis), the primitive element alpha is 2.
\ The polynomials are lists of elements, the coefficient of the highest power first, as they are written (x^2 + x + 3 is
\ { 1 1 3 }); `locator` is the exception, it works on lists with the lowest power first, as its documentation says. It has no
\ see-also: a link between vocabularies is a dependency. A field of 2^16 elements would cost some 800000 steps to build, so
\ m stops at 8.
IN: gf

\ The field with the primitive polynomial given as an integer (x^8 + x^4 + x^3 + x^2 + 1 is 285, 0x11d): a record with m,
\ q (the element count), poly, exp (the powers of alpha, twice around, so that a sum of two logarithms needs no reduction)
\ and log (the logarithm of each element; 0 for the element 0, which has none).
: field ( poly:int[7..511] -- record )
  "The field GF(2^m) of a primitive polynomial of degree m from 2 to 8, given as an integer. A record with m, q (2^m), poly, exp (alpha^i for i below 2(q-1)) and log (the discrete logarithm of each element, with 0 for the element 0). A polynomial that is not primitive (the powers of x do not run through all the nonzero elements) is E_RANGE." doc
  poly 2 int>str-radix len 1 - :> m
  1 m shl :> q
  q 1 - :> n
  1 n range { 1 } [ drop dup last 2 * dup q >= [ poly bxor ] when append ] reduce :> ex
  ex sort 1 q range = not [ "the polynomial is not primitive" fail-range ] when
  0 q range [ :> v v 0 = [ 0 ] [ ex v index-of ] if ] map :> lg
  { { "m" m } { "q" q } { "poly" poly } { "exp" ex ex cat } { "log" lg } } >record ;

: mul ( a:int b:int f:record -- int )
  "The product of two elements." doc
  f "log" get :> lg
  a 0 = b 0 = or [ 0 ] [ f "exp" get lg a nth lg b nth + nth ] if ;

: div ( a:int b:int f:record -- int )
  "The quotient of two elements; a zero divisor is E_RANGE." doc
  b 0 = [ "division by zero in the field" fail-range ] when
  f "log" get :> lg
  a 0 = [ 0 ] [ f "exp" get lg a nth lg b nth - f "q" get 1 - + nth ] if ;

: inv ( a:int f:record -- int )
  "The inverse of a nonzero element; 0 is E_RANGE." doc
  1 a f div ;

: alpha-pow ( e:int f:record -- int )
  "alpha to the power e, for any integer e (the exponent is taken modulo q - 1)." doc
  f "exp" get e f "q" get 1 - mod nth ;

: poly-trim ( p:list -- list )
  "The polynomial without its leading zero coefficients; { 0 } for the zero polynomial." doc
  p [ 0 = ] count-leading :> z
  z p len = [ { 0 } ] [ p z p len slice ] if ;

: poly-eval ( p:list x:int f:record -- int )
  "The value of the polynomial at x, by Horner's rule." doc
  f "log" get :> lg
  f "exp" get :> ex
  x 0 = [
    p len 0 = [ 0 ] [ p last ] if
  ] [
    lg x nth :> lx
    p 0 [ :> c :> acc acc 0 = [ c ] [ ex lg acc nth lx + nth c bxor ] if ] reduce
  ] if ;

: poly-add ( a:list b:list -- list )
  "The sum of two polynomials (coefficient by coefficient XOR, lined up at the lowest power); the length is that of the longer." doc
  a len b len max :> n
  a len n swap - 0 swap range [ drop 0 ] map a cat :> pa
  n b len - 0 swap range [ drop 0 ] map b cat :> pb
  pa pb zip [ :> p p 0 nth p 1 nth bxor ] map ;

: poly-scale ( p:list c:int f:record -- list )
  "The polynomial with every coefficient multiplied by c." doc
  p [ c f mul ] map ;

: poly-mul ( a:list b:list f:record -- list )
  "The product of two polynomials; the length is len(a) + len(b) - 1." doc
  a len :> la
  b len :> lb
  0 la lb + 1 - range [
    :> k
    0 la range 0 [ :> i :> acc k i - :> j j 0 >= j lb < and [ acc a i nth b j nth f mul bxor ] [ acc ] if ] reduce
  ] map ;

: poly-divmod ( a:list b:list f:record -- list list )
  "The quotient and the remainder of a divided by b (the leading coefficient of b must not be 0, and b must have degree 1 or more). The remainder is len(b) - 1 coefficients long, with leading zeros kept; the quotient is { 0 } when a is shorter than b." doc
  b len 1 - :> m
  m 1 < b 0 nth 0 = or [ "the divisor must have a nonzero leading coefficient and degree 1 or more" fail-range ] when
  b 0 nth :> lead
  b 1 b len slice :> tail
  a len m < [
    { 0 } m a len - 0 swap range [ drop 0 ] map a cat
  ] [
    a m a len slice { a 0 m slice { } } [
      :> d :> st
      st 0 nth :> r
      r 0 nth lead f div :> t
      r 1 m slice d append tail t f poly-scale poly-add :> nr
      { nr st 1 nth t append }
    ] reduce :> st
    st 1 nth len 0 = [ { 0 } ] [ st 1 nth ] if
    st 0 nth
  ] if ;

\ ---- the error locator ----

\ The sum over j of lam[j] times s[r - j]: the discrepancy of step r (both lists lowest power first).
: _discrepancy ( lam:list s:list r:int f:record -- int )
  lam len r 1 + min :> k
  0 k range [ :> j lam j nth s r j - nth f mul ] map 0 [ bxor ] reduce ;

\ The sum of two lowest-power-first polynomials, the shorter padded at the high end.
: _add-low ( a:list b:list -- list )
  a len b len max :> n
  0 n range [ :> i i a len < [ a i nth ] [ 0 ] if i b len < [ b i nth ] [ 0 ] if bxor ] map ;

: locator ( s:list nsym:int gam:list f:record -- list )
  "The error locator of the syndromes s (lowest power first, s[i] the syndrome of the i-th root; nsym of them) by the Berlekamp-Massey algorithm, started from the erasure locator gam (lowest power first, { 1 } for none). The result is lowest power first with no trailing zeros; its length minus one is the number of errors and erasures taken together, which the caller must check against nsym, and its roots against the positions." doc
  gam len 1 - :> er
  er nsym range { gam gam er } [
    :> r :> st
    st 0 nth :> lam
    st 1 nth :> b
    st 2 nth :> l
    lam s r f _discrepancy :> d
    { 0 } b cat :> xb
    {
      [ d 0 = ] [ { lam xb l } ]
      [ 2 l * r er + <= ] [
        { lam xb d f poly-scale _add-low lam d f inv f poly-scale r 1 + l - er + }
      ]
      [ { lam xb d f poly-scale _add-low xb l } ]
    } cond
  ] reduce 0 nth :> lam
  lam rev [ 0 = ] count-leading :> z
  lam 0 lam len z - slice ;
