\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ fieldnum: what the other vocabularies of the fields pack share: reading whole numbers from text, the check that a modulus
\ is a prime, and factoring a small number. Internal.
IN: fieldnum

: bits ( n:int -- int )
  "The number of bits of the absolute value of n (1 for 0)." doc
  "Finite fields" category
  n abs 2 int>str-radix len ;

: _bad ( t:str what:str -- )
  what " must be a whole number (decimal, or hex with 0x), not " cat t util:shorten cat fail-coerce ;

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

: prime-modulus ( t:str maxbits:int -- int )
  "The modulus p read from text: a prime of at most maxbits bits. A number below 2, a composite number or a larger one is E_RANGE." doc
  "Finite fields" category
  t "the modulus p" number :> p
  p 2 < [ "the modulus p must be a prime, so 2 or more" fail-range ] when
  p bits maxbits > [ "the modulus p is too large here: at most " maxbits int>str cat " bits" cat fail-range ] when
  p util:prime? not [ "the modulus " p int>str util:shorten cat " is not prime (it is composite), so this is not a field" cat fail-range ] when
  p ;

: _divides-out ( n:int d:int -- int )
  n [ dup d mod 0 = ] [ d div ] while ;

: _factor-step ( n:int d:int -- int int )
  n d mod 0 = [ d emit n d _divides-out ] [ n ] if d d 2 = [ 1 + ] [ 2 + ] if ;

: factors ( n:int -- list )
  "The distinct prime factors of n (1 or more), ascending, by trial division; meant for n up to 2^32." doc
  "Finite fields" category
  [ n 2 [ dup2 dup * >= ] [ _factor-step ] while drop dup 1 > [ emit ] [ drop ] if ] collect ;
