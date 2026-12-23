\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ ntmod: arithmetic functions from a factorisation, congruences, linear Diophantine equations, multiplicative order,
\ primitive roots, the Jacobi symbol and square roots modulo a prime. Internal.
IN: ntmod

\ ---- from the powers { { p e } ... } ----

: totient ( pw:list -- int )
  "Euler's phi from the powers of a number." doc
  "Number theory" category
  pw 1 [ :> pe pe 0 nth :> p p pe 1 nth 1 - pow p 1 - * * ] reduce ;

: _lcm ( a:int b:int -- int )
  a a b gcd div b * ;

: _lambda-of ( pe:list -- int )
  pe 0 nth :> p
  pe 1 nth :> e
  p 2 = e 3 >= and [ 2 e 2 - pow ] [ p e 1 - pow p 1 - * ] if ;

: carmichael ( pw:list -- int )
  "Carmichael's lambda from the powers of a number." doc
  "Number theory" category
  pw 1 [ _lambda-of _lcm ] reduce ;

: mobius ( pw:list -- int )
  "The Moebius function from the powers of a number." doc
  "Number theory" category
  pw [ 1 nth 1 > ] filter len 0 > [ 0 ] [ pw len 2 mod 0 = [ 1 ] [ -1 ] if ] if ;

: divisor-count ( pw:list -- int )
  "The number of divisors from the powers of a number." doc
  "Number theory" category
  pw 1 [ 1 nth 1 + * ] reduce ;

: divisor-sum ( pw:list -- int )
  "The sum of the divisors from the powers of a number." doc
  "Number theory" category
  pw 1 [ :> pe pe 0 nth :> p p pe 1 nth 1 + pow 1 - p 1 - div * ] reduce ;

: _times-prime ( ds:list pe:list -- list )
  pe 0 nth :> p
  ds pe 1 nth [ :> acc acc acc acc len ds len - acc len slice [ p * ] map cat ] times ;

\ Every divisor, ascending.
: divisors ( pw:list -- list )
  "Every divisor, ascending, from the powers of a number." doc
  "Number theory" category
  pw { 1 } [ _times-prime ] reduce sort ;

\ ---- congruences ----

\ { r m } of x = r (mod m), joined with x = a (mod b).
: _combine ( acc:list pair:list -- list )
  acc 0 nth :> r
  acc 1 nth :> m
  pair 0 nth :> a
  pair 1 nth :> b
  m b gcd :> g
  a r - g mod 0 <>
  [ "no solution: x = " r int>str cat " (mod " cat m int>str cat ") and x = " cat a int>str cat
    " (mod " cat b int>str cat ") disagree modulo " cat g int>str cat fail-range ] when
  b g div :> bg
  a r - g div m g div bg invmod * bg mod :> k
  m bg * :> mm
  mm 10 1000 pow > [ "the combined modulus has more than 1000 digits, the limit" fail-range ] when
  { r m k * + mm mod mm } ;

\ The x = r (mod m) that solves every congruence { a b }: { r m }.
: solve-crt ( pairs:list -- list )
  "The { r m } that solves every congruence { a b }." doc
  "Number theory" category
  pairs { 0 1 } [ _combine ] reduce ;

\ ---- linear Diophantine equations ----

\ The state { r0 r1 x0 x1 } of the extended Euclidean algorithm.
: _euclid-step ( st:list -- list )
  st 0 nth st 1 nth div :> q
  { st 1 nth st 0 nth q st 1 nth * - st 3 nth st 2 nth q st 3 nth * - } ;

\ x with a x = gcd(a, m) (mod m), m above 0.
: _coefficient ( a:int m:int -- int )
  { a m mod m 1 0 } [ dup 1 nth 0 <> ] [ _euclid-step ] while 2 nth ;

: _no-integer-solutions ( g:int c:int -- )
  "no integer solutions: gcd(a, b) = " g int>str cat " does not divide " cat c int>str cat fail-range ;

: _xy ( x:str y:str -- str )
  "x = " x cat "\ny = " cat y cat ;

: _general ( a:int b:int c:int -- str )
  b abs :> step
  a b gcd :> g
  a g div :> ar
  b g div abs :> m
  c g div ar step g div _coefficient * m mod :> x0
  c a x0 * - b div :> y0
  x0 m ntio:linear-text y0 b 0 < [ ar ] [ ar neg ] if ntio:linear-text _xy ;

: diophantine ( a:int b:int c:int -- str )
  "The text of the general solution of a x + b y = c." doc
  "Number theory" category
  a b gcd :> g
  {
    [ g 0 = c 0 = and ] [ "every pair of integers x, y is a solution" ]
    [ g 0 = ] [ "no integer solutions: 0 x + 0 y cannot equal " c int>str cat fail-range "" ]
    [ c g mod 0 <> ] [ g c _no-integer-solutions "" ]
    [ b 0 = ] [ c a div int>str "t" _xy ]
    [ a b c _general ]
  } cond ;

\ ---- order and primitive roots ----

: _require-unit ( a:int m:int -- )
  a m gcd 1 <>
  [ "the number and the modulus share a factor, so no power of the number is 1 modulo the modulus" fail-range ] when ;

: _strip-order ( k:int pe:list a:int m:int -- int )
  pe 0 nth :> p
  k [ dup p mod 0 = [ a over p div m powmod 1 m mod = ] [ false ] if ] [ p div ] while ;

: order ( a:int m:int -- int )
  "The multiplicative order of a modulo m." doc
  "Number theory" category
  a m _require-unit
  m ntprime:powers carmichael :> l
  l ntprime:powers l [ a m _strip-order ] reduce ;

\ Whether there is a primitive root modulo m: m is 1, 2, 4, p^k or 2 p^k with p an odd prime.
: _cyclic? ( m:int pw:list -- bool )
  {
    [ m 4 <= ] [ true ]
    [ pw len 1 = ] [ pw 0 nth 0 nth 2 <> ]
    [ pw len 2 = ] [ pw 0 nth 0 nth 2 = pw 0 nth 1 nth 1 = and ]
    [ false ]
  } cond ;

: _generator? ( g:int m:int phi:int qs:list -- bool )
  g m gcd 1 = [ qs [ :> q g phi q 0 nth div m powmod 1 = ] find 0 < ] [ false ] if ;

: _smallest-generator ( m:int pw:list -- int )
  pw totient :> phi
  phi ntprime:powers :> qs
  2 [ dup m phi qs _generator? not ]
  [ 1 + dup 100000 > [ "no primitive root found within the limit" fail-range ] when ] while ;

: primitive-root ( m:int -- int )
  "The smallest primitive root modulo m." doc
  "Number theory" category
  m ntprime:powers :> pw
  m pw _cyclic? not
  [ "there is no primitive root: the modulus is not 1, 2, 4, p^k or 2 p^k for an odd prime p" fail-range ] when
  {
    [ m 1 = ] [ 0 ]
    [ m 2 = ] [ 1 ]
    [ m pw _smallest-generator ]
  } cond ;

\ ---- Jacobi symbol and square roots ----

\ The twos are taken out of a: ( a sign ).
: _twos ( a:int sign:int n:int -- int int )
  n 8 mod :> r
  r 3 = r 5 = or :> flips
  a sign [ over 2 mod 0 = ] [ flips [ neg ] when swap 2 div swap ] while ;

\ The state is { a n sign }.
: _jacobi-step ( st:list -- list )
  st 1 nth :> n
  st 0 nth st 2 nth n _twos :> sign :> a
  a 4 mod 3 = n 4 mod 3 = and [ sign neg ] [ sign ] if :> s
  { n a mod a s } ;

\ The Jacobi symbol (a/n) for an odd n above 0.
: jacobi ( a:int n:int -- int )
  "The Jacobi symbol (a/n) for an odd n above 0." doc
  "Number theory" category
  { a n mod n 1 } [ dup 0 nth 0 <> ] [ _jacobi-step ] while :> st
  st 1 nth 1 = [ st 2 nth ] [ 0 ] if ;

: _not-prime ( -- )
  "the modulus must be a prime" fail-range ;

\ The least i from 1 with t^(2^i) = 1, or m when there is none below m.
: _least-square ( t:int m:int p:int -- int )
  1 t t * p mod
  [ dup 1 <> [ over m < ] [ false ] if ] [ dup * p mod swap 1 + swap ] while
  drop ;

\ The state is { m c t r } of Tonelli and Shanks.
: _shanks-step ( st:list p:int -- list )
  st 0 nth :> m
  st 2 nth m p _least-square :> i
  i m >= [ _not-prime ] when
  st 1 nth 2 m i - 1 - pow p powmod :> b
  b b * p mod :> c
  { i c st 2 nth c * p mod st 3 nth b * p mod } ;

: _tonelli ( a:int p:int -- int )
  p 1 - 0 [ over 2 mod 0 = ] [ 1 + swap 2 div swap ] while :> s :> q
  2 [ dup p jacobi -1 <> ] [ 1 + dup 10000 > [ _not-prime ] when ] while :> z
  { s z q p powmod a q p powmod a q 1 + 2 div p powmod }
  [ dup 2 nth 1 <> ] [ p _shanks-step ] while
  3 nth ;

: _root ( a:int p:int -- int )
  {
    [ p 4 mod 3 = ] [ a p 1 + 4 div p powmod ]
    [ a p _tonelli ]
  } cond ;

: _both-roots ( r:int p:int -- list )
  r p _root :> x
  x x * p mod r <> [ _not-prime ] when
  { x p x - min x p x - max } ;

\ The square roots of a modulo the prime p, ascending: one root when a = 0 or p = 2.
: square-roots ( a:int p:int -- list )
  "The square roots of a modulo the prime p, ascending." doc
  "Number theory" category
  p ntprime:prime? not [ _not-prime ] when
  a p mod :> r
  {
    [ r 0 = p 2 = or ] [ { r } ]
    [ r p jacobi 1 <> ] [ "there is no square root: the number is not a square modulo the prime" fail-range { } ]
    [ r p _both-roots ]
  } cond ;
