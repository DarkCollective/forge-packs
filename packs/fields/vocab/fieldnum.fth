\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ fieldnum: what the other vocabularies of the fields pack share: reading whole numbers from text, the primality test
\ that guards every modulus, and factoring a small number. Internal.
IN: fieldnum

: bits ( n:int -- int )
  "The number of bits of the absolute value of n (1 for 0)." doc
  "Finite fields" category
  n abs 2 int>str-radix len ;

: _shown ( t:str -- str )
  t len 40 > [ t 0 40 slice "..." cat ] [ t ] if ;

: _bad ( t:str what:str -- )
  what " must be a whole number (decimal, or hex with 0x), not " cat t _shown cat fail-coerce ;

\ str>int and str>int-radix check the digits; the only sign they take is a leading -.
: _natural ( s:str t:str what:str -- int )
  s "-" starts-with? [ t what _bad ] when
  s lower "0x" starts-with?
  [ [ s 2 s len slice 16 str>int-radix ] [ drop t what _bad 0 ] try ]
  [ [ s str>int ] [ drop t what _bad 0 ] try ] if ;

: number ( t:str what:str -- int )
  "One whole number, decimal or 0x hex, with an optional sign; white space and underscores inside it are ignored. Anything else is E_COERCE; more than 1300 characters is E_RANGE." doc
  "Finite fields" category
  t len 1300 > [ what " is too long" cat fail-range ] when
  t "_" split "" join strip-space :> s
  s "-" starts-with? [ s 1 s len slice t what _natural neg ] [
    s "+" starts-with? [ s 1 s len slice t what _natural ] [ s t what _natural ] if
  ] if ;

: _bases ( -- list )
  { 2 3 5 7 11 13 17 19 23 29 31 37 41 43 47 53 59 61 67 71 73 79 83 89 97 101 103 107 109 113 127 131 137 139 149
    151 157 163 167 173 } ;

\ True when x reaches n - 1 by squaring at most k times.
: _squarings ( x:int n:int k:int -- bool )
  x x * n mod :> y
  {
    [ k 0 <= ] [ false ]
    [ y n 1 - = ] [ true ]
    [ y n k 1 - recurse ]
  } cond ;

\ One Miller-Rabin round of n = d * 2^s + 1 with the base a: false means n is certainly composite.
: _round ( n:int d:int s:int a:int -- bool )
  a d n powmod :> x
  x 1 = x n 1 - = or [ true ] [ x n s 1 - _squarings ] if ;

: _odd-part ( m:int s:int -- int int )
  m 2 mod 0 = [ m 2 div s 1 + recurse ] [ m s ] if ;

: _miller-rabin ( n:int -- bool )
  n 1 - 0 _odd-part :> s :> d
  _bases [ :> a n d s a _round ] all? ;

: prime? ( n:int -- bool )
  "Whether n is prime, by trial division and the Miller-Rabin test with the first 40 primes as bases. The answer is the same on every call. It is proven for n below 3.3e24; above that a composite built on purpose could pass." doc
  "Finite fields" category
  {
    [ n 2 < ] [ false ]
    [ _bases n contains? ] [ true ]
    [ _bases [ n swap mod 0 = ] any? ] [ false ]
    [ n 30000 < ] [ true ]
    [ n _miller-rabin ]
  } cond ;

: prime-modulus ( t:str maxbits:int -- int )
  "The modulus p read from text: a prime of at most maxbits bits. A number below 2, a composite number or a larger one is E_RANGE." doc
  "Finite fields" category
  t "the modulus p" number :> p
  p 2 < [ "the modulus p must be a prime, so 2 or more" fail-range ] when
  p bits maxbits > [ "the modulus p is too large here: at most " maxbits int>str cat " bits" cat fail-range ] when
  p prime? not [ "the modulus " p int>str _shown cat " is not prime (it is composite), so this is not a field" cat fail-range ] when
  p ;

: _divides-out ( n:int d:int -- int )
  n [ dup d mod 0 = ] [ d div ] while ;

: _factor-step ( n:int d:int -- int int )
  n d mod 0 = [ d emit n d _divides-out ] [ n ] if d d 2 = [ 1 + ] [ 2 + ] if ;

: factors ( n:int -- list )
  "The distinct prime factors of n (1 or more), ascending, by trial division; meant for n up to 2^32." doc
  "Finite fields" category
  [ n 2 [ dup2 dup * >= ] [ _factor-step ] while drop dup 1 > [ emit ] [ drop ] if ] collect ;
