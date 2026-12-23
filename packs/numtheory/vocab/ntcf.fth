\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ ntcf: continued fractions, convergents, best rational approximation and Pell's equation. Internal.
IN: ntcf

: _term-limit ( -- int ) 10000 ;

\ The state is { n d terms }.
: _euclid-term ( st:list -- list )
  st 0 nth :> n
  st 1 nth :> d
  n d div :> a
  { d n a d * - st 2 nth a append } ;

\ The partial quotients of n/d, d above 0.
: terms ( n:int d:int -- list )
  "The partial quotients of n/d, d above 0." doc
  "Number theory" category
  { n d { } } [ dup 1 nth 0 <> ] [ _euclid-term ] while 2 nth ;

\ One step of the expansion of sqrt(r), with a0 its integer part: ( m d a ) to the next ( m d a ).
: _surd-next ( m:int d:int a:int r:int a0:int -- int int int )
  d a * m - :> m2
  r m2 m2 * - d div :> d2
  m2 d2 a0 m2 + d2 div ;

: _period-too-long ( -- )
  "the period of the continued fraction has more than " _term-limit int>str cat " terms, the limit" cat fail-range ;

\ The state is { m d a count }: emits the next term.
: _period-step ( st:list r:int a0:int -- list )
  st 0 nth st 1 nth st 2 nth r a0 _surd-next :> a :> d :> m
  st 3 nth 1 + :> count
  count _term-limit > [ _period-too-long ] when
  a emit
  { m d a count } ;

\ The period of sqrt(r), r not a square: it ends with the term 2 a0.
: period ( r:int -- list )
  "The period of the continued fraction of sqrt(r), r not a square." doc
  "Number theory" category
  r ntio:isqrt :> a0
  [ { 0 1 a0 0 } [ dup 2 nth a0 2 * <> ] [ r a0 _period-step ] while drop ] collect ;

\ The first count partial quotients of sqrt(r).
: surd-terms ( r:int count:int -- list )
  "The first count partial quotients of sqrt(r)." doc
  "Number theory" category
  r ntio:isqrt :> a0
  r ntio:square? [ { a0 } ] [
    { 0 1 a0 { a0 } }
    [ dup 3 nth len count < ]
    [ :> st st 0 nth st 1 nth st 2 nth r a0 _surd-next :> a :> d :> m { m d a st 3 nth a append } ] while
    3 nth ] if ;

\ { p q } for each prefix of the terms. The state is { p1 q1 p0 q0 out }.
: _convergent-step ( st:list a:int -- list )
  a st 0 nth * st 2 nth + :> p
  a st 1 nth * st 3 nth + :> q
  { p q st 0 nth st 1 nth st 4 nth { p q } append } ;

: convergents ( ts:list -- list )
  "{ p q } for each prefix of the partial quotients." doc
  "Number theory" category
  ts { 1 0 0 1 { } } [ _convergent-step ] reduce 4 nth ;

\ ---- best approximation ----

: _closer? ( p:int q:int c:list d:list -- bool )
  p c 1 nth * c 0 nth q * - abs d 1 nth *
  p d 1 nth * d 0 nth q * - abs c 1 nth * < ;

\ The fraction { h k } nearest to p/q with k at most limit (1 or more); of two equally near, the smaller denominator.
: best ( p:int q:int limit:int -- list )
  "The fraction { h k } nearest to p/q with k at most limit." doc
  "Number theory" category
  p q terms :> ts
  ts convergents :> cs
  cs [ 1 nth limit <= ] filter len 1 - :> i
  cs i nth :> near
  i 1 + cs len = [ near ] [
    i 0 = [ { 1 0 } ] [ cs i 1 - nth ] if :> before
    limit before 1 nth - near 1 nth div :> t
    { before 0 nth t near 0 nth * + before 1 nth t near 1 nth * + } :> semi
    t 0 > [ p q semi near _closer? ] [ false ] if [ semi ] [ near ] if
  ] if ;

\ ---- Pell's equation ----

: _checked ( x:int -- int )
  x 10 1000 pow > [ "the fundamental solution has more than 1000 digits, the limit" fail-range ] when
  x ;

\ The state is { p1 q1 p0 q0 }.
: _pell-step ( st:list a:int -- list )
  a st 0 nth * st 2 nth + _checked :> p
  a st 1 nth * st 3 nth + :> q
  { p q st 0 nth st 1 nth } ;

\ The least x, y above 0 with x^2 - n y^2 = 1, n above 1 and not a square: the convergent before the end of the
\ first period of sqrt(n), or of the second when the period is odd.
: pell ( n:int -- int int )
  "The fundamental solution x y of Pell's equation for n." doc
  "Number theory" category
  n ntio:isqrt :> a0
  n period :> ps
  ps len :> l
  l 2 mod 0 = [ l 1 - ] [ 2 l * 1 - ] if :> steps
  0 steps range { a0 1 1 0 } [ l mod ps swap nth _pell-step ] reduce
  dup 0 nth swap 1 nth ;
