\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ ntio: what the other vocabularies of the numtheory pack share: reading integers and fractions from text, with limits
\ on their size, and the text of a term such as -3t. Internal.
IN: ntio

\ Whether the text is an optional minus sign and then digits only.
: _integer-text? ( t:str -- bool )
  t "-" starts-with? [ t 1 t len slice ] [ t ] if :> body
  body len 0 > [ body str>codes [ 48 57 between? not ] filter len 0 = ] [ false ] if ;

: _too-long ( max:int what:str -- )
  what " has more than " cat max int>str cat " digits, the limit of this operation" cat fail-range ;

\ A leading + is allowed, but not in front of a -.
: _unplus ( t:str -- str )
  t "+" starts-with? t "+-" starts-with? not and [ t 1 t len slice ] [ t ] if ;

: integer ( text:str max:int what:str -- int )
  "One integer of at most max digits, with an optional sign: other text is E_COERCE, a longer number E_RANGE." doc
  "Number theory" category
  text util:trim-space _unplus :> t
  t _integer-text? not [ what " must be an integer, not \"" cat text util:trim-space util:shorten cat "\"" cat fail-coerce ] when
  t len t "-" starts-with? [ 1 - ] when max > [ max what _too-long ] when
  t str>int ;

: _reduced ( n:int d:int -- list )
  n d gcd :> g
  { n g div d g div } ;

: _ratio-of ( parts:list max:int what:str -- list )
  parts 1 nth util:trim-space "+" starts-with? [ "the denominator of " what cat " has no sign" cat fail-coerce ] when
  parts 1 nth max what integer :> d
  d 0 <= [ "the denominator of " what cat " must be 1 or more" cat fail-range ] when
  parts 0 nth max what integer d _reduced ;

\ A decimal such as -3.14 or 1.5e3 as { numerator denominator }. A point with no digit after it is refused.
: _decimal-of ( t:str max:int what:str -- list )
  t util:decimal-ratio :> r
  r len 0 = t "." ends-with? or [ what " is not a number: \"" cat t util:shorten cat "\"" cat fail-coerce ] when
  t lower "e" split 0 nth str>codes [ dec-digit? ] filter len max >
  r [ abs int>str len max 1 + > ] any? or [ max what _too-long ] when
  r ;

\ A rational as { numerator denominator } in lowest terms, the denominator positive: an integer, n/d or a decimal.
: rational ( text:str max:int what:str -- list )
  "A rational as { numerator denominator } in lowest terms: an integer, n/d or a decimal." doc
  "Number theory" category
  text util:trim-space :> t
  t "/" split :> parts
  {
    [ parts len 2 = ] [ parts max what _ratio-of ]
    [ parts len 2 > ] [ what " has more than one /" cat fail-coerce { } ]
    [ t "." index-of 0 >= t util:decimal-ratio len 0 > t _unplus _integer-text? not and or ] [ t max what _decimal-of ]
    [ { t max what integer 1 } ]
  } cond ;

: square? ( n:int -- bool )
  "Whether n is the square of an integer." doc
  "Number theory" category
  n 0 < [ false ] [ n util:isqrt dup * n = ] if ;

\ "3 + 5t", "3 - t" or "3": a constant and a multiple of t.
: linear-text ( x0:int k:int -- str )
  "The text of a constant plus a multiple of t." doc
  "Number theory" category
  k abs :> a
  a 1 = [ "t" ] [ a int>str "t" cat ] if :> term
  {
    [ k 0 = ] [ x0 int>str ]
    [ x0 0 = ] [ k 0 < [ "-" term cat ] [ term ] if ]
    [ x0 int>str k 0 < [ " - " ] [ " + " ] if cat term cat ]
  } cond ;
