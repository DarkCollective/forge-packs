\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ statspecial: the special functions of the statistics pack, in FL over float arithmetic: log-gamma, erf and erfc, the
\ upper normal tail, the regularized incomplete gamma and beta functions, and the Poisson and binomial probabilities of
\ Loader's saddle-point method. Internal. Arguments are nums; no word here reads math.mode (the callers do).
\
\ Algorithms: Stirling's series with the recurrence for log-gamma; the all-positive-term series of erf below 1.5 and
\ Laplace's continued fraction of erfc above it; the series and continued fraction of the incomplete gamma function and
\ the continued fraction of the incomplete beta function (Abramowitz and Stegun 6.5, 26.5; evaluated by the modified
\ Lentz method); C. Loader, "Fast and Accurate Computation of Binomial Probabilities" (2000) for dpois and dbinom.
IN: statspecial

\ A Lentz denominator that comes to 0 is moved off it.
: _tiny ( x:num -- num )
  x abs 1.0e-300 < [ 1.0e-300 ] [ x ] if ;

: _no-convergence ( -- )
  "a special function did not converge: the parameters are too extreme" fail-range ;

\ ---- logarithms and log-gamma ----

: _atanh-state ( st:list v2:num -- list )
  st 0 nth v2 * :> t
  st 2 nth 2 + :> k
  st 1 nth t k int>num / + :> s
  { t s k st 1 nth s = } ;

\ atanh(v) by its series, for |v| below 1/2.
: _atanh ( v:num -- num )
  v v * :> v2
  { v v 1 false } [ dup 3 nth not ] [ v2 _atanh-state ] while 1 nth ;

: log1p ( u:num -- num )
  "The natural logarithm of 1 + u, accurate when u is near 0 (u above -1)." doc
  "Statistics" category
  u abs 0.4 < [ u u 2.0 + / _atanh 2.0 * ] [ 1.0 u + ln ] if ;

\ The correction term of Stirling's series, for z of 10 and above.
: _stirling-tail ( z:num -- num )
  1.0 z z * / :> w
  1.0 156.0 / w * -691.0 360360.0 / + w * 1.0 1188.0 / + w * -1.0 1680.0 / + w *
  1.0 1260.0 / + w * -1.0 360.0 / + w * 1.0 12.0 / + z / ;

: _half-ln-2pi ( -- num )
  0.91893853320467274178 ;

: _stirling-lgamma ( z:num -- num )
  z 0.5 - z ln * z - _half-ln-2pi + z _stirling-tail + ;

\ { p z }: move z up to 10 or more, multiplying the steps into p.
: _raise ( st:list -- list )
  { st 0 nth st 1 nth * st 1 nth 1.0 + } ;

: lgamma ( x:num -- num )
  "The natural logarithm of the gamma function, for x above 0." doc
  "Statistics" category
  x 10.0 >= [ x _stirling-lgamma ] [
    { 1.0 x } [ dup 1 nth 10.0 < ] [ _raise ] while :> st
    st 1 nth _stirling-lgamma st 0 nth ln -
  ] if ;

: stirlerr ( n:num -- num )
  "log(n!) minus Stirling's approximation of it, for n above 0." doc
  "Statistics" category
  n 10.0 >= [ n _stirling-tail ] [
    n 1.0 + lgamma n 0.5 + n ln * - n + _half-ln-2pi -
  ] if ;

\ ---- Loader's deviance and the two probabilities ----

: _bd0-state ( st:list v2:num -- list )
  st 0 nth v2 * :> e
  st 2 nth 2 + :> k
  st 1 nth e k int>num / + :> s
  { e s k st 1 nth s = } ;

: _bd0-series ( x:num np:num -- num )
  x np - x np + / :> v
  x np - v * :> s
  { 2.0 x * v * s 1 false } [ dup 3 nth not ] [ v v * _bd0-state ] while 1 nth ;

\ x ln(x / np) + np - x, without cancellation when x is near np.
: _bd0 ( x:num np:num -- num )
  x np - abs x np + 0.3 * < [ x np _bd0-series ] [ x x np / ln * np + x - ] if ;

: _dpois-pos ( x:num lambda:num -- num )
  x stirlerr neg x lambda _bd0 - exp 6.283185307179586 x * sqrt / ;

: dpois ( x:num lambda:num -- num )
  "The Poisson probability lambda^x exp(-lambda) / gamma(x + 1), for x and lambda of 0 or more." doc
  "Statistics" category
  {
    [ lambda 0.0 = ] [ x 0.0 = [ 1.0 ] [ 0.0 ] if ]
    [ x 0.0 = ] [ lambda neg exp ]
    [ x lambda _dpois-pos ]
  } cond ;

\ ln q where p + q = 1, from whichever of the two keeps its digits.
: _ln-other ( p:num q:num -- num )
  p 0.5 < [ p neg log1p ] [ q ln ] if ;

: _dbinom-zero ( n:num p:num q:num -- num )
  n p q _ln-other * exp ;

: _dbinom-full ( n:num p:num q:num -- num )
  n q p _ln-other * exp ;

: _dbinom-mid ( x:num n:num p:num q:num -- num )
  n stirlerr x stirlerr - n x - stirlerr - x n p * _bd0 - n x - n q * _bd0 - :> lc
  6.283185307179586 ln x ln + x n / n x - n / _ln-other + :> lf
  lc 0.5 lf * - exp ;

: dbinom ( x:num n:num p:num q:num -- num )
  "The binomial probability of x successes in n trials with probability p, where q is 1 - p (x and n need not be whole)." doc
  "Statistics" category
  {
    [ p 0.0 = ] [ x 0.0 = [ 1.0 ] [ 0.0 ] if ]
    [ q 0.0 = ] [ x n = [ 1.0 ] [ 0.0 ] if ]
    [ x 0.0 = ] [ n p q _dbinom-zero ]
    [ x n = ] [ n p q _dbinom-full ]
    [ x n p q _dbinom-mid ]
  } cond ;

\ ---- erf and the normal tail ----

: _erf-state ( st:list x2:num -- list )
  st 2 nth 2 + :> k
  st 0 nth x2 * 2.0 * k int>num / :> t
  st 1 nth t + :> s
  { t s k st 1 nth s = } ;

\ erf(x) for |x| below 1.5: (2 / sqrt(pi)) exp(-x^2) (x + 2 x^3 / 3 + 4 x^5 / 15 + ...), all terms of one sign.
: _erf-series ( x:num -- num )
  x x * :> x2
  { x x 1 false } [ dup 3 nth not ] [ x2 _erf-state ] while 1 nth x2 neg exp * 1.1283791670955126 * ;

: _lentz-next ( st:list x:num -- list )
  st 0 nth 1 + :> n
  n int>num 0.5 * :> a
  x a st 2 nth * + _tiny :> d
  x a st 1 nth / + _tiny :> c
  c d / :> delta
  n 500 > [ _no-convergence ] when
  { n c 1.0 d / st 3 nth delta * delta 1.0 - abs 4.0e-16 < } ;

\ The continued fraction x + (1/2) / (x + 1 / (x + (3/2) / (x + ...))), for x of 1.5 and above.
: _erfc-cf ( x:num -- num )
  { 0 x 0.0 x false } [ dup 4 nth not ] [ x _lentz-next ] while 3 nth ;

\ exp(-z^2 / 2), splitting z so that the square loses no digits far out in the tail.
: _half-gauss ( z:num -- num )
  z 16.0 * floor int>num 16.0 / :> h
  h h * -0.5 * exp z h - z h + * -0.5 * exp * ;

: half-gauss ( z:num -- num )
  "exp(-z^2 / 2), without the digits that rounding z^2 loses far out." doc
  "Statistics" category
  z _half-gauss ;

: erf ( x:num -- num )
  "The error function." doc
  "Statistics" category
  x abs 1.5 < [ x _erf-series ] [
    x abs 27.0 > [ 1.0 ] [ 1.0 x abs x abs 1.4142135623730951 * _half-gauss swap _erfc-cf / 0.5641895835477563 * - ] if
    x 0.0 < [ neg ] when
  ] if ;

\ The tail beyond z from the continued fraction, z of about 2.12 and above; 0 once it is under the smallest double.
: _upper-far ( z:num -- num )
  z 38.6 > [ 0.0 ] [
    z 0.7071067811865476 * _erfc-cf :> f
    z _half-gauss f 3.544907701811032 * /
  ] if ;

: normal-upper ( z:num -- num )
  "The probability that a standard normal variable exceeds z: erfc(z / sqrt(2)) / 2. Accurate far into the upper tail." doc
  "Statistics" category
  z abs :> a
  a 1.6 < [ 0.5 a 0.7071067811865476 * _erf-series 0.5 * - ] [ a _upper-far ] if :> u
  z 0.0 < [ 1.0 u - ] [ u ] if ;

: erfc ( x:num -- num )
  "The complementary error function, 1 - erf(x), accurate far into the tail." doc
  "Statistics" category
  x 1.4142135623730951 * normal-upper 2.0 * ;

\ ---- the incomplete gamma function ----

: _gser-state ( st:list x:num -- list )
  st 2 nth 1.0 + :> ap
  st 0 nth x * ap / :> t
  st 1 nth t + :> s
  st 3 nth 1 + :> n
  n 100000 > [ _no-convergence ] when
  { t s ap n t abs s abs 1.0e-17 * < } ;

\ The sum 1 + x/(a+1) + x^2/((a+1)(a+2)) + ..., for x below a + 1.
: _gser ( a:num x:num -- num )
  { 1.0 1.0 a 0 false } [ dup 4 nth not ] [ x _gser-state ] while 1 nth ;

: _gcf-next ( st:list a:num -- list )
  st 0 nth 1 + :> i
  i int>num neg i int>num a - * :> an
  st 1 nth 2.0 + :> b
  an st 3 nth * b + _tiny :> d0
  b an st 2 nth / + _tiny :> c
  1.0 d0 / :> d
  d c * :> del
  i 100000 > [ _no-convergence ] when
  { i b c d st 4 nth del * del 1.0 - abs 4.0e-16 < } ;

\ The continued fraction of the upper incomplete gamma function, for x of a + 1 and above.
: _gcf ( a:num x:num -- num )
  x 1.0 + a - :> b
  { 0 b 1.0e300 1.0 b / 1.0 b / false } [ dup 5 nth not ] [ a _gcf-next ] while 4 nth ;

: _gamma-high ( a:num x:num -- list )
  a x dpois a * a x _gcf * :> q
  { 1.0 q - q } ;

\ Below a + 1 the series gives P. Where that leaves Q = 1 - P small (a below 1), the subtraction would lose its digits, and
\ the continued fraction, which converges from x = 0.25, gives Q directly.
: _gamma-low ( a:num x:num -- list )
  a x dpois a x _gser * :> p
  p 0.9 > x 0.25 >= and [ a x _gamma-high ] [ { p 1.0 p - } ] if ;

: gamma-pq ( a:num x:num -- list )
  "The regularized incomplete gamma functions { P Q } of a above 0 and x: P(a, x) and Q(a, x) = 1 - P. The smaller of the two is computed directly." doc
  "Statistics" category
  {
    [ x 0.0 <= ] [ { 0.0 1.0 } ]
    [ x a 1.0 + < ] [ a x _gamma-low ]
    [ a x _gamma-high ]
  } cond ;

\ ---- the incomplete beta function ----

: _bcf-term ( st:list aa:num -- list )
  aa st 2 nth * 1.0 + _tiny :> d0
  aa st 1 nth / 1.0 + _tiny :> c
  1.0 d0 / :> d
  { st 0 nth c d st 3 nth d c * * st 4 nth } ;

: _bcf-next ( st:list a:num b:num x:num -- list )
  st 0 nth 1 + :> m
  m int>num :> mf
  mf 2.0 * :> m2
  mf b mf - * x * a 1.0 - m2 + a m2 + * / :> aa1
  { m st 1 nth st 2 nth st 3 nth false } aa1 _bcf-term :> s1
  a mf + neg a b + mf + * x * a m2 + a 1.0 + m2 + * / :> aa2
  s1 aa2 _bcf-term :> s2
  s2 3 nth s1 3 nth / :> del
  m 100000 > [ _no-convergence ] when
  { m s2 1 nth s2 2 nth s2 3 nth del 1.0 - abs 4.0e-16 < } ;

\ The continued fraction of the incomplete beta function, for x below (a + 1) / (a + b + 2).
: _bcf ( a:num b:num x:num -- num )
  1.0 a b + x * a 1.0 + / - _tiny :> d0
  { 0 1.0 1.0 d0 / 1.0 d0 / false } [ dup 4 nth not ] [ a b x _bcf-next ] while 3 nth ;

\ x^a y^b / (a B(a, b)) times the continued fraction: I_x(a, b) where it converges quickly.
: _beta-direct ( a:num b:num x:num y:num -- num )
  b a b + / a a b + x y dbinom * a b x _bcf * ;

: _beta-low ( a:num b:num x:num y:num -- list )
  a b x y _beta-direct :> i
  { i 1.0 i - } ;

: _beta-high ( a:num b:num x:num y:num -- list )
  b a y x _beta-direct :> j
  { 1.0 j - j } ;

: beta-pq ( a:num b:num x:num y:num -- list )
  "The regularized incomplete beta function { I 1-I } of a and b above 0 at x, where y is 1 - x (given apart, so that neither loses digits)." doc
  "Statistics" category
  {
    [ x 0.0 <= ] [ { 0.0 1.0 } ]
    [ y 0.0 <= ] [ { 1.0 0.0 } ]
    [ x a 1.0 + a b + 2.0 + / < ] [ a b x y _beta-low ]
    [ a b x y _beta-high ]
  } cond ;
