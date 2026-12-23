\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ fields: the public text ops of the pack: arithmetic in GF(p) and in small GF(p^n), polynomials over GF(p) and elliptic
\ curves over GF(p), for study. Nothing here is constant time: do not use it to protect real keys. Everything is FL over
\ fieldnum, fieldpoly, fieldexpr and fieldcurve.
\
\   gfp gfp-calc
\   gfpn gfpn-field gfpn-order gfpn-table
\   poly poly-divmod poly-gcd poly-irreducible poly-roots
\   ec-check ec-negate ec-add ec-double ec-multiply ec-order ec-count ec-points
IN: fields

USING: fieldcurve fieldexpr fieldnum fieldpoly ;

\ ---- private: GF(p) ----

: _prime ( p:str -- int )
  p 2048 prime-modulus ;

: _p-ring ( ring:str p:int -- record )
  { { "ring" ring } { "p" p } } >record ;

: _words ( data:str -- list )
  data "," split " " join "\n" split " " join "\t" split " " join "\r" split " " join " " split
  [ len 0 > ] filter ;

: _lines ( data:str -- list )
  data "\n" split [ strip-space len 0 > ] filter ;

\ ---- private: GF(p^n) ----

: _degree-of ( given:list n:int p:int -- int )
  given len 0 = [
    n 0 = [ p 2 = [ 8 ] [ 2 ] if ] [ n ] if
  ] [
    n 0 <> n given deg <> and [ "n does not match the degree of the modulus" fail-range ] when
    given deg
  ] if ;

: _check-size ( p:int n:int -- )
  n 2 < n 16 > or [ "the degree n of GF(p^n) is from 2 to 16 here" fail-range ] when
  n p bits * 64 > [ "this field is too large here: n times the bit length of p is at most 64" fail-range ] when ;

: _check-field ( f:list p:int -- )
  f p irreducible? not
  [ "the reducing polynomial " f show cat " is reducible over GF(" cat p int>str cat "), so it does not give a field" cat
    fail-range ] when ;

: _given ( text:str p:int -- list )
  text strip-space len 0 = [ { } ] [
    text "poly" p _p-ring evaluate :> g
    g len 0 = [ "the reducing polynomial must not be 0" fail-range ] when
    g p monic
  ] if ;

: _field ( p:str n:int modulus:str -- record )
  p 64 prime-modulus :> q
  modulus q _given :> given
  given n q _degree-of :> d
  q d _check-size
  given len 0 = [ q d default-modulus ] [ given dup q _check-field ] if :> f
  { { "ring" "field" } { "p" q } { "f" f } } >record ;

: _padded ( s:str w:int -- str )
  "0000" 0 w s len - 0 max slice s cat ;

: _hex-text ( a:list n:int -- str )
  a rev 0 [ swap 2 * + ] reduce 16 int>str-radix :> h
  "{" h n 3 + 4 div 2 max _padded cat "}" cat ;

: _list-text ( a:list -- str )
  a len 0 = [ "[0]" ] [ "[" a rev [ int>str ] map " " join cat "]" cat ] if ;

: _element ( a:list format:str c:record -- str )
  format {
    "poly" [ a show ]
    "list" [ a _list-text ]
    [ c "p" get 2 <> [ "hex output is for p = 2" fail-range ] when
      a c "f" get deg _hex-text ]
  } case ;

: _wanted ( format:str data:str p:int -- str )
  format "auto" <> [ format ] [
    p 2 = data lower "0x" split len 1 > data "{" split len 1 > or and [ "hex" ] [ "poly" ] if
  ] if ;

\ ---- private: tables ----

: _element-of ( k:int p:int n:int -- list )
  0 n range [ :> i k p i pow div p mod ] map trim ;

: _index-of-element ( a:list p:int -- int )
  a rev 0 [ swap p * + ] reduce ;

\ The powers g^0, g^1 ... of g until they come back to 1, as element numbers.
: _cycle ( g:list f:list p:int -- list )
  [ g [ dup { 1 } <> ] [ dup p _index-of-element emit g f p mulmod ] while drop ] collect
  { 1 } swap cat ;

: _generator-powers ( k:int f:list p:int q:int -- list )
  k p f deg _element-of f p _cycle :> c
  c len q 1 - = [ c ] [ k 1 + f p q recurse ] if ;

: _mul-rows ( f:list p:int q:int -- list )
  1 f p q _generator-powers :> ex
  0 q range [ :> v ex v index-of ] map :> lg
  0 q range [
    :> a 0 q range [ :> b a 0 = b 0 = or [ 0 ] [ ex lg a nth lg b nth + q 1 - mod nth ] if ] map
  ] map ;

: _add-rows ( f:list p:int q:int -- list )
  0 q range [ :> k k p f deg _element-of ] map :> els
  els [ :> a els [ :> b a b p add p _index-of-element ] map ] map ;

: _cell ( v:int width:int -- str )
  v int>str :> s
  "                " 0 width s len - slice s cat ;

: _row ( label:str cells:list width:int -- str )
  label " |" cat cells [ :> v " " v width _cell cat ] map "" join cat ;

: _table-text ( rows:list sign:str q:int -- str )
  q 1 - int>str len :> w
  "                " 0 w 1 - slice sign cat 0 q range w _row :> head
  { head } rows [ :> i :> r i w _cell r w _row ] mapi cat "\n" join ;

: _field-name ( f:list p:int -- str )
  "GF(" p int>str cat "^" cat f deg int>str cat ")" cat ;

\ ---- private: polynomials ----

: _poly ( text:str p:int -- list )
  text "poly" p _p-ring evaluate ;

: _two-polys ( data:str p:int -- list list )
  data _lines :> ls
  ls len 2 <> [ "two polynomials are needed, one on each line" fail-coerce ] when
  ls 0 nth p _poly ls 1 nth p _poly ;

: _irreducible-size ( f:list p:int -- )
  f deg 1 < [ "irreducibility is defined for degree 1 or more" fail-range ] when
  f deg 32 > f deg p bits * 128 > f deg 1 > and or
  [ "too large here: the degree is at most 32, and times the bit length of p at most 128" fail-range ] when ;

\ ---- private: curves ----

: _curve ( p:str a:str b:str -- record )
  p 521 prime-modulus a "the coefficient a" number b "the coefficient b" number curve ;

: _point-text ( pt:list -- str )
  pt len 0 = [ "O" ] [ "(" pt 0 nth int>str cat ", " cat pt 1 nth int>str cat ")" cat ] if ;

: _bad-points ( -- )
  "a point is written (x, y), x, y or O" fail-coerce ;

: _mark ( data:str -- list )
  data "(" split " ( " join ")" split " ) " join "," split " , " join "\n" split " " join "\t" split " " join
  "\r" split " " join " " split [ len 0 > ] filter ;

: _is ( ws:list i:int w:str -- bool )
  i ws len < [ ws i nth w = ] [ false ] if ;

: _coordinate ( ws:list i:int -- int )
  i ws len >= [ _bad-points ] when
  ws i nth "a coordinate" number ;

\ Read the point at word i: emit it and return the index after it.
: _point-at ( ws:list i:int -- int )
  ws i "O" _is [ { } emit i 1 + ] [
    ws i "(" _is :> open
    open [ i 1 + ] [ i ] if :> j
    ws j _coordinate :> x
    ws j 1 + "," _is [ j 2 + ] [ j 1 + ] if :> k
    ws k _coordinate :> y
    open ws k 1 + ")" _is not and [ _bad-points ] when
    { x y } emit
    open [ k 2 + ] [ k 1 + ] if
  ] if ;

: _reduced-point ( pt:list c:record -- list )
  pt len 0 = [ pt ] [ { pt 0 nth c "p" get mod pt 1 nth c "p" get mod } ] if ;

: _checked ( pt:list c:record -- list )
  pt c on-curve? not [ "the point " pt _point-text cat " is not on the curve" cat fail-range ] when
  pt ;

: _read-points ( data:str -- list )
  data len 4000 > [ "the input is too long (at most 4000 characters)" fail-range ] when
  data _mark :> ws
  [ 0 [ dup ws len < ] [ :> i ws i _point-at ] while drop ] collect ;

: _points ( data:str want:int c:record -- list )
  data _read-points :> pts
  pts len want <> [ want 1 = [ "one point is needed" ] [ "two points are needed" ] if fail-coerce ] when
  pts [ c _reduced-point c _checked ] map ;

: _small-curve ( c:record limit:int -- record )
  c "p" get limit > [ "this counts by trying every x, so p is at most " limit int>str cat fail-range ] when
  c ;

: _equation ( c:record -- str )
  c "a" get :> a
  c "b" get :> b
  "y^2 = x^3" a 0 = [ ] [ a 1 = [ " + x" ] [ " + " a int>str cat "x" cat ] if cat ] if
  b 0 = [ ] [ " + " cat b int>str cat ] if
  " over GF(" cat c "p" get int>str cat ")" cat ;

\ ---- GF(p) ----

: gfp ( data:str p:str="7" -- str )
  "Evaluate an expression in GF(p), the integers modulo a prime p, and give the value from 0 to p - 1: with p = 7, 3 / 5 is 2. Whole numbers are reduced mod p first, so 0, negative and large numbers are fine; / multiplies by the inverse, and dividing by 0 or a negative power of 0 is E_RANGE. The exponent is not reduced mod p and has at most 4096 bits. The expression has + - * / ^, parentheses and whole numbers; the exponent after ^ is a whole number, possibly negative. Text that is not such an expression is E_COERCE; more than 4000 characters or 500 tokens is E_RANGE. The modulus p must be a prime (tested by Miller-Rabin with the first 40 primes as bases, proven below 3.3e24); a composite or a number below 2 is E_RANGE. p has at most 2048 bits. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p _prime :> q
  data "p" q _p-ring evaluate int>str ;

META: gfp
  use-when "You want to work out an expression with numbers modulo a prime, including division." ;
  param p "The prime modulus, decimal or 0x hex." ;
  expects "An expression such as (3 + 4) * 5 / 3" ;
;

CHOICE: _operation
  option add "a + b" ;
  option sub "a - b" ;
  option mul "a times b" ;
  option div "a divided by b" ;
  option inverse "1 / a" ;
  option power "a to the power b" ;
;

: _operands ( data:str op:str -- list )
  data _words :> ws
  op "inverse" = [ 1 ] [ 2 ] if :> want
  ws len want <> [ want 1 = [ "one number is needed" ] [ "two numbers are needed" ] if fail-coerce ] when
  ws [ "an operand" number ] map ;

: _calc ( xs:list op:str c:record -- int )
  c "p" get :> p
  xs 0 nth p mod :> a
  op "inverse" = [ 1 a "/" c apply-op ] [
    op "power" = [ a xs 1 nth c power ] [
      a xs 1 nth p mod
      op { "add" [ "+" ] "sub" [ "-" ] "mul" [ "*" ] [ "/" ] } case c apply-op
    ] if
  ] if ;

: gfp-calc ( data:str op:choice<_operation>="add" p:str="7" -- str )
  "One operation in GF(p): add, sub, mul, div or power of two numbers, or the inverse of one, given separated by spaces, commas or line breaks. Operands are reduced mod p (the exponent of power is not; a negative one raises the inverse, and it has at most 4096 bits). The inverse of 0 and division by 0 are E_RANGE, a wrong count of numbers is E_COERCE. Numbers are decimal or 0x hex. The modulus p must be a prime (tested by Miller-Rabin with the first 40 primes as bases, proven below 3.3e24); a composite or a number below 2 is E_RANGE. p has at most 2048 bits. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p _prime :> q
  data op _operands op "p" q _p-ring _calc int>str ;

META: gfp-calc
  use-when "You want one sum, product, quotient, inverse or power modulo a prime, for example a modular inverse." ;
  param op "The operation." ;
  param p "The prime modulus, decimal or 0x hex." ;
  expects "Two numbers (one for inverse)" ;
;

\ ---- GF(p^n) ----

: gfpn ( data:str p:str="2" n:int[0..16]=0 modulus:str="" format:choice{auto|poly|list|hex}="auto" -- str )
  "Evaluate an expression in the finite field GF(p^n): sums, products, quotients and powers of elements, so that {57} * {83} with p = 2 and n = 8 is {c1} as in FIPS 197. Elements are polynomials in x, coefficient lists with the highest power first such as [1 0 1], or, for p = 2, bytes such as {57} or 0x57. They are reduced by the reducing polynomial: the modulus parameter, or, when it is empty, the smallest monic irreducible of degree n (for p = 2 and n = 8 that is 0x11b, the polynomial of AES). With neither n nor modulus the degree is 8 for p = 2 and 2 otherwise. A reducible polynomial, a degree outside 2 to 16, n times the bit length of p above 64, and an n that does not match the modulus are E_RANGE. Choosing that polynomial for a larger p and n takes many steps: if it ends with E_LIMIT_STEPS, give a modulus. The expression has + - * / ^, parentheses and whole numbers; the exponent after ^ is a whole number, possibly negative. Text that is not such an expression is E_COERCE; more than 4000 characters or 500 tokens is E_RANGE. Whole numbers are constants mod p. The result is written as the format says: auto gives bytes in braces when p = 2 and the input has 0x or braces, and a polynomial in x otherwise. Dividing by 0 is E_RANGE. The modulus p must be a prime (tested by Miller-Rabin with the first 40 primes as bases, proven below 3.3e24); a composite or a number below 2 is E_RANGE. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p n modulus _field :> c
  data c evaluate format data c "p" get _wanted c _element ;

META: gfpn
  use-when "You want to multiply, invert or raise elements of a finite field such as GF(2^8) or GF(3^4)." ;
  param p "The characteristic, a prime." ;
  param n "The degree of the field GF(p^n); 0 takes it from the modulus, or chooses 8 for p = 2 and 2 otherwise." ;
  param modulus "The reducing polynomial, such as x^8 + x^4 + x^3 + x + 1 or 0x11b; empty chooses one." ;
  param format "How the result is written: auto, poly, list (highest power first) or hex (p = 2 only)." ;
  expects "An expression such as {57} * {83} or (x + 1)^5" ;
  see-also gfpn-field ;
;

: gfpn-field ( data:str p:str="2" n:int[0..16]=0 -- str )
  "Describe the field GF(p^n) whose reducing polynomial is the input: its order and its reducing polynomial in monic form. Empty input chooses the polynomial (the smallest monic irreducible of degree n). A reducible polynomial is E_RANGE, so this also checks one. The degree is 2 to 16, n times the bit length of p is at most 64; with empty input and n = 0 it is 8 for p = 2 and 2 otherwise. Choosing the polynomial for a larger p and n takes many steps: if it ends with E_LIMIT_STEPS, give one. A polynomial is written in x, such as x^2 + 2x + 1, or as a coefficient list with the highest power first, such as [1 2 1]; (x + 1)(x + 2) is read too, and for p = 2 a hex number such as 0x11b gives the coefficients as its bits. The modulus p must be a prime (tested by Miller-Rabin with the first 40 primes as bases, proven below 3.3e24); a composite or a number below 2 is E_RANGE." doc
  "Finite fields" category
  p n data _field :> c
  c "f" get :> f
  c "p" get :> q
  { "field: " f q _field-name cat
    "elements: " q f deg pow int>str cat
    "reducing polynomial: " f show cat } "\n" join ;

META: gfpn-field
  use-when "You want to know which polynomial builds a finite field, or whether yours does." ;
  param p "The characteristic, a prime." ;
  param n "The degree of the field GF(p^n); 0 takes it from the modulus, or chooses 8 for p = 2 and 2 otherwise." ;
  expects "A reducing polynomial such as x^4 + x + 1, or nothing" ;
;

\ Remove the prime r from k while a^(k / r) is still 1.
: _strip-order ( k:int r:int a:list f:list p:int -- int )
  k r mod 0 = [ a k r div f p pow-mod { 1 } = ] [ false ] if
  [ k r div r a f p recurse ] [ k ] if ;

: gfpn-order ( data:str p:str="2" n:int[0..16]=0 modulus:str="" -- str )
  "The multiplicative order of a nonzero element of GF(p^n): the smallest k above 0 with a^k = 1. It divides p^n - 1, and an element of order p^n - 1 generates the whole multiplicative group. The input is an expression for the element. Elements are polynomials in x, coefficient lists with the highest power first such as [1 0 1], or, for p = 2, bytes such as {57} or 0x57. They are reduced by the reducing polynomial: the modulus parameter, or, when it is empty, the smallest monic irreducible of degree n (for p = 2 and n = 8 that is 0x11b, the polynomial of AES). With neither n nor modulus the degree is 8 for p = 2 and 2 otherwise. A reducible polynomial, a degree outside 2 to 16, n times the bit length of p above 64, and an n that does not match the modulus are E_RANGE. Choosing that polynomial for a larger p and n takes many steps: if it ends with E_LIMIT_STEPS, give a modulus. The field has at most 4294967296 (2^32) elements and the element 0 has no order: both are E_RANGE. The modulus p must be a prime (tested by Miller-Rabin with the first 40 primes as bases, proven below 3.3e24); a composite or a number below 2 is E_RANGE. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p n modulus _field :> c
  c "f" get :> f
  c "p" get :> q
  data c evaluate :> a
  q f deg pow :> size
  size 1 32 shl > [ "the order is found for fields of at most 2^32 elements" fail-range ] when
  a len 0 = [ "0 has no multiplicative order" fail-range ] when
  size 1 - factors size 1 - [ a f q _strip-order ] reduce int>str ;

META: gfpn-order
  use-when "You want to know whether an element generates a finite field's multiplicative group." ;
  param p "The characteristic, a prime." ;
  param n "The degree of the field GF(p^n); 0 takes it from the modulus, or chooses 8 for p = 2 and 2 otherwise." ;
  param modulus "The reducing polynomial, such as x^8 + x^4 + x^3 + x + 1 or 0x11b; empty chooses one." ;
  expects "An element such as x or {03}" ;
;

: gfpn-table ( data:str op:choice{add|mul}="mul" p:str="2" n:int[0..16]=0 -- str )
  "The addition or multiplication table of a small field GF(p^n), of at most 64 elements. Element k stands for the polynomial whose coefficients are the base-p digits of k (for p = 2: its bits). The input is the reducing polynomial; empty input chooses the smallest monic irreducible of degree n. A larger field or a reducible polynomial is E_RANGE. A polynomial is written in x, such as x^2 + 2x + 1, or as a coefficient list with the highest power first, such as [1 2 1]; (x + 1)(x + 2) is read too, and for p = 2 a hex number such as 0x11b gives the coefficients as its bits. With empty input and n = 0 the degree is 8 for p = 2 (too large for a table, so give n) and 2 otherwise. The modulus p must be a prime (tested by Miller-Rabin with the first 40 primes as bases, proven below 3.3e24); a composite or a number below 2 is E_RANGE." doc
  "Finite fields" category
  p n data _field :> c
  c "f" get :> f
  c "p" get :> q
  q f deg pow :> size
  size 64 > [ "a table is made for a field of at most 64 elements" fail-range ] when
  op "add" = [ f q size _add-rows "+" ] [ f q size _mul-rows "*" ] if :> sign :> rows
  f q _field-name ", reducing polynomial " cat f show cat "\n" cat rows sign size _table-text cat ;

META: gfpn-table
  use-when "You want to see the whole addition or multiplication table of a small finite field such as GF(4) or GF(9)." ;
  param op "add or mul." ;
  param p "The characteristic, a prime." ;
  param n "The degree of the field GF(p^n); 0 takes it from the modulus, or chooses 8 for p = 2 and 2 otherwise." ;
  expects "A reducing polynomial, or nothing" ;
;

\ ---- polynomials over GF(p) ----

: poly ( data:str p:str="2" -- str )
  "Expand an expression in polynomials over GF(p): with p = 2, (x + 1)^2 is x^2 + 1. A polynomial is written in x, such as x^2 + 2x + 1, or as a coefficient list with the highest power first, such as [1 2 1]; (x + 1)(x + 2) is read too, and for p = 2 a hex number such as 0x11b gives the coefficients as its bits. Coefficients are reduced mod p. The exponent is 0 to 64 and the degree at most 64 (E_RANGE); / takes a nonzero constant divisor only. The expression has + - * / ^, parentheses and whole numbers; the exponent after ^ is a whole number, possibly negative. Text that is not such an expression is E_COERCE; more than 4000 characters or 500 tokens is E_RANGE. The modulus p must be a prime (tested by Miller-Rabin with the first 40 primes as bases, proven below 3.3e24); a composite or a number below 2 is E_RANGE." doc
  "Finite fields" category
  p _prime :> q
  data q _poly show ;

META: poly
  use-when "You want to multiply out or add polynomials with coefficients modulo a prime." ;
  param p "The prime modulus, decimal or 0x hex." ;
  expects "An expression such as (x + 1)(x + 2)" ;
;

: poly-divmod ( data:str p:str="2" -- str )
  "Divide the polynomial on the first line by the one on the second over GF(p), giving quotient and remainder. A zero divisor is E_RANGE; not exactly two lines is E_COERCE. The degree is at most 64. A polynomial is written in x, such as x^2 + 2x + 1, or as a coefficient list with the highest power first, such as [1 2 1]; (x + 1)(x + 2) is read too, and for p = 2 a hex number such as 0x11b gives the coefficients as its bits. The modulus p must be a prime (tested by Miller-Rabin with the first 40 primes as bases, proven below 3.3e24); a composite or a number below 2 is E_RANGE." doc
  "Finite fields" category
  p _prime :> q
  data q _two-polys q divmod :> r :> quo
  "quotient: " quo show cat "\nremainder: " cat r show cat ;

META: poly-divmod
  use-when "You want the quotient and remainder of a polynomial division modulo a prime." ;
  param p "The prime modulus, decimal or 0x hex." ;
  expects "Two polynomials, one on each line" ;
;

: poly-gcd ( data:str p:str="2" -- str )
  "The monic greatest common divisor of the two polynomials on the two lines of the input over GF(p); 0 when both are 0. Not exactly two lines is E_COERCE. The degree is at most 64. A polynomial is written in x, such as x^2 + 2x + 1, or as a coefficient list with the highest power first, such as [1 2 1]; (x + 1)(x + 2) is read too, and for p = 2 a hex number such as 0x11b gives the coefficients as its bits. The modulus p must be a prime (tested by Miller-Rabin with the first 40 primes as bases, proven below 3.3e24); a composite or a number below 2 is E_RANGE." doc
  "Finite fields" category
  p _prime :> q
  data q _two-polys q gcd-poly show ;

META: poly-gcd
  use-when "You want the common factor of two polynomials modulo a prime." ;
  param p "The prime modulus, decimal or 0x hex." ;
  expects "Two polynomials, one on each line" ;
;

: poly-irreducible ( data:str p:str="2" -- str )
  "Say whether a polynomial is irreducible or reducible over GF(p), by Rabin's test. A constant (degree below 1) is E_RANGE, and so is a degree above 32 or, above degree 1, a degree times the bit length of p above 128. A polynomial is written in x, such as x^2 + 2x + 1, or as a coefficient list with the highest power first, such as [1 2 1]; (x + 1)(x + 2) is read too, and for p = 2 a hex number such as 0x11b gives the coefficients as its bits. The modulus p must be a prime (tested by Miller-Rabin with the first 40 primes as bases, proven below 3.3e24); a composite or a number below 2 is E_RANGE." doc
  "Finite fields" category
  p _prime :> q
  data q _poly :> f
  f q _irreducible-size
  f q irreducible? [ "irreducible" ] [ "reducible" ] if ;

META: poly-irreducible
  use-when "You want to know whether a polynomial can be factored modulo a prime, for example before building a field with it." ;
  param p "The prime modulus, decimal or 0x hex." ;
  expects "A polynomial such as x^4 + x + 1" ;
;

: poly-roots ( data:str p:str="2" -- str )
  "The roots in GF(p) of a polynomial, found by trying every value, ascending and each once, or none. p times (degree + 1) is at most 100000 (E_RANGE); the zero polynomial, of which every value is a root, is E_RANGE. A polynomial is written in x, such as x^2 + 2x + 1, or as a coefficient list with the highest power first, such as [1 2 1]; (x + 1)(x + 2) is read too, and for p = 2 a hex number such as 0x11b gives the coefficients as its bits. The modulus p must be a prime (tested by Miller-Rabin with the first 40 primes as bases, proven below 3.3e24); a composite or a number below 2 is E_RANGE." doc
  "Finite fields" category
  p _prime :> q
  data q _poly :> f
  f len 0 = [ "every value is a root of the zero polynomial" fail-range ] when
  q f len * 100000 > [ "roots are searched for one by one: p times (degree + 1) is at most 100000" fail-range ] when
  f rev :> high
  0 q range [ :> x high 0 [ :> k :> v v x * k + q mod ] reduce 0 = ] filter :> rs
  rs len 0 = [ "none" ] [ rs [ int>str ] map ", " join ] if ;

META: poly-roots
  use-when "You want the zeros of a polynomial modulo a small prime." ;
  param p "The prime modulus, decimal or 0x hex." ;
  expects "A polynomial such as x^2 + 1" ;
;

\ ---- elliptic curves ----

: ec-check ( data:str p:str="17" a:str="2" b:str="2" -- str )
  "Check a curve, and a point on it. With empty input the answer describes the curve (which is non-singular, or the op fails); with a point it is true or false for whether the point is on the curve. O is on every curve. The curve is y^2 = x^3 + ax + b over GF(p) with a prime p above 3 of at most 521 bits; a and b are reduced mod p. A composite p or a singular curve is E_RANGE. A point is written (x, y) or x, y; O is the point at infinity. Text that is not one point is E_COERCE. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p a b _curve :> c
  data strip-space len 0 = [ c _equation " is non-singular" cat ] [
    data _read-points :> pts
    pts len 1 <> [ "one point is needed" fail-coerce ] when
    pts 0 nth c _reduced-point c on-curve? [ "true" ] [ "false" ] if
  ] if ;

META: ec-check
  use-when "You want to know whether a point lies on an elliptic curve modulo a prime." ;
  param p "The prime of the field, above 3." ;
  param a "The coefficient a of the curve." ;
  param b "The coefficient b of the curve." ;
  expects "A point such as (5, 1), or nothing" ;
;

: ec-negate ( data:str p:str="17" a:str="2" b:str="2" -- str )
  "The opposite of a point, (x, -y mod p); the opposite of O is O. The curve is y^2 = x^3 + ax + b over GF(p) with a prime p above 3 of at most 521 bits; a and b are reduced mod p. A composite p or a singular curve is E_RANGE. A point is written (x, y) or x, y; the point at infinity is written O. Coordinates are reduced mod p. Other text is E_COERCE and a point that is not on the curve is E_RANGE. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p a b _curve :> c
  data 1 c _points 0 nth c point-negate _point-text ;

META: ec-negate
  use-when "You want the additive inverse of a point on an elliptic curve." ;
  param p "The prime of the field, above 3." ;
  param a "The coefficient a of the curve." ;
  param b "The coefficient b of the curve." ;
  expects "A point such as (5, 1)" ;
;

: ec-add ( data:str p:str="17" a:str="2" b:str="2" -- str )
  "The sum of two points, such as (5, 1) (6, 3), by the chord and tangent rule; O is the neutral element, and a point plus its opposite is O. The curve is y^2 = x^3 + ax + b over GF(p) with a prime p above 3 of at most 521 bits; a and b are reduced mod p. A composite p or a singular curve is E_RANGE. A point is written (x, y) or x, y; the point at infinity is written O. Coordinates are reduced mod p. Other text is E_COERCE and a point that is not on the curve is E_RANGE. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p a b _curve :> c
  data 2 c _points :> pts
  pts 0 nth pts 1 nth c point-add _point-text ;

META: ec-add
  use-when "You want to add two points of an elliptic curve." ;
  param p "The prime of the field, above 3." ;
  param a "The coefficient a of the curve." ;
  param b "The coefficient b of the curve." ;
  expects "Two points such as (5, 1) (6, 3)" ;
;

: ec-double ( data:str p:str="17" a:str="2" b:str="2" -- str )
  "Twice a point, by the tangent; a point with y = 0, and O, double to O. The curve is y^2 = x^3 + ax + b over GF(p) with a prime p above 3 of at most 521 bits; a and b are reduced mod p. A composite p or a singular curve is E_RANGE. A point is written (x, y) or x, y; the point at infinity is written O. Coordinates are reduced mod p. Other text is E_COERCE and a point that is not on the curve is E_RANGE. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p a b _curve :> c
  data 1 c _points 0 nth c point-double _point-text ;

META: ec-double
  use-when "You want to double a point of an elliptic curve." ;
  param p "The prime of the field, above 3." ;
  param a "The coefficient a of the curve." ;
  param b "The coefficient b of the curve." ;
  expects "A point such as (5, 1)" ;
;

: ec-multiply ( data:str k:str="2" p:str="17" a:str="2" b:str="2" -- str )
  "The scalar multiple kP of a point, by doubling and adding. k = 0 gives O, a negative k gives the opposite of |k|P, and k is not reduced first; it has at most 2048 bits (E_RANGE). The curve is y^2 = x^3 + ax + b over GF(p) with a prime p above 3 of at most 521 bits; a and b are reduced mod p. A composite p or a singular curve is E_RANGE. A point is written (x, y) or x, y; the point at infinity is written O. Coordinates are reduced mod p. Other text is E_COERCE and a point that is not on the curve is E_RANGE. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p a b _curve :> c
  k "the scalar k" number :> n
  n bits 2048 > [ "the scalar k has at most 2048 bits" fail-range ] when
  data 1 c _points 0 nth n c point-multiply _point-text ;

META: ec-multiply
  use-when "You want to multiply a point by a large number, as in Diffie-Hellman on a curve." ;
  param k "The number of times the point is added, decimal or 0x hex." ;
  param p "The prime of the field, above 3." ;
  param a "The coefficient a of the curve." ;
  param b "The coefficient b of the curve." ;
  expects "A point such as (5, 1)" ;
;

: ec-order ( data:str p:str="17" a:str="2" b:str="2" -- str )
  "The order of a point: the smallest n above 0 with nP = O. It divides the number of points of the curve, which is counted first, so p is at most 50000 (E_RANGE). The order of O is 1. The curve is y^2 = x^3 + ax + b over GF(p) with a prime p above 3 of at most 521 bits; a and b are reduced mod p. A composite p or a singular curve is E_RANGE. A point is written (x, y) or x, y; the point at infinity is written O. Coordinates are reduced mod p. Other text is E_COERCE and a point that is not on the curve is E_RANGE. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p a b _curve 50000 _small-curve :> c
  data 1 c _points 0 nth c point-order int>str ;

META: ec-order
  use-when "You want to know how many times a point is added before it returns to O." ;
  param p "The prime of the field, above 3." ;
  param a "The coefficient a of the curve." ;
  param b "The coefficient b of the curve." ;
  expects "A point such as (5, 1)" ;
;

: ec-count ( data:str p:str="17" a:str="2" b:str="2" -- str )
  "The number of points of the curve, O included, counted by trying every x with Euler's criterion; p is at most 50000 (E_RANGE). Hasse's theorem puts it within 2 sqrt(p) of p + 1. The input is not used. The curve is y^2 = x^3 + ax + b over GF(p) with a prime p above 3 of at most 521 bits; a and b are reduced mod p. A composite p or a singular curve is E_RANGE. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p a b _curve 50000 _small-curve point-count int>str ;

META: ec-count
  use-when "You want the order of the group of an elliptic curve over a small field." ;
  param p "The prime of the field, above 3." ;
  param a "The coefficient a of the curve." ;
  param b "The coefficient b of the curve." ;
  expects "Anything; the parameters give the curve" ;
;

: ec-points ( data:str p:str="17" a:str="2" b:str="2" -- str )
  "Every point of the curve, one to a line: O first, then by x, and for each x the smaller y first; p is at most 1000 (E_RANGE). The input is not used. The curve is y^2 = x^3 + ax + b over GF(p) with a prime p above 3 of at most 521 bits; a and b are reduced mod p. A composite p or a singular curve is E_RANGE. For study: it is not constant time and must not be used to protect real keys." doc
  "Finite fields" category
  p a b _curve 1000 _small-curve point-list [ _point-text ] map "\n" join ;

META: ec-points
  use-when "You want to see all the points of a toy elliptic curve." ;
  param p "The prime of the field, above 3." ;
  param a "The coefficient a of the curve." ;
  param b "The coefficient b of the curve." ;
  expects "Anything; the parameters give the curve" ;
;
