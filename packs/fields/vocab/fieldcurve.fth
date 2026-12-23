\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ fieldcurve: the group of an elliptic curve y^2 = x^3 + a x + b over GF(p), p above 3. A point is { x y } or, for the
\ point at infinity (the neutral element, written O), the empty list. A curve is a record { p a b }. Affine coordinates
\ and one inversion for each step: simple to follow, and not constant time. Internal.
IN: fieldcurve

USING: fieldnum ;

: curve ( p:int a:int b:int -- record )
  "The curve y^2 = x^3 + ax + b over GF(p); a and b are reduced mod p. p must be above 3 and the curve non-singular (4a^3 + 27b^2 not 0 mod p), else E_RANGE." doc
  "Finite fields" category
  p 3 <= [ "the curve needs a prime p above 3" fail-range ] when
  a p mod :> ra
  b p mod :> rb
  4 ra * ra * ra * 27 rb * rb * + p mod 0 =
  [ "the curve is singular (4a^3 + 27b^2 is 0 mod p), so it has no group" fail-range ] when
  { { "p" p } { "a" ra } { "b" rb } } >record ;

: _rhs ( x:int c:record -- int )
  x x * x * c "a" get x * + c "b" get + c "p" get mod ;

: on-curve? ( pt:list c:record -- bool )
  "Whether the point is on the curve; O always is." doc
  "Finite fields" category
  pt len 0 = [ true ] [ pt 1 nth dup * c "p" get mod pt 0 nth c _rhs = ] if ;

: point-negate ( pt:list c:record -- list )
  "The opposite point (x, -y); -O is O." doc
  "Finite fields" category
  pt len 0 = [ { } ] [ { pt 0 nth pt 1 nth neg c "p" get mod } ] if ;

\ The third point of the line with the slope m through (x1, y1) and a point with the x coordinate x2, mirrored.
: _third ( m:int x1:int y1:int x2:int p:int -- list )
  m m * x1 - x2 - p mod :> x3
  { x3 m x1 x3 - * y1 - p mod } ;

: point-double ( pt:list c:record -- list )
  "2P." doc
  "Finite fields" category
  c "p" get :> p
  pt len 0 = [ { } ] [
    pt 1 nth 0 = [ { } ] [
      pt 0 nth :> x
      pt 1 nth :> y
      3 x * x * c "a" get + 2 y * p invmod * p mod x y x p _third
    ] if
  ] if ;

: _add-affine ( p1:list p2:list c:record -- list )
  c "p" get :> p
  p1 0 nth :> x1
  p1 1 nth :> y1
  p2 0 nth :> x2
  p2 1 nth :> y2
  x1 x2 = [
    y1 y2 + p mod 0 = [ { } ] [ p1 c point-double ] if
  ] [ y2 y1 - x2 x1 - p invmod * p mod x1 y1 x2 p _third ] if ;

: point-add ( p1:list p2:list c:record -- list )
  "P + Q." doc
  "Finite fields" category
  {
    [ p1 len 0 = ] [ p2 ]
    [ p2 len 0 = ] [ p1 ]
    [ p1 p2 c _add-affine ]
  } cond ;

: _ladder ( r:list bit:int pt:list c:record -- list )
  r c point-double :> d
  bit 49 = [ d pt c point-add ] [ d ] if ;

: point-multiply ( pt:list k:int c:record -- list )
  "kP by doubling and adding from the highest bit; a negative k gives the opposite of |k|P, and 0 gives O." doc
  "Finite fields" category
  k abs 2 int>str-radix str>codes { } [ pt c _ladder ] reduce :> r
  k 0 < [ r c point-negate ] [ r ] if ;

\ The number of solutions y of y^2 = v, by Euler's criterion.
: _roots-count ( v:int p:int -- int )
  v 0 = [ 1 ] [ v p 1 - 2 div p powmod 1 = [ 2 ] [ 0 ] if ] if ;

: point-count ( c:record -- int )
  "The number of points, O included, by trying every x; meant for p up to 50000." doc
  "Finite fields" category
  c "p" get :> p
  0 p range 1 [ c _rhs p _roots-count + ] reduce ;

: _points-at ( x:int squares:list c:record -- )
  c "p" get :> p
  squares x c _rhs index-of :> y
  y 0 >= [
    { x y } emit
    y 0 > [ { x p y - } emit ] when
  ] when ;

: point-list ( c:record -- list )
  "Every point, O first, then by x and y; meant for p up to 1000." doc
  "Finite fields" category
  c "p" get :> p
  0 p 1 - 2 div 1 + range [ dup * p mod ] map :> squares
  [ { } emit 0 p range [ squares c _points-at ] each ] collect ;

\ Remove the prime q from n while (n / q) P is still O.
: _strip ( n:int q:int pt:list c:record -- int )
  n q mod 0 = [ pt n q div c point-multiply len 0 = ] [ false ] if
  [ n q div q pt c recurse ] [ n ] if ;

: point-order ( pt:list c:record -- int )
  "The order of the point: the smallest n above 0 with nP = O, a divisor of the number of points." doc
  "Finite fields" category
  c point-count :> total
  total factors total [ pt c _strip ] reduce ;
