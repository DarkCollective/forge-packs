\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ statcount: counting and the gamma function: factorials, combinations and permutations as exact integers, and gamma for
\ any real number. Internal.
\
\ Gamma: Stirling's series from 10 up, reached by the recurrence gamma(x + 1) = x gamma(x), and the reflection
\ gamma(x) gamma(1 - x) = pi / sin(pi x) below 1/2 (Abramowitz and Stegun 6.1.15, 6.1.17, 6.1.40).
IN: statcount

USING: statdata ;

\ The largest n of an exact factorial, the most factors of an exact count, and the largest n of a count.
5000 CONSTANT _max-factorial
5000 CONSTANT _max-factors
1000000000000 CONSTANT _max-n

\ The product of the integers from a to b, b at least a - 1. Halving keeps the two sides of every product alike in size.
: _product ( a:int b:int -- int )
  b a - 8 < [ 1 a b 1 + range [ * ] each ] [
    a b + 2 div :> mid
    a mid recurse mid 1 + b recurse *
  ] if ;

: _factorial ( n:int -- int )
  n _max-factorial > [
    "a factorial is exact up to " _max-factorial int>str cat "; for a larger number use gamma with what set to log" cat fail-range
  ] when
  1 n _product ;

: _count-of ( n:int what:str -- )
  n 0 < [ what " must be 0 or more" cat fail-range ] when
  n _max-n > [ what " must be at most " cat _max-n int>str cat fail-range ] when ;

: _check-factors ( k:int -- )
  k _max-factors > [ "the count is a product of more than " _max-factors int>str cat " factors" cat fail-range ] when ;

: _check-counts ( n:int k:int -- )
  n "the number of things" _count-of
  k "the number chosen" _count-of ;

\ C(n, k) as one quotient of two products.
: _choose ( n:int k:int -- int )
  k n k - min :> j
  j _check-factors
  n j - 1 + n _product 1 j _product div ;

: combinations ( n:int k:int repeats:bool -- int )
  "The number of ways to choose k of n things in any order, once each or (repeats) as often as wanted." doc
  "Statistics" category
  n k _check-counts
  {
    [ k 0 = ] [ 1 ]
    [ repeats ] [ n 0 = [ 0 ] [ n k + 1 - k _choose ] if ]
    [ k n > ] [ 0 ]
    [ n k _choose ]
  } cond ;

: permutations ( n:int k:int repeats:bool -- int )
  "The number of ways to put k of n things in a row, once each or (repeats) as often as wanted." doc
  "Statistics" category
  n k _check-counts
  k _check-factors
  {
    [ repeats ] [ n k pow ]
    [ k n > ] [ 0 ]
    [ n k - 1 + n _product ]
  } cond ;

\ ---- gamma ----

3.141592653589793 CONSTANT _pi

\ { z product }: one step up of the recurrence.
: _up ( st:list -- list )
  { st first 1.0 + st second st first * } ;

\ One step down.
: _down ( st:list -- list )
  st first 1.0 - :> z
  { z st second z * } ;

\ gamma(x) for x from 1/2 to 171.7: Stirling's series is taken between 10 and 11, where little is lost to its exponential.
: _gamma-direct ( x:num -- num )
  x 10.0 < [
    { x 1.0 } [ dup first 10.0 < ] [ _up ] while :> st
    st first statspecial:lgamma exp st second /
  ] [
    { x 1.0 } [ dup first 11.0 >= ] [ _down ] while :> st
    st first statspecial:lgamma exp st second *
  ] if ;

\ The distance from x to the nearest whole number, with its sign, taken before x is rounded to a float.
: _offset ( x:any -- any int )
  x half + floor-int :> k
  x k - k ;

\ { ln|gamma(x)| sign } below 1/2, by reflection.
: _reflected ( x:any -- list )
  x _offset :> k :> d
  d math:>num _pi * sin :> s
  _pi s abs / ln 1 x - math:>num statspecial:lgamma -
  s 0.0 < k 2 mod 0 = = [ -1 ] [ 1 ] if :> sign :> size
  { size sign } ;

: _gamma-below ( x:any -- num )
  1 x - math:>num :> up
  up 170.0 > [
    x _reflected :> r
    r first exp r second int>num * 0.0 +
  ] [
    x _offset :> k :> d
    d math:>num _pi * sin k 2 mod 0 = [ ] [ neg ] if :> s
    _pi s / up _gamma-direct /
  ] if ;

: _no-pole ( x:any -- )
  x 0 <= x whole? and [ "gamma has no value at 0 and the negative whole numbers" fail-range ] when ;

: gamma ( x:any -- any )
  "The gamma function: (x - 1)! for a whole x above 0, exactly, and a decimal for any other x." doc
  "Statistics" category
  x _no-pole
  x whole? x math:exact? and x _max-factorial 1 + <= and [ x floor-int 1 - _factorial ] [
    "gamma of a number that is not whole" { x } need-approx
    x 171.63 > [ "gamma of this number is beyond the largest float: set what to log for its logarithm" fail-range ] when
    x half < [ x _gamma-below ] [ x math:>num _gamma-direct ] if
  ] if ;

: ln-gamma ( x:any -- any )
  "The natural logarithm of the size of gamma(x)." doc
  "Statistics" category
  x _no-pole
  x 1 = x 2 = or [ 0 ] [
    "the logarithm of gamma" { x } need-approx
    x half < [ x _reflected first ] [ x math:>num statspecial:lgamma ] if
  ] if ;

: factorial ( x:any -- any )
  "x! for a whole x of 0 or more, exactly, and gamma(x + 1) for any other x." doc
  "Statistics" category
  x whole? x math:exact? and [
    x 0 < [ "a negative whole number has no factorial" fail-range ] when
    x floor-int _factorial
  ] [ x 1 + gamma ] if ;
