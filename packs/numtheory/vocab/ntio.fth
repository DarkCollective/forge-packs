\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ ntio: what the other vocabularies of the numtheory pack share: reading integers and fractions from text, with limits
\ on their size, the integer square root and the text of a term such as -3t. Internal.
IN: ntio

: _short ( t:str -- str )
  t len 40 > [ t 0 40 slice "..." cat ] [ t ] if ;

: trim ( s:str -- str )
  "The text without white space at either end." doc
  "Number theory" category
  s [ space? ] trim-start [ space? ] trim-end ;

\ Whether the text is an optional minus sign and then digits only.
: _integer-text? ( t:str -- bool )
  t "-" starts-with? [ t 1 t len slice ] [ t ] if :> body
  body len 0 > [ body str>codes [ 48 57 between? not ] filter len 0 = ] [ false ] if ;

\ One integer of at most max digits: other text is E_COERCE, a longer number E_RANGE.
: integer ( text:str max:int what:str -- int )
  "One integer of at most max digits: other text is E_COERCE, a longer number E_RANGE." doc
  "Number theory" category
  text trim :> t
  t _integer-text? not [ what " must be an integer, not \"" cat t _short cat "\"" cat fail-coerce ] when
  t len t "-" starts-with? [ 1 - ] when max >
  [ what " has more than " cat max int>str cat " digits, the limit of this operation" cat fail-range ] when
  t str>int ;

\ The words of a text separated by white space and commas.
: tokens ( text:str -- list )
  "The words of a text separated by white space and commas." doc
  "Number theory" category
  text "," split " " join "\t" split " " join "\r" split " " join "\n" split " " join " " split [ len 0 > ] filter ;

\ The lines of a text that are not blank.
: lines ( text:str -- list )
  "The lines of a text that are not blank." doc
  "Number theory" category
  text "\n" split [ trim ] map [ len 0 > ] filter ;

: _reduced ( n:int d:int -- list )
  n d gcd :> g
  { n g div d g div } ;

: _ratio-of ( parts:list max:int what:str -- list )
  parts 1 nth max what integer :> d
  d 0 <= [ "the denominator of " what cat " must be 1 or more" cat fail-range ] when
  parts 0 nth max what integer d _reduced ;

\ A decimal such as -3.14 as { numerator denominator }.
: _decimal-of ( t:str max:int what:str -- list )
  t "." split :> parts
  parts len 2 <> [ what " is not a number: \"" cat t _short cat "\"" cat fail-coerce ] when
  parts 1 nth :> fp
  fp _integer-text? not fp "-" starts-with? or
  [ what " is not a number: \"" cat t _short cat "\"" cat fail-coerce ] when
  parts 0 nth fp cat max what integer
  10 fp len pow _reduced ;

\ A rational as { numerator denominator } in lowest terms, the denominator positive: an integer, n/d or a decimal.
: rational ( text:str max:int what:str -- list )
  "A rational as { numerator denominator } in lowest terms: an integer, n/d or a decimal." doc
  "Number theory" category
  text trim :> t
  t "/" split :> parts
  {
    [ parts len 2 = ] [ parts max what _ratio-of ]
    [ parts len 2 > ] [ what " has more than one /" cat fail-coerce { } ]
    [ t "." split len 1 > ] [ t max what _decimal-of ]
    [ { t max what integer 1 } ]
  } cond ;

\ The largest r with r * r <= n, for n of 0 or more, by Newton's method.
: isqrt ( n:int -- int )
  "The largest r with r * r <= n, for n of 0 or more." doc
  "Number theory" category
  n 2 < [ n ] [
    1 n 2 int>str-radix len 1 + 2 div shl
    [ dup n over div + 2 div over < ] [ dup n swap div + 2 div ] while
  ] if ;

: square? ( n:int -- bool )
  "Whether n is the square of an integer." doc
  "Number theory" category
  n 0 < [ false ] [ n isqrt dup * n = ] if ;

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
