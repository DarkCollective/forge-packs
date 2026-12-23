\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ statdata: what the other vocabularies of the statistics pack share: reading numbers from text exactly, writing them,
\ exact division and square roots, and the rule for math.mode (MATH.md section 5.5 and MD10): a result with no exact
\ form is E_RANGE in exact mode and a num in approx mode; a num among the operands makes the result a num anyway.
\ Internal.
IN: statdata

\ ---- exactness ----

: exact-all? ( xs:list -- bool )
  "Whether every number of the list is exact (an int or a fraction)." doc
  "Statistics" category
  xs [ math:exact? ] all? ;

: need-approx ( what:str args:list -- )
  "For a result with no exact form: E_RANGE, naming the option \"Exact or approximate\" (math.mode), unless the mode is approx or an argument is a num." doc
  "Statistics" category
  math:mode "approx" = not args exact-all? and
  [ what " has no exact result: set the option \"Exact or approximate\" (math.mode) to approx" cat fail-range ] when ;

: ratio ( a:any b:any -- any )
  "a / b: the exact quotient of two exact numbers, else the float one." doc
  "Statistics" category
  a math:exact? b math:exact? and [ a b rat:ratio ] [ a math:>num b math:>num / ] if ;

: half ( -- any )
  "The exact fraction 1/2." doc
  "Statistics" category
  1 2 rat:make ;

: _isqrt ( n:int -- int )
  n 2 < [ n ] [
    1 n 2 int>str-radix len 1 + 2 div shl
    [ dup n over div + 2 div over < ] [ dup n swap div + 2 div ] while
  ] if ;

: _root-exact ( x:any -- any bool )
  x rat:num :> n
  x rat:den :> d
  n _isqrt :> rn
  d _isqrt :> rd
  rn rn * n = rd rd * d = and [ rn rd rat:make true ] [ x false ] if ;

: _root-approx ( x:any what:str -- num )
  what { x } need-approx
  x math:>num sqrt ;

: root ( x:any what:str -- any )
  "The square root of a number of 0 or more: exact when x is the square of a fraction, else as the option \"Exact or approximate\" (math.mode) is set (what names the result in the message)." doc
  "Statistics" category
  x math:exact? [ x _root-exact [ ] [ what _root-approx ] if ] [ x sqrt ] if ;

: floor-int ( x:any -- int )
  "The largest integer that is not above x." doc
  "Statistics" category
  x math:exact? x type "num" <> and [ x rat:num x rat:den div ] [ x floor ] if ;

: whole? ( x:any -- bool )
  "Whether x has no fractional part." doc
  "Statistics" category
  x floor-int x = ;

\ ---- reading numbers ----

: _bad ( t:str -- )
  "not a number: " t len 40 > [ t 0 40 slice "..." cat ] [ t ] if cat fail-coerce ;

: _unsign ( s:str -- bool str )
  s len 0 > [ s 0 1 slice ] [ "" ] if :> c
  {
    [ c "-" = ] [ true s 1 s len slice ]
    [ c "+" = ] [ false s 1 s len slice ]
    [ false s ]
  } cond ;

\ str>int checks the digits; the only sign it takes, a leading -, is refused here.
: _natural ( s:str t:str -- int )
  s "-" starts-with? [ t _bad ] when
  [ s str>int ] [ drop t _bad 0 ] try ;

: _fraction ( num:str den:str t:str -- any )
  num _unsign :> rest :> minus
  rest t _natural minus [ neg ] when
  den t _natural :> d
  d 0 = [ t _bad ] when
  d rat:make ;

\ The mantissa: digits with at most one point, one digit at least. ( -- m places )
: _mantissa ( s:str t:str -- int int )
  s "." split :> parts
  parts len 2 > [ t _bad ] when
  parts len 2 = [ parts 1 nth ] [ "" ] if :> fp
  parts 0 nth fp cat t _natural fp len ;

: _exponent ( s:str t:str -- int )
  s _unsign :> rest :> minus
  rest t _natural :> e
  e 1000 > [ "the exponent of a number must be between -1000 and 1000" fail-range ] when
  e minus [ neg ] when ;

: _scaled ( m:int places:int -- any )
  places 0 <= [ m 10 places neg pow * ] [ m 10 places pow rat:make ] if ;

: _decimal ( s:str t:str -- any )
  s lower "e" split :> parts
  parts len 2 > [ t _bad ] when
  parts len 2 = [ parts 1 nth t _exponent ] [ 0 ] if :> e
  parts 0 nth _unsign :> rest :> minus
  rest t _mantissa :> places :> m
  minus [ m neg ] [ m ] if places e - _scaled ;

: _number-slow ( t:str -- any )
  t "/" split :> parts
  {
    [ parts len 1 = ] [ t t _decimal ]
    [ parts len 2 = ] [ parts 0 nth parts 1 nth t _fraction ]
    [ t _bad 0 ]
  } cond ;

\ A plain decimal such as -12.5, the common form of measured data, without the full parser. str>int checks the digits:
\ anything else (an exponent, a + sign, a second sign) goes the slow way.
: _plain ( parts:list -- any )
  parts 0 nth parts 1 nth cat str>int 10 parts 1 nth len pow rat:make ;

: _number-other ( t:str -- any )
  t "." split :> parts
  parts len 2 = [ [ parts _plain ] [ drop t _number-slow ] try ] [ t _number-slow ] if ;

: number ( t:str -- any )
  "One number written as an integer, a fraction n/d or a decimal (with an exponent if wanted), read exactly. Anything else is E_COERCE." doc
  "Statistics" category
  [ t str>int ] [ drop t _number-other ] try ;

\ The text with commas, tabs and carriage returns turned into spaces.
: _spaced ( text:str -- str )
  text "," split " " join "\t" split " " join "\r" split " " join ;

: _tokens ( line:str -- list )
  line " " split [ len 0 > ] filter ;

: numbers ( text:str -- list )
  "The numbers of a text, separated by commas, spaces, tabs or line breaks." doc
  "Statistics" category
  text _spaced "\n" split " " join _tokens [ number ] map ;

: one ( text:str what:str -- any )
  "The one number of a text; none, or more than one, is E_COERCE naming what." doc
  "Statistics" category
  text numbers :> xs
  xs len 1 <> [ what " must be one number" cat fail-coerce ] when
  xs 0 nth ;

: rows ( text:str -- list )
  "The lines of a text that hold numbers, each a list of numbers." doc
  "Statistics" category
  text _spaced "\n" split [ _tokens [ number ] map ] map [ len 0 > ] filter ;

: _check-pair ( row:list -- list )
  row len 2 <> [ "every line must hold two numbers, x and y" fail-coerce ] when
  row ;

: pairs ( text:str -- list )
  "Two-column data, one x y pair per line, as { xs ys }." doc
  "Statistics" category
  text rows [ _check-pair ] map :> r
  { r [ 0 nth ] map r [ 1 nth ] map } ;

\ ---- writing numbers ----

: show ( x:any -- str )
  "The text of a number: an integer, n/d, or a decimal num." doc
  "Statistics" category
  x type "ext" = [ x ext>text ] [ x value:to-text ] if ;

: show-lines ( xs:list -- str )
  "The numbers, one per line." doc
  "Statistics" category
  xs [ show ] map "\n" join ;

\ ---- order ----

: _lcm ( a:int b:int -- int )
  a b gcd :> g
  a g div b * ;

: _sort-exact ( xs:list -- list )
  xs 1 [ rat:den _lcm ] reduce :> l
  xs [ :> x x rat:num l x rat:den div * ] sort-by ;

: sorted ( xs:list -- list )
  "The numbers in ascending order, fractions included." doc
  "Statistics" category
  xs exact-all? [ xs _sort-exact ] [ xs [ math:>num ] sort-by ] if ;
