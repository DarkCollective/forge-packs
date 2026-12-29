\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ ntprime: primality and factorisation. Internal.
\
\ Primality is util:prime?, the Miller-Rabin test with the first 40 primes (2 to 173) as bases. No composite below
\ 3,317,044,064,679,887,385,961,981 passes even the first 13 of them (Sorenson and Webster, "Strong pseudoprimes to twelve
\ prime bases", Mathematics of Computation 86, 2017; OEIS A014233, term 13), so below that bound the answer is proven. At or
\ above it a number that passes is only a probable prime.
\
\ Factorisation divides by the primes below 200, then uses Brent's form of Pollard's rho method with the maps
\ y -> y * y + c, c = 1, 2, 3, ..., from the start 2, so that the same number is always factored the same way. The work
\ is bounded by a count of steps of the map; a composite cofactor that is left is E_RANGE.
IN: ntprime

: proven-limit ( -- int )
  "Below this number util:prime? proves primality." doc
  "Number theory" category
  3317044064679887385961981 ;

\ ---- Pollard rho, Brent's form ----

\ k steps of y -> y * y + c mod n.
: _advance ( y:int c:int n:int k:int -- int )
  y k [ dup * c + n mod ] times ;

\ b steps, multiplying q by x - y after each.
: _multiply ( y:int q:int x:int c:int n:int b:int -- int int )
  y q b [ swap dup * c + n mod swap over x - * n mod ] times ;

\ One batch of at most 128 steps. The state is { y q g k ys }.
: _batch ( st:list x:int c:int n:int r:int -- list )
  st 0 nth :> y
  st 3 nth :> k
  r k - 128 min :> b
  y st 1 nth x c n b _multiply :> q :> y2
  { y2 q q n gcd k b + y } ;

\ One round of length r: { y q g k ys } after at most r steps past x.
: _round-of ( y:int q:int x:int c:int n:int r:int -- list )
  { y q 1 0 y }
  [ dup 3 nth r < [ dup 2 nth 1 = ] [ false ] if ]
  [ x c n r _batch ] while ;

\ One doubling of the round length. The state is { y q g r used x ys }.
: _double ( st:list c:int n:int -- list )
  st 0 nth :> x
  st 3 nth :> r
  x c n r _advance st 1 nth x c n r _round-of :> out
  { out 0 nth out 1 nth out 2 nth r 2 * st 4 nth r + out 3 nth + x out 4 nth } ;

\ The batch overshot (g = n): step from ys one at a time to the first common factor.
: _backtrack ( ys:int x:int c:int n:int -- int )
  ys 1
  [ dup 1 = ] [ drop dup * c + n mod dup x - n gcd ] while
  swap drop ;

\ ( g used ): a factor of n found with the constant c, or 0, and the steps spent.
: _rho-c ( n:int c:int budget:int -- int int )
  { 2 1 1 1 0 2 2 }
  [ dup 2 nth 1 = [ dup 4 nth budget < ] [ false ] if ]
  [ c n _double ] while
  :> st
  st 2 nth :> g
  g n = [ st 6 nth st 5 nth c n _backtrack ] [ g ] if :> found
  found 1 = found n = or [ 0 ] [ found ] if st 4 nth ;

\ ( d used ): a proper factor of the composite n, or 0 when the budget is spent.
: _rho ( n:int budget:int -- int int )
  { 0 0 1 }
  [ dup 0 nth 0 = [ dup 1 nth budget < [ dup 2 nth 20 <= ] [ false ] if ] [ false ] if ]
  [ :> st n st 2 nth budget st 1 nth - _rho-c :> used :> d
    { d st 1 nth used + st 2 nth 1 + } ] while
  dup 0 nth swap 1 nth ;

\ ---- factorisation ----

\ The state is { m primes }: every power of p is moved from m to the list.
: _strip ( st:list p:int -- list )
  st
  [ dup 0 nth p mod 0 = ] [ :> s { s 0 nth p div s 1 nth p append } ] while ;

: _give-up ( c:int -- )
  c int>str :> t
  "the factorisation is not complete: a composite cofactor of " t len int>str cat " digits (" cat
  t len 60 > [ t 0 60 slice "..." cat ] [ t ] if cat
  ") has no factor found within the work limit" cat fail-range ;

\ c is composite: it is replaced in the queue by two proper factors.
: _split ( c:int rest:list primes:list used:int -- list )
  c ntio:square? [
    c util:isqrt :> r
    { rest r append r append primes used }
  ] [
    c 150000 used - _rho :> spent :> d
    d 0 = [ c _give-up ] when
    rest d append c d div append :> queue
    { queue primes used spent + }
  ] if ;

\ The state is { queue primes used }: one number of the queue is a prime or is split in two.
: _work ( st:list -- list )
  st 0 nth :> queue
  queue 0 nth :> c
  queue 1 queue len slice :> rest
  c util:prime? [
    st 1 nth c append :> primes
    { rest primes st 2 nth }
  ] [ c rest st 1 nth st 2 nth _split ] if ;

\ The prime factors of n (1 or more), in ascending order with repeats; none for 1.
: factors ( n:int -- list )
  "The prime factors of n (1 or more), ascending with repeats." doc
  "Number theory" category
  util:small-primes { n { } } [ _strip ] reduce :> st
  st 0 nth :> m
  { m 1 = [ { } ] [ { m } ] if st 1 nth 0 }
  [ dup 0 nth len 0 > ] [ _work ] while
  1 nth sort ;

\ { { p e } ... } for n of 1 or more.
: powers ( n:int -- list )
  "{ { p e } ... } for n of 1 or more." doc
  "Number theory" category
  n factors :> fs
  fs len :> count
  0 count range [ :> i i 0 = [ true ] [ fs i nth fs i 1 - nth <> ] if ] filter :> starts
  starts [ :> k :> at
    k 1 + starts len < [ starts k 1 + nth ] [ count ] if :> next
    { fs at nth next at - }
  ] mapi ;
