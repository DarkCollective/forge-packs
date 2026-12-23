\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ fieldexpr: the expressions the fields pack reads. A text is cut into tokens, the tokens are put into postfix order
\ (the shunting-yard method, so that no depth of parentheses costs any recursion) and the postfix list is evaluated
\ in one of three rings, told by a record:
\   { ring "p"     p }           the integers modulo the prime p, a value is an int
\   { ring "poly"  p }           the polynomials over GF(p), a value is a coefficient list (fieldpoly)
\   { ring "field" p  f }        GF(p^n) with the reducing polynomial f, a value is a coefficient list
\ A token is { kind value }: "num" and "hex" (int), "list" (the coefficients, constant first), "x", "op" (the symbol),
\ and, in postfix order only, "neg" and "pow" (the exponent). Internal.
IN: fieldexpr

USING: fieldnum fieldpoly ;

: _fail ( what:str -- )
  "cannot read the expression: " what cat fail-coerce ;

\ ---- tokens ----

: _digit? ( c:int -- bool )
  c 48 57 between? ;

: _alnum? ( c:int -- bool )
  c _digit? c 65 90 between? or c 97 122 between? or c 95 = or ;

: _end ( cs:list i:int pred:quot -- int )
  i [ dup cs len < [ dup cs swap nth pred call ] [ false ] if ] [ 1 + ] while ;

: _close ( cs:list i:int c:int what:str -- int )
  i [ dup cs len < [ dup cs swap nth c <> ] [ false ] if ] [ 1 + ] while
  dup cs len >= [ what " is not closed" cat _fail ] when ;

: _hex-digits ( body:str -- int )
  body strip-space lower :> b
  b "0x" starts-with? [ b 2 b len slice ] [ b ] if :> h
  [ h str>codes [ hex-digit? ] all? h len 0 > and ] [ drop false ] try
  [ h len 600 > [ "a number in the expression is too long" fail-range ] when h 16 str>int-radix ]
  [ "{ } holds a hexadecimal value, such as {57}" _fail 0 ] if ;

: _coefficients ( body:str -- list )
  body "," split " " join " " split [ len 0 > ] filter :> ws
  ws len 65 > [ "a coefficient list has at most 65 entries" fail-range ] when
  ws [ "a coefficient" number ] map rev ;

: _literal ( s:str -- )
  s lower "0x" starts-with?
  [ { "hex" s "a number" number } ] [ { "num" s "a number" number } ] if emit ;

: _symbol ( c:int ch:str -- )
  {
    [ ch "+-*/^()" swap index-of 0 >= ] [ { "op" ch } emit ]
    [ c 183 = c 215 = or c 8226 = or c 8901 = or ] [ { "op" "*" } emit ]
    [ c 8722 = ] [ { "op" "-" } emit ]
    [ "unexpected character " ch cat _fail ]
  } cond ;

\ A number: 0x and hex digits, or decimal digits alone, so that 2x reads as 2 times x.
: _number-end ( s:str cs:list i:int -- int )
  s i i 2 + s len min slice lower "0x" =
  [ cs i [ _alnum? ] _end ] [ cs i [ dup _digit? swap 95 = or ] _end ] if ;

: _number-token ( s:str cs:list i:int -- int )
  s cs i _number-end :> j
  s i j slice _literal
  j ;

: _byte-token ( s:str cs:list i:int -- int )
  cs i 125 "{" _close :> j
  { "byte" s i 1 + j slice _hex-digits } emit
  j 1 + ;

: _list-token ( s:str cs:list i:int -- int )
  cs i 93 "[" _close :> j
  { "list" s i 1 + j slice _coefficients } emit
  j 1 + ;

\ Emit the token that starts at i and return the index after it.
: _token ( s:str cs:list i:int -- int )
  cs i nth :> c
  s i i 1 + slice :> ch
  {
    [ c space? ] [ i 1 + ]
    [ c _digit? ] [ s cs i _number-token ]
    [ c 120 = ] [ { "x" 0 } emit i 1 + ]
    [ c 123 = ] [ s cs i _byte-token ]
    [ c 91 = ] [ s cs i _list-token ]
    [ c ch _symbol i 1 + ]
  } cond ;

: tokens ( s:str -- list )
  "The tokens of an expression of at most 4000 characters and 500 tokens." doc
  "Finite fields" category
  s len 4000 > [ "the expression is too long (at most 4000 characters)" fail-range ] when
  s str>codes :> cs
  [ 0 [ dup cs len < ] [ :> i s cs i _token ] while drop ] collect :> ts
  ts len 500 > [ "the expression has too many tokens (at most 500)" fail-range ] when
  ts ;

\ ---- postfix order ----

: _is? ( t:list kind:str value:str -- bool )
  t 0 nth kind = [ t 1 nth value = ] [ false ] if ;

: _tok? ( ts:list i:int value:str -- bool )
  i ts len < [ ts i nth "op" value _is? ] [ false ] if ;

: _prec ( op:str -- int )
  op {
    "(" [ 0 ]
    "+" [ 1 ]
    "-" [ 1 ]
    "neg" [ 3 ]
    [ 2 ]
  } case ;

: _emit-op ( op:str -- )
  op "neg" = [ { "neg" 0 } ] [ { "op" op } ] if emit ;

: _top-at-least? ( ops:list level:int -- bool )
  ops len 0 > [ ops last _prec level >= ] [ false ] if ;

\ Pop to the output every waiting operator that binds at least as tightly as level.
: _unwind ( ops:list level:int -- list )
  ops [ dup level _top-at-least? ] [ dup last _emit-op 0 over len 1 - slice ] while ;

: _operand ( t:list ops:list -- bool list )
  t 0 nth :> k
  {
    [ k "op" <> ] [ t emit false ops ]
    [ t "op" "(" _is? ] [ true ops "(" append ]
    [ t "op" "-" _is? ] [ true ops "neg" append ]
    [ t "op" "+" _is? ] [ true ops ]
    [ "a number, x or ( is expected before " t 1 nth cat _fail true ops ]
  } cond ;

: _paren-close ( ops:list -- list )
  ops 1 _unwind :> rest
  rest len 0 = [ "there is a ) with no (" _fail ] when
  rest 0 rest len 1 - slice ;

: _whole-at ( ts:list i:int -- int )
  i ts len < [ ts i nth 0 nth { "num" "hex" } swap contains? ] [ false ] if
  not [ "after ^ comes a whole number, such as ^3 or ^-1" _fail ] when
  ts i nth 1 nth ;

\ The exponent after the ^ at i: emit it, and return the index after it.
: _exponent ( ts:list i:int -- int )
  ts i 1 + "(" _tok? :> paren
  i 1 + paren [ 1 + ] when :> j
  ts j "-" _tok? :> minus
  j minus [ 1 + ] when :> k
  ts k _whole-at :> e
  k 1 + :> after
  paren ts after ")" _tok? not and [ "the ( after ^ is not closed" _fail ] when
  { "pow" e minus [ neg ] when } emit
  paren [ after 1 + ] [ after ] if :> next
  ts next "^" _tok? [ "write (x^2)^3 or x^6, not a chain of ^" _fail ] when
  next ;

: _binary ( op:str ops:list -- list )
  ops op _prec _unwind op append ;

\ One token in the place where an operator is expected: { index expect-operand operators }.
: _operator ( ts:list i:int ops:list -- int bool list )
  ts i nth :> t
  {
    [ t 0 nth "x" = t "op" "(" _is? or ] [ i true "*" ops _binary ]
    [ t 0 nth "op" <> ] [ "an operator is missing" _fail i false ops ]
    [ t 1 nth ")" = ] [ i 1 + false ops _paren-close ]
    [ t 1 nth "^" = ] [ ts i _exponent false ops ]
    [ i 1 + true t 1 nth ops _binary ]
  } cond ;

: _next ( ts:list st:list -- list )
  st 0 nth :> i
  st 2 nth :> ops
  st 1 nth [ ts i nth ops _operand :> o :> e { i 1 + e o } ]
  [ ts i ops _operator :> o :> e :> j { j e o } ] if ;

: _shunt ( ts:list -- )
  ts len 0 = [ "the expression is empty" fail-coerce ] when
  { 0 true { } } [ dup 0 nth ts len < ] [ ts swap _next ] while :> st
  st 1 nth [ "it ends too soon" _fail ] when
  st 2 nth 1 _unwind len 0 > [ "a ( is not closed" _fail ] when ;

: postfix ( s:str -- list )
  "The expression in postfix order, ready to evaluate. Text that is not an expression is E_COERCE." doc
  "Finite fields" category
  s tokens :> ts
  [ ts _shunt ] collect ;

\ ---- evaluation ----

: _ring ( c:record -- str )
  c "ring" get ;

: _p ( c:record -- int )
  c "p" get ;

: _capped ( a:list -- list )
  a len 65 > [ "a polynomial here has degree at most 64" fail-range ] when
  a ;

: _reduced ( a:list c:record -- list )
  c _ring "field" = [ a c "f" get c _p rem ] [ a _capped ] if ;

: _bit-list ( v:int c:record -- list )
  v 2 int>str-radix str>codes rev [ 48 - ] map trim c _reduced ;

: _constant ( v:int c:record -- any )
  c _ring "p" = [ v c _p mod ] [ { v } c _p from-ints ] if ;

: _bits-value ( v:int kind:str c:record -- any )
  c _ring "p" <> c _p 2 = and :> binary
  {
    [ binary ] [ v c _bit-list ]
    [ kind "hex" = ] [ v c _constant ]
    [ "{ } bytes are elements of a field of characteristic 2, such as GF(2^8)" fail-coerce 0 ]
  } cond ;

: _variable ( c:record -- any )
  c _ring "p" = [ "there is no x here: the value is a number modulo p" fail-coerce ] when
  { 0 1 } c _reduced ;

: _listed ( cs:list c:record -- any )
  c _ring "p" = [ "a coefficient list is not a number modulo p" fail-coerce ] when
  cs c _p from-ints c _reduced ;

: _value ( t:list c:record -- any )
  t 1 nth :> v
  t 0 nth {
    "num" [ v c _constant ]
    "x" [ c _variable ]
    "list" [ v c _listed ]
    [ v t 0 nth c _bits-value ]
  } case ;

: _quotient ( a:any b:any c:record -- any )
  c _p :> p
  c _ring {
    "p" [ b 0 = [ "division by zero: 0 has no inverse" fail-range ] when a b p invmod * p mod ]
    "field" [ a b c "f" get p inverse c "f" get p mulmod ]
    [ b len 1 <> [ "a polynomial can be divided here by a nonzero constant only: use poly-divmod" fail-range ] when
      a b 0 nth p invmod p scale ]
  } case ;

: _sum ( a:any b:any c:record -- any )
  c _ring "p" = [ a b + c _p mod ] [ a b c _p add ] if ;

: _difference ( a:any b:any c:record -- any )
  c _ring "p" = [ a b - c _p mod ] [ a b c _p sub ] if ;

: _product ( a:any b:any c:record -- any )
  c _ring {
    "p" [ a b * c _p mod ]
    "field" [ a b c "f" get c _p mulmod ]
    [ a b c _p mul _capped ]
  } case ;

: _apply ( a:any b:any op:str c:record -- any )
  op {
    "+" [ a b c _sum ]
    "-" [ a b c _difference ]
    "*" [ a b c _product ]
    [ a b c _quotient ]
  } case ;

: apply-op ( a:any b:any op:str c:record -- any )
  "a op b in the ring c, op one of + - * /." doc
  "Finite fields" category
  a b op c _apply ;

: _negated ( a:any c:record -- any )
  c _ring "p" = [ a neg c _p mod ] [ { } a c _p sub ] if ;

: _power-p ( a:int e:int p:int -- int )
  e 0 >= [ a e p powmod ] [
    a 0 = [ "0 has no inverse, so no negative power" fail-range ] when
    a p invmod e neg p powmod
  ] if ;

\ In GF(p^n) a nonzero element has a^(q-1) = 1, so the exponent is taken modulo q - 1.
: _power-field ( a:list e:int c:record -- list )
  c _p :> p
  c "f" get :> f
  p f deg pow 1 - :> order
  a len 0 = [
    e 0 < [ "0 has no inverse, so no negative power" fail-range ] when
    e 0 = [ { 1 } ] [ { } ] if
  ] [ a e order mod f p pow-mod ] if ;

: _power-poly ( a:list e:int c:record -- list )
  e 0 < e 64 > or [ "a polynomial is raised to a power from 0 to 64 here" fail-range ] when
  a deg e * 64 > [ "a polynomial here has degree at most 64" fail-range ] when
  0 e range { 1 } [ drop a c _p mul ] reduce ;

: power ( a:any e:int c:record -- any )
  "a to the power e in the ring c." doc
  "Finite fields" category
  e bits 4096 > [ "an exponent has at most 4096 bits" fail-range ] when
  c _ring {
    "p" [ a e c _p _power-p ]
    "field" [ a e c _power-field ]
    [ a e c _power-poly ]
  } case ;

: _run-op ( st:list t:list c:record -- list )
  st len :> n
  t 0 nth {
    "neg" [ st 0 n 1 - slice st last c _negated append ]
    "pow" [ st 0 n 1 - slice st last t 1 nth c power append ]
    "op" [ st 0 n 2 - slice st n 2 - nth st last t 1 nth c _apply append ]
    [ st t c _value append ]
  } case ;

: evaluate ( s:str c:record -- any )
  "The value of the expression s in the ring c." doc
  "Finite fields" category
  s postfix { } [ c _run-op ] reduce 0 nth ;
