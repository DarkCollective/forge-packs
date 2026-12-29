\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ statdist: the normal, Student t, chi-square, binomial and Poisson distributions and the confidence intervals built on
\ them. A result with no exact form is E_RANGE in exact mode and a num in approx mode; a num argument gives a num. The
\ binomial distribution is exact for a fraction p and n of at most 1000. Special functions are in statspecial. The words
\ are internal to FL: the ops of `statistics` call them.
IN: statdist

USING: statdata ;

: _positive ( x:any what:str -- )
  x 0 <= [ what " must be above 0" cat fail-range ] when ;

: _in-range ( x:any lo:any hi:any what:str -- )
  x lo < x hi > or [ what " must be from " cat lo math:show cat " to " cat hi math:show cat fail-range ] when ;

: _probability ( p:any -- )
  p 0 1 "a probability" _in-range ;

: _open-probability ( p:any -- )
  p 0 <= p 1 >= or [ "the probability must be above 0 and below 1" fail-range ] when ;

\ x as a num, held to -limit..limit, so that a huge value does not overflow when it is squared.
: _clamped ( x:any limit:num -- num )
  {
    [ x limit > ] [ limit ]
    [ x limit neg < ] [ limit neg ]
    [ x math:>num ]
  } cond ;

: _half-rat ( x:any -- bool )
  x half = x 0.5 = or ;

\ ---- normal ----

: _z ( x:any mu:any sigma:any -- any )
  sigma "the standard deviation" _positive
  x mu - sigma ratio ;

: _normal-density ( z:num -- num )
  z statspecial:half-gauss 0.3989422804014327 * ;

: normal-pdf ( x:any mu:any sigma:any -- num )
  "The density of the normal distribution with mean mu and standard deviation sigma at x." doc
  "Statistics" category
  x mu sigma _z :> z
  "the normal density" { x mu sigma } need-approx
  z 40.0 _clamped _normal-density sigma math:>num / ;

: normal-sf ( x:any mu:any sigma:any -- any )
  "The probability that a normal variable exceeds x (the upper tail, accurate far out). Exactly 1/2 at the mean." doc
  "Statistics" category
  x mu sigma _z :> z
  z 0 = z math:exact? and [ half ] [
    "the normal tail probability" { x mu sigma } need-approx
    z 40.0 _clamped statspecial:normal-upper
  ] if ;

: normal-cdf ( x:any mu:any sigma:any -- any )
  "The probability that a normal variable is at most x. Exactly 1/2 at the mean." doc
  "Statistics" category
  x mu sigma _z :> z
  z 0 = z math:exact? and [ half ] [
    "the normal probability" { x mu sigma } need-approx
    z 40.0 _clamped neg statspecial:normal-upper
  ] if ;

\ ---- the standard normal quantile ----

: _tail-guard ( q:num -- )
  q 1.0e-300 < [ "the probability is too close to 0 or 1 (under 1e-300 in a tail)" fail-range ] when ;

\ One Newton step on ln Q(x) = ln q.
: _upper-step ( x:num q:num -- num )
  x statspecial:normal-upper :> u
  u ln q ln - u * x _normal-density / x + ;

: _upper-quantile ( q:num -- num )
  q _tail-guard
  q ln -2.0 * sqrt :> t
  t 0.010328 * 0.802853 + t * 2.515517 + :> a
  t 0.001308 * 0.189269 + t * 1.432788 + t * 1.0 + :> b
  t a b / - 4 [ q _upper-step ] times ;

\ The z of the lower probability p, given p and 1 - p apart so that both tails keep their digits.
: _z-quantile ( p:num q:num -- num )
  p q < [ p _upper-quantile neg ] [ q _upper-quantile ] if ;

\ Within 0.01 of 1/2 a quantile is solved from its distance d from there: the tail differs from 1/2 by d, and keeps
\ only as many digits of it as stand above its own rounding. d is taken from the argument before it is rounded.
: _central-step ( x:num d:num central:quot density:quot -- num )
  x x central call d - x density call / - ;

\ The x above 0 with probability d between 0 and x, by Newton's method from the tangent at 0, which is below the root.
: _central-root ( d:num central:quot density:quot -- num )
  d 0.0 density call / :> x0
  d 1.0e-9 < [ x0 ] [ 0 6 range x0 [ drop d central density _central-step ] reduce ] if ;

: _z-central ( d:num -- num )
  d [ 0.7071067811865476 * statspecial:erf 0.5 * ] [ _normal-density ] _central-root ;

: _z-of ( p:any -- num )
  p half - math:>num :> d
  d abs 0.01 < [ d abs _z-central d 0.0 < [ neg ] when ] [ p math:>num 1 p - math:>num _z-quantile ] if ;

: normal-quantile ( p:any mu:any sigma:any -- any )
  "The x with the given probability below it, p above 0 and below 1. Exactly mu at p = 1/2." doc
  "Statistics" category
  p _open-probability
  sigma "the standard deviation" _positive
  p _half-rat [ mu ] [
    "the normal quantile" { p mu sigma } need-approx
    p _z-of sigma math:>num * mu math:>num +
  ] if ;

\ ---- the quantile solver of the continuous distributions ----
\ Newton's method on ln(tail) against ln(x), held inside a bracket that is narrowed at every step. tail( x ) is the
\ lower or upper tail, density( x ) the density, and rising says which way the tail moves.

: _no-root ( -- )
  "the quantile search did not converge: the parameters are too extreme" fail-range ;

: _midpoint ( x:num lo:num hi:num -- num )
  {
    [ hi 1.0e300 >= ] [ x 4.0 * 1.0 max ]
    [ lo 0.0 = ] [ hi 16.0 / ]
    [ hi lo 4.0 * > ] [ lo sqrt hi sqrt * ]
    [ lo hi + 0.5 * ]
  } cond ;

: _newton ( x:num v:num s:num slope:num -- num )
  s ln v ln - slope / -20.0 max 20.0 min exp x * ;

\ The Newton step, or -1, which is outside every bracket, where the slope of ln v is too small to divide by: far in a
\ tail the density underflows while the tail is near 1.
: _propose ( x:num v:num s:num density:quot rising:bool -- num )
  v 0.0 > [ x density call x * v / ] [ 0.0 ] if :> m
  m 1.0e-290 < [ -1.0 ] [ x v s m rising [ ] [ neg ] if _newton ] if ;

\ st is { x lo hi done count }.
: _solve-step ( st:list s:num tail:quot density:quot rising:bool -- list )
  st 0 nth :> x
  x tail call :> v
  st 4 nth 1 + :> n
  n 400 > [ _no-root ] when
  v s < rising = :> above
  above [ x ] [ st 1 nth ] if :> lo
  above [ st 2 nth ] [ x ] if :> hi
  x v s density rising _propose :> p0
  p0 lo > p0 hi < and [ p0 ] [ x lo hi _midpoint ] if :> next
  v s = next x - abs x 3.0e-16 * <= or hi lo - x 4.0e-16 * <= or :> done
  { v s = [ x ] [ next ] if lo hi done n } ;

\ The x above 0 and under top at which the tail is s; top is the upper end of the range of x.
: _solve ( s:num x0:num top:num tail:quot density:quot rising:bool -- num )
  { x0 0.0 top false 0 } [ dup 3 nth not ] [ s tail density rising _solve-step ] while 0 nth ;

\ ---- Student t ----

: _check-df ( df:any -- )
  df 1 10 rat:make 1000000 "the degrees of freedom" _in-range ;

\ ln gamma(a + 1/2) - ln gamma(a), without the cancellation of the two for large a.
: _ln-half-ratio ( a:num -- num )
  a 10.0 > [
    -0.5 a / statspecial:log1p a * 0.5 +
    a 0.5 - statspecial:stirlerr + a statspecial:stirlerr - a ln 0.5 * +
  ] [ a 0.5 + statspecial:lgamma a statspecial:lgamma - ] if ;

: _huge ( -- num )
  1.7976931348623157e308 ;

\ Above 1.0e150 the square of t overflows. There df / (df + t^2) is under 1.0e-290, so the leading terms of the density and
\ of the tail, taken through ln t, are exact to a float.
: _t-far? ( t:num -- bool )
  t abs 1.0e150 > ;

: _t-density ( t:num df:num -- num )
  t abs :> a
  df 0.5 * _ln-half-ratio df 3.141592653589793 * ln 0.5 * -
  df 1.0 + -0.5 * t _t-far? [ a ln 2.0 * df ln - ] [ a a * df / statspecial:log1p ] if * + exp ;

\ ln of 2 P(T > t) for a far t, without the term h (ln df - 2 ln t), where h = df / 2.
: _t-far-factor ( h:num -- num )
  h _ln-half-ratio h ln - 3.141592653589793 ln 0.5 * - ;

: _t-far-upper ( t:num df:num -- num )
  df 0.5 * :> h
  df ln t ln 2.0 * - h * h _t-far-factor + exp 0.5 * ;

\ The probability of exceeding t, t of 0 or more.
: _t-upper ( t:num df:num -- num )
  t _t-far? [ t df _t-far-upper ] [
    t t * :> a2
    df 0.5 * 0.5 df df a2 + / a2 df a2 + / statspecial:beta-pq 0 nth 0.5 *
  ] if ;

\ x as a float; the tails of t are not 0 for a huge x, so it is not clamped.
: _t-arg ( x:any -- num )
  x _huge > x _huge neg < or [ "x is beyond the largest float" fail-range ] when
  x math:>num ;

: t-pdf ( x:any df:any -- num )
  "The density of Student's t distribution with df degrees of freedom at x." doc
  "Statistics" category
  df _check-df
  "the t density" { x df } need-approx
  x _t-arg df math:>num _t-density ;

: _t-tail ( x:num df:num upper:bool -- num )
  x abs df _t-upper :> u
  x 0.0 < upper <> [ u ] [ 1.0 u - ] if ;

: _t-prob ( x:any df:any upper:bool -- any )
  df _check-df
  x 0 = x math:exact? and [ half ] [
    "the t probability" { x df } need-approx
    x _t-arg df math:>num upper _t-tail
  ] if ;

: t-cdf ( x:any df:any -- any )
  "The probability that a t variable with df degrees of freedom is at most x. Exactly 1/2 at 0." doc
  "Statistics" category
  x df false _t-prob ;

: t-sf ( x:any df:any -- any )
  "The probability that a t variable with df degrees of freedom exceeds x." doc
  "Statistics" category
  x df true _t-prob ;

\ ln of the t with the upper tail s, from the far form of the tail.
: _t-far-ln-root ( s:num df:num -- num )
  df 0.5 * :> h
  df ln s ln 2.0 ln + h _t-far-factor - h / - 0.5 * ;

: _t-far-root ( lnt:num -- num )
  lnt _huge ln > [ "the quantile is beyond the largest float" fail-range ] when
  lnt exp ;

: _t-positive ( s:num df:num -- num )
  s _tail-guard
  s df _t-far-ln-root :> lnt
  lnt 1.0e150 ln > [ lnt _t-far-root ] [
    s _upper-quantile 0.1 max :> x0
    s x0 1.0e150 [ df _t-upper ] [ df _t-density ] false _solve
  ] if ;

\ The t above 0 with probability d between 0 and t: half the regularized incomplete beta function at t^2 / (df + t^2).
: _t-central ( d:num df:num -- num )
  d [
    :> t
    t t * :> a2
    0.5 df 0.5 * a2 df a2 + / df df a2 + / statspecial:beta-pq 0 nth 0.5 *
  ] [ df _t-density ] _central-root ;

: t-quantile ( p:any df:any -- any )
  "The t with the given probability below it, p above 0 and below 1. Exactly 0 at p = 1/2." doc
  "Statistics" category
  p _open-probability
  df _check-df
  p _half-rat [ 0 ] [
    "the t quantile" { p df } need-approx
    p half - math:>num :> d
    d abs 0.01 < [
      d abs df math:>num _t-central d 0.0 < [ neg ] when
    ] [
      p half < [ p math:>num df math:>num _t-positive neg ] [ 1 p - math:>num df math:>num _t-positive ] if
    ] if
  ] if ;

\ ---- chi-square ----

: _chi-pq ( x:num df:num -- list )
  df 0.5 * x 0.5 * statspecial:gamma-pq ;

\ The density above 0: with a = df / 2, the Poisson term at a - 1 of x / 2, halved.
: _chi-density ( x:num df:num -- num )
  {
    [ df 2.0 > ] [ df 0.5 * 1.0 - x 0.5 * statspecial:dpois 0.5 * ]
    [ df 2.0 = ] [ x -0.5 * exp 0.5 * ]
    [ df 0.5 * x 0.5 * statspecial:dpois df 0.5 * * x / ]
  } cond ;

: _chi-pdf-zero ( x:any df:any -- any )
  {
    [ df 2 > x 0 < or ] [ 0 ]
    [ df 2 = ] [ half ]
    [ "the chi-square density is infinite at 0 below 2 degrees of freedom" fail-range 0 ]
  } cond ;

: chi-square-pdf ( x:any df:any -- any )
  "The density of the chi-square distribution with df degrees of freedom at x. It is 0 below 0." doc
  "Statistics" category
  df _check-df
  x 0 <= [ x df _chi-pdf-zero ] [
    "the chi-square density" { x df } need-approx
    x 1.0e300 _clamped df math:>num _chi-density
  ] if ;

: _chi-prob ( x:any df:any side:int below:int -- any )
  df _check-df
  x 0 <= [ below ] [
    "the chi-square probability" { x df } need-approx
    x 1.0e300 _clamped df math:>num _chi-pq side nth
  ] if ;

: chi-square-cdf ( x:any df:any -- any )
  "The probability that a chi-square variable is at most x (0 for x of 0 or less)." doc
  "Statistics" category
  x df 0 0 _chi-prob ;

: chi-square-sf ( x:any df:any -- any )
  "The probability that a chi-square variable exceeds x (1 for x of 0 or less)." doc
  "Statistics" category
  x df 1 1 _chi-prob ;

\ Wilson and Hilferty's approximation, or the small-x form P = (x/2)^a / gamma(a + 1) where it fails.
: _chi-guess ( p:num q:num df:num -- num )
  p q _z-quantile :> z
  2.0 9.0 df * / :> c
  1.0 c - z c sqrt * + :> w
  w 0.0 > df 2.0 >= and [ df w w * w * * ] [
    p ln df 0.5 * 1.0 + statspecial:lgamma + df 0.5 * / exp 2.0 *
  ] if 1.0e-290 max ;

\ ln of the x where the leading term (x/2)^a / gamma(a + 1) of P is p, with a = df / 2. The root is that x times 1 + O(x).
: _chi-ln-leading ( p:num df:num -- num )
  df 0.5 * :> a
  p ln a 1.0 + statspecial:lgamma + a / 2.0 ln + ;

\ (p gamma(a + 1))^(1/a) 2, the root of the leading term, for a near 1 or below.
: _chi-leading ( p:num df:num -- num )
  df 0.5 * :> a
  p a 1.0 + statspecial:lgamma exp * 1.0 a / fpow 2.0 * ;

\ Under 1.0e-280 the leading term is the root, which is 0 once it is under the smallest float. Only a below 1.1 reaches
\ that far down.
: _chi-root ( p:num q:num df:num -- num )
  p df _chi-ln-leading 1.0e-280 ln < [ p df _chi-leading ] [
    p q df _chi-guess :> x0
    p q <= [ p x0 1.0e300 [ df _chi-pq 0 nth ] [ df _chi-density ] true _solve ]
    [ q x0 1.0e300 [ df _chi-pq 1 nth ] [ df _chi-density ] false _solve ] if
  ] if ;

: chi-square-quantile ( p:any df:any -- any )
  "The x with the given probability below it, p from 0 to below 1. Exactly 0 at p = 0." doc
  "Statistics" category
  p _probability
  p 1 >= [ "the quantile of probability 1 is infinite" fail-range ] when
  df _check-df
  p 0 = [ 0 ] [
    "the chi-square quantile" { p df } need-approx
    p math:>num _tail-guard
    p math:>num 1 p - math:>num df math:>num _chi-root
  ] if ;

\ ---- the F distribution ----
\ With a = df1 / 2 and b = df2 / 2, the lower tail at x is the regularized incomplete beta function I(a, b) at
\ df1 x / (df1 x + df2).

\ That point and its distance from 1, given apart so that neither loses digits.
: _f-point ( x:num m:num n:num -- list )
  x m * :> t
  { t t n + / n t n + / } ;

: _f-pq ( x:num m:num n:num -- list )
  x m n _f-point :> at
  m 0.5 * n 0.5 * at first at second statspecial:beta-pq ;

\ The density above 0, as a binomial term with a count that need not be whole: (df1 - 2) / 2 successes, or df1 / 2 where
\ that would be below 0.
: _f-density ( x:num m:num n:num -- num )
  x m n _f-point :> at
  at first :> p
  at second :> q
  m 2.0 >= [
    m 2.0 - 0.5 * m n + 2.0 - 0.5 * p q statspecial:dbinom m q * 0.5 * *
  ] [
    m 0.5 * m n + 0.5 * p q statspecial:dbinom m m * q * 2.0 p * m n + * / *
  ] if ;

: _f-pdf-zero ( x:any m:any -- any )
  {
    [ m 2 > x 0 < or ] [ 0 ]
    [ m 2 = ] [ 1 ]
    [ "the F density is infinite at 0 below 2 degrees of freedom" fail-range 0 ]
  } cond ;

: f-pdf ( x:any m:any n:any -- any )
  "The density of the F distribution with m and n degrees of freedom at x. It is 0 below 0." doc
  "Statistics" category
  m _check-df
  n _check-df
  x 0 <= [ x m _f-pdf-zero ] [
    "the F density" { x m n } need-approx
    x 1.0e300 _clamped m math:>num n math:>num _f-density
  ] if ;

: _f-prob ( x:any m:any n:any side:int below:int -- any )
  m _check-df
  n _check-df
  x 0 <= [ below ] [
    "the F probability" { x m n } need-approx
    x 1.0e300 _clamped m math:>num n math:>num _f-pq side nth
  ] if ;

: f-cdf ( x:any m:any n:any -- any )
  "The probability that an F variable with m and n degrees of freedom is at most x (0 for x of 0 or less)." doc
  "Statistics" category
  x m n 0 0 _f-prob ;

: f-sf ( x:any m:any n:any -- any )
  "The probability that an F variable with m and n degrees of freedom exceeds x (1 for x of 0 or less)." doc
  "Statistics" category
  x m n 1 1 _f-prob ;

\ ln of the beta function B(a, b), for the leading terms below.
: _ln-beta ( a:num b:num -- num )
  a statspecial:lgamma b statspecial:lgamma + a b + statspecial:lgamma - ;

\ ln of the x at which the leading term (m x / n)^a / (a B(a, b)) of the lower tail is p.
: _f-ln-leading ( p:num m:num n:num -- num )
  m 0.5 * :> a
  p ln a ln + a n 0.5 * _ln-beta + a / n m / ln + ;

\ The x with lower tail p and upper tail q. Beyond 1.0e-280 and 1.0e280 the leading term of the tail is the root: it is 0 once
\ it is under the smallest float. The upper tail at x is the lower one at 1 / x with the degrees of freedom exchanged.
: _f-root ( p:num q:num m:num n:num -- num )
  p m n _f-ln-leading :> low
  q n m _f-ln-leading neg :> high
  {
    [ low 1.0e-280 ln < ] [ low exp ]
    [ high 1.0e280 ln > ] [ high _t-far-root ]
    [ p q <= ] [ p 1.0 1.0e300 [ m n _f-pq 0 nth ] [ m n _f-density ] true _solve ]
    [ q 1.0 1.0e300 [ m n _f-pq 1 nth ] [ m n _f-density ] false _solve ]
  } cond ;

: f-quantile ( p:any m:any n:any -- any )
  "The x with the given probability below it, p from 0 to below 1. Exactly 0 at p = 0." doc
  "Statistics" category
  p _probability
  p 1 >= [ "the quantile of probability 1 is infinite" fail-range ] when
  m _check-df
  n _check-df
  p 0 = [ 0 ] [
    "the F quantile" { p m n } need-approx
    p math:>num _tail-guard
    1 p - math:>num _tail-guard
    p math:>num 1 p - math:>num m math:>num n math:>num _f-root
  ] if ;

\ ---- binomial ----

: _check-binomial ( n:int p:any -- )
  n 0 1000000 "the number of trials" _in-range
  p _probability ;

: _exact-binomial? ( n:int p:any -- bool )
  p math:exact? n 1000 <= and ;

: _choose ( n:int k:int -- int )
  1 1 k n k - min 1 + range [ :> i n i - 1 + * i div ] each ;

: _pmf-exact ( k:int n:int p:any -- any )
  p rat:num :> a
  p rat:den :> b
  n k _choose a k pow * b a - n k - pow * b n pow rat:make ;

: _pmf-float ( k:any n:int p:any -- num )
  k math:>num n int>num p math:>num 1 p - math:>num statspecial:dbinom ;

: binomial-pmf ( k:any n:int p:any -- any )
  "The probability of exactly k successes in n trials of probability p; 0 when k is not a whole number from 0 to n. Exact for a fraction p and n of at most 1000." doc
  "Statistics" category
  n p _check-binomial
  k 0 < k n > or k whole? not or [ 0 ] [
    n p _exact-binomial? [ k floor-int n p _pmf-exact ] [
      "the binomial probability (n above 1000)" { p } need-approx
      k n p _pmf-float
    ] if
  ] if ;

\ { term sum } after adding the terms 0 to i: the terms are C(n, i) a^i c^(n - i), each an integer.
: _term-next ( st:list i:int n:int a:int c:int -- list )
  st 0 nth n i - 1 + a * * i c * div :> t
  { t st 1 nth t + } ;

: _count ( k:int n:int a:int c:int -- int )
  c n pow :> t0
  1 k 1 + range { t0 t0 } [ n a c _term-next ] reduce 1 nth ;

\ The exact { cdf sf } at a whole k from 0 to n - 1.
: _cdf-exact ( k:int n:int p:any -- list )
  p rat:num :> a
  p rat:den :> b
  b a - :> c
  c 0 = [ { 0 1 } ] [
    k n a c _count b n pow rat:make :> f
    { f 1 f - }
  ] if ;

: _cdf-float ( k:int n:int p:any -- list )
  n k - int>num k 1 + int>num 1 p - math:>num p math:>num statspecial:beta-pq ;

: _cdf-pair ( k:int n:int p:any -- list )
  n p _exact-binomial? [ k n p _cdf-exact ] [
    "the binomial probability (n above 1000)" { p } need-approx
    k n p _cdf-float
  ] if ;

: _binomial-side ( k:any n:int p:any side:int below:int above:int -- any )
  n p _check-binomial
  {
    [ k 0 < ] [ below ]
    [ k n >= ] [ above ]
    [ k floor-int n p _cdf-pair side nth ]
  } cond ;

: binomial-cdf ( k:any n:int p:any -- any )
  "The probability of at most k successes." doc
  "Statistics" category
  k n p 0 0 1 _binomial-side ;

: binomial-sf ( k:any n:int p:any -- any )
  "The probability of more than k successes." doc
  "Statistics" category
  k n p 1 1 0 _binomial-side ;

\ ---- discrete quantiles by bisection ----

\ Whether the quantile of probability q is at most k: the tail above .5 is compared from the other side.
: _reached ( pair:list q:any -- bool )
  q half <= [ pair 0 nth q >= ] [ pair 1 nth 1 q - <= ] if ;

\ { lo hi }: the least k with test( k ) true is in lo..hi.
: _bisect-step ( st:list test:quot -- list )
  st 0 nth :> lo
  st 1 nth :> hi
  lo hi + 2 div :> mid
  mid test call [ { lo mid } ] [ { mid 1 + hi } ] if ;

: _bisect ( lo:int hi:int test:quot -- int )
  { lo hi } [ dup dup 0 nth swap 1 nth < ] [ test _bisect-step ] while 0 nth ;

: _binomial-test ( k:int q:any n:int p:any -- bool )
  k n >= [ true ] [ k n p _cdf-pair q _reached ] if ;

: binomial-quantile ( q:any n:int p:any -- int )
  "The least number of successes k with probability of at most k at or above q. 0 for q of 0." doc
  "Statistics" category
  n p _check-binomial
  q _probability
  {
    [ q 0 = p 0 = or ] [ 0 ]
    [ q 1 >= p 1 >= or ] [ n ]
    [ 0 n [ q n p _binomial-test ] _bisect ]
  } cond ;

\ ---- Poisson ----

: _check-lambda ( lambda:any -- )
  lambda 0 1000000 "the mean" _in-range ;

: poisson-pmf ( k:any lambda:any -- any )
  "The probability of exactly k events when the mean number is lambda; 0 when k is not a whole number of 0 or more." doc
  "Statistics" category
  lambda _check-lambda
  {
    [ k 0 < k whole? not or ] [ 0 ]
    [ lambda 0 = ] [ k 0 = [ 1 ] [ 0 ] if ]
    [
      "the Poisson probability" { lambda } need-approx
      k math:>num lambda math:>num statspecial:dpois
    ]
  } cond ;

: _poisson-pair ( k:int lambda:num -- list )
  k 1 + int>num lambda statspecial:gamma-pq :> g
  { g 1 nth g 0 nth } ;

: _poisson-side ( k:any lambda:any side:int below:int -- any )
  lambda _check-lambda
  {
    [ k 0 < ] [ below ]
    [ lambda 0 = ] [ 1 below - ]
    [
      "the Poisson probability" { lambda } need-approx
      k floor-int lambda math:>num _poisson-pair side nth
    ]
  } cond ;

: poisson-cdf ( k:any lambda:any -- any )
  "The probability of at most k events." doc
  "Statistics" category
  k lambda 0 0 _poisson-side ;

: poisson-sf ( k:any lambda:any -- any )
  "The probability of more than k events." doc
  "Statistics" category
  k lambda 1 1 _poisson-side ;

: _poisson-test ( k:int q:any lambda:num -- bool )
  k lambda _poisson-pair q _reached ;

: _poisson-search ( q:any lambda:num -- int )
  lambda lambda sqrt 40.0 * + 60.0 + floor :> top
  0 top [ q lambda _poisson-test ] _bisect ;

: poisson-quantile ( q:any lambda:any -- int )
  "The least number of events k with probability of at most k at or above q, q below 1." doc
  "Statistics" category
  lambda _check-lambda
  q _probability
  {
    [ q 0 = lambda 0 = or ] [ 0 ]
    [ q 1 >= ] [ "the quantile of probability 1 is infinite" fail-range 0 ]
    [
      "the Poisson quantile" { q lambda } need-approx
      q lambda math:>num _poisson-search
    ]
  } cond ;

\ ---- confidence intervals: { lower upper } ----

\ The z that leaves (1 - level) / 2 in each tail.
: _z-two-sided ( level:any -- num )
  1 level - 2 ratio math:>num :> tail
  tail _upper-quantile ;

: _check-level ( level:any -- )
  level 0 <= level 1 >= or [ "the confidence level must be above 0 and below 1" fail-range ] when ;

: _around ( m:any h:num -- list )
  m math:>num :> c
  { c h - c h + } ;

: mean-interval-z ( xs:list level:any sigma:any -- list )
  "The interval for a mean when the population standard deviation sigma is known: mean -+ z sigma / sqrt(n)." doc
  "Statistics" category
  level _check-level
  sigma "the standard deviation" _positive
  xs stat:mean :> m
  "a z interval" { m } need-approx
  level _z-two-sided sigma math:>num * xs len int>num sqrt / :> h
  m h _around ;

: _t-interval ( m:any v:any n:int level:any -- list )
  "a t interval" { m v level } need-approx
  1 level - 2 ratio math:>num n 1 - int>num _t-positive v math:>num n int>num / sqrt * :> h
  m h _around ;

: mean-interval-t ( xs:list level:any -- list )
  "The interval for a mean with unknown variance: mean -+ t(n - 1) s / sqrt(n), two values at least. Data with no spread give the mean twice, exactly." doc
  "Statistics" category
  level _check-level
  xs "sample" stat:variance :> v
  xs stat:mean :> m
  v 0 = [ { m m } ] [ m v xs len level _t-interval ] if ;

: _wilson ( k:int n:int level:any -- list )
  level _z-two-sided :> z
  k int>num n int>num / :> p
  z z * n int>num / :> c
  c 1.0 + :> d
  c 0.5 * p + d / :> centre
  p 1.0 p - * n int>num / c 0.25 * n int>num / + sqrt z * d / :> h
  { k 0 = [ 0.0 ] [ centre h - ] if k n = [ 1.0 ] [ centre h + ] if } ;

: _beta-density ( x:num a:num b:num -- num )
  a b + :> n
  a n x 1.0 x - statspecial:dbinom a * b * n / x 1.0 x - * / ;

\ The x with I_x(a, b) = s, for the lower tail s; rising is false for the upper tail 1 - I.
: _beta-root ( s:num a:num b:num rising:bool -- num )
  rising [ 0 ] [ 1 ] if :> side
  s a a b + / 1.0 [ :> x a b x 1.0 x - statspecial:beta-pq side nth ] [ a b _beta-density ] rising _solve ;

: _clopper ( k:int n:int level:any -- list )
  1 level - 2 ratio math:>num :> tail
  k 0 = [ 0.0 ] [ tail k int>num n k - 1 + int>num true _beta-root ] if :> lo
  k n = [ 1.0 ] [ tail k 1 + int>num n k - int>num false _beta-root ] if :> hi
  { lo hi } ;

: proportion-interval ( k:int n:int level:any method:str -- list )
  "The interval for a proportion from k successes in n trials: method wilson (the score interval of Wilson, 1927) or clopper-pearson (the exact binomial interval, by beta quantiles)." doc
  "Statistics" category
  n 1 1000000 "the number of trials" _in-range
  k 0 n "the number of successes" _in-range
  level _check-level
  "a proportion interval" { level } need-approx
  method "wilson" = [ k n level _wilson ] [ k n level _clopper ] if ;
