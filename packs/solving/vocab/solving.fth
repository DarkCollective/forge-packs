\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ solving: the public text ops of the pack (MATH.md M5.2). Each takes an equation in the text grammar of sym:parse (an
\ expression alone means expression = 0) and gives its solutions as text, one to a line. Conditions on a solution follow
\ it on its line after "if" (MD9). Everything is FL over the words of the internal vocabulary solve.
\
\   solving:isolate    ( x:str var:str -- str )                          solve an equation for one letter
\   solving:quadratic  ( x:str var:str -- str )                          the two roots of a quadratic
\   solving:polynomial ( x:str var:str -- str )                          exact roots with multiplicities
\   solving:roots      ( x:str var:str sweeps:int -- str )               all complex roots, numeric
\   solving:root       ( x:str lo:ext{sym} hi:ext{sym} var:str steps:int -- str )  one real root in a bracket, numeric
\   solving:linear     ( x:str vars:str -- str )                         a small linear system
IN: solving

\ ---- private: text in, text out ----

: _trim ( t:str -- str )
  t [ space? ] trim-start [ space? ] trim-end ;

: _in ( t:str -- any )
  t _trim sym:parse ;

: _condition-text ( c:any -- str )
  c sym:>str :> t
  t "neq(" starts-with? t ",0)" ends-with? and [ t 4 t len 3 - slice " != 0" cat ] [ t ] if ;

: _when ( conds:list -- str )
  conds len 0 = [ "" ] [ "  if " conds [ _condition-text ] map " and " join cat ] if ;

: _line ( b:record v:str -- str )
  b "value" get :> x
  v x math:exact? [ " = " ] [ " ~= " ] if cat x sym:>str cat
  b "multiplicity" get :> m
  m 1 > [ " (multiplicity " cat m int>str cat ")" cat ] when
  b "conditions" get _when cat ;

: _solutions ( res:record v:str -- str )
  res "solutions" get :> found
  found [ v _line ] map :> lines
  found len 0 = [ { "no principal solution" } ] [ lines ] if res "notes" get cat "\n" join ;

: _report ( res:record v:str -- str )
  res "status" get {
    "solutions" [ res v _solutions ]
    "all" [ "every " v cat " is a solution" cat res "conditions" get _when cat ]
    [ "no solution: " res "reason" get cat ]
  } case ;

\ Decimals in a system are the fractions they write: 0.5 is 1/2 and 2.5e-2 is 1/40. The text has been parsed once, so a
\ number is digits, an optional .digits and an optional exponent, and it does not stand inside a name.

: _digit-at? ( c:list i:int -- bool )
  i c len < [ c i nth dec-digit? ] [ false ] if ;

: _name-code? ( c:int -- bool )
  { [ c 97 122 between? ] [ true ] [ c 65 90 between? ] [ true ] [ c dec-digit? ] [ true ] [ c 95 = c 127 > or ] } cond ;

: _digits-end ( c:list i:int -- int )
  i [ :> j c j _digit-at? [ j 1 + true ] [ j false ] if ] loop ;

\ The index after the number that starts at i.
: _number-end ( c:list i:int -- int )
  c i _digits-end :> a
  a c len < [ c a nth 46 = c a 1 + _digit-at? and ] [ false ] if [ c a 1 + _digits-end ] [ a ] if :> b
  b c len < [ c b nth 101 = c b nth 69 = or ] [ false ] if [
    b 1 + c len < [ c b 1 + nth 43 = c b 1 + nth 45 = or ] [ false ] if [ b 2 + ] [ b 1 + ] if :> d
    c d _digit-at? [ c d _digits-end ] [ b ] if
  ] [ b ] if ;

\ The fraction text of one number; a whole number stays as written.
: _fraction-of ( n:str -- str )
  n "." index-of 0 < n "e" index-of 0 < and n "E" index-of 0 < and [ n ] [
    n "E" split "e" join :> t
    t "e" index-of :> at
    at 0 < [ t ] [ t 0 at slice ] if :> m
    at 0 < [ "0" ] [ t at 1 + t len slice ] if :> e
    e "+" starts-with? [ e 1 e len slice ] [ e ] if :> es
    es len 4 > m len 41 > or [ "a decimal number with too many digits or too large an exponent" fail-range ] when
    m "." index-of :> dot
    dot 0 < [ 0 ] [ m len dot - 1 - ] if :> places
    es str>int places - :> scale
    es str>int abs 30 > [ "a decimal number with an exponent over 30" fail-range ] when
    m "." split "" join :> whole
    scale 0 < [ "(" whole cat "/10^" cat scale neg int>str cat ")" cat ]
    [ "(" whole cat "*10^" cat scale int>str cat ")" cat ] if
  ] if ;

\ One step over the codes of a line: the state is { index text }.
: _rewrite-step ( c:list st:list -- list )
  st first :> i
  c i nth dec-digit? i 0 = [ true ] [ c i 1 - nth _name-code? not ] if and [
    c i _number-end :> j
    { j st second c i j slice [ cp>str ] map "" join _fraction-of cat }
  ] [ { i 1 + st second c i nth cp>str cat } ] if ;

: _exact-decimals ( t:str -- str )
  t str>codes :> c
  { 0 "" } [ :> st st first c len < [ c st _rewrite-step true ] [ st false ] if ] loop second ;

\ The line is parsed as written first, so malformed text stays an error.
: _in-exact ( t:str -- any )
  t sym:parse drop
  t _exact-decimals sym:parse ;

: _lines ( t:str -- list )
  t _trim "\n" split ";" join ";" split [ _trim ] map [ len 0 > ] filter ;

: _names-list ( t:str -- list )
  t "," split [ _trim ] map [ len 0 > ] filter ;

\ Every letter that the lines of a system write, each once, in order.
: _letters-used ( lines:list -- list )
  lines [ solve:names-of ] map { } [ cat ] reduce
  { } [ :> x :> acc acc x contains? [ acc ] [ acc x append ] if ] reduce sort ;

\ One line for each unknown of a solved system.
: _assignments ( res:record -- str )
  res "names" get :> names
  res "values" get :> values
  0 names len range [ :> i names i nth " = " cat values i nth sym:>sym sym:>str cat ] map "\n" join ;

\ ---- the ops ----

: isolate ( x:str var:str="x" -- str )
  "Solve an equation for one letter by undoing the operations around it (+ - * / ^ and sqrt, exp, ln, log10, the trigonometric and hyperbolic functions and their inverses) or, for a polynomial, by its formula (with letters below the leading term: a quadratic in x^k, or in (x+s)^2). Every branch is given, one to a line, with the conditions it needs after 'if'; for a periodic function the principal solutions are given and a line names those not listed. Each solution is checked by substitution. A form that cannot be inverted is E_RANGE." doc
  "Solving" category
  var sym:var sym:>str :> v
  x _in v solve:isolate v _report ;

META: isolate
  use-when "You have a formula such as v = u + a*t and want it rearranged for one of its letters, with every branch and its conditions." ;
  param var "The letter to solve for." ;
  expects "An equation such as v = u + a*t (use * for products)" ;
  see-also quadratic polynomial ;
;

: quadratic ( x:str var:str="x" -- str )
  "The roots of an equation of degree 2 in one letter, exactly: whole square factors come out of the radical, a negative discriminant gives a complex pair, and a double root says so. Letters in the coefficients give the general formula with the condition that the leading coefficient is not zero. Each root is checked by substitution. An equation of another degree is E_RANGE." doc
  "Solving" category
  var sym:var sym:>str :> v
  x _in v solve:quadratic v _report ;

META: quadratic
  use-when "You have a quadratic such as x^2 - 2*x - 1 = 0 and want both roots exactly, with radicals or complex numbers." ;
  param var "The letter to solve for." ;
  expects "A quadratic equation such as x^2-2*x-1=0" ;
  see-also polynomial isolate ;
;

: polynomial ( x:str var:str="x" -- str )
  "The roots of a polynomial with exact integer or fraction coefficients, degree at most 32, each with its multiplicity: rational roots by the rational-root theorem, then the quadratic formula, a quartic as two rational quadratics, and a polynomial in x^k (k up to 12) whose polynomial in x^k has degree 1 or 2. A factor these do not solve is E_RANGE naming it (set the option \"Exact or approximate\" (math.mode) to approx for decimals, or use solving:roots); no partial list is given. Coefficients over 10^10 are not searched." doc
  "Solving" category
  var sym:var sym:>str :> v
  x _in v solve:polynomial v _report ;

META: polynomial
  use-when "You have a polynomial with whole or fraction coefficients and want its exact roots and how often each one repeats." ;
  param var "The letter to solve for." ;
  expects "A polynomial such as x^3-6*x^2+11*x-6=0" ;
  see-also quadratic roots ;
;

: roots ( x:str var:str="x" sweeps:int[1..500]=500 -- str )
  "All complex roots of a polynomial with number coefficients, degree at most 32, as decimals, by Durand-Kerner iteration. Each root is checked against the residual bound |p(z)| <= 1e-10 * the sum of |a_k|*|z|^k, and the product of the factors must give the polynomial back; if not, E_RANGE. A repeated root is listed as often as it repeats and is less accurate." doc
  "Solving" category
  var sym:var sym:>str :> v
  x _in v sweeps solve:roots v _report ;

META: roots
  use-when "You want every root of a polynomial as a decimal, including the complex ones, when exact forms do not exist or do not matter." ;
  param var "The letter to solve for." ;
  param sweeps "The most iterations over all the roots before giving up." ;
  expects "A polynomial such as x^5-x-1=0" ;
  see-also polynomial root ;
;

: root ( x:str lo:ext{sym}="0" hi:ext{sym}="1" var:str="x" steps:int[1..200]=200 -- str )
  "One real root between lo and hi, where the difference of the two sides changes sign, by Newton's method kept inside the bracket by bisection. The root is given as a decimal and checked: the difference there is at most 1e-6 of its smaller size at the ends, so a pole or a jump is E_RANGE. No sign change, or no convergence in the step limit, is E_RANGE." doc
  "Solving" category
  var sym:var sym:>str :> v
  x _in v lo hi steps solve:root :> found
  v " ~= " cat found sym:>str cat ;

META: root
  use-when "You have an equation such as cos(x) = x with no formula for its solution and know an interval the solution is in." ;
  param lo "The lower end of the interval, a number or a constant such as pi/2." ;
  param hi "The upper end of the interval." ;
  param var "The letter to solve for." ;
  param steps "The most steps before giving up." ;
  expects "An equation such as cos(x)=x" ;
  see-also roots ;
;

: linear ( x:str vars:str="" -- str )
  "Solve a system of linear equations, one to a line or separated by semicolons, with whole, fraction or decimal coefficients, exactly; a decimal such as 0.5 is read as the fraction it writes. The answer is one line per unknown, or says there is no solution or there are infinitely many. The unknowns are all the letters used, or those of vars (separated by commas). At most 32 equations and 16 unknowns; a product of unknowns is E_RANGE, as is a decimal with over 40 digits or an exponent over 30." doc
  "Solving" category
  x _lines :> lines
  lines [ _in-exact ] map :> eqs
  vars _names-list :> given
  eqs given len 0 = [ lines _letters-used ] [ given ] if solve:linear :> res
  res "status" get {
    "unique" [ res _assignments ]
    "many" [ "infinitely many solutions" ]
    [ "no solution: the equations contradict each other" ]
  } case ;

META: linear
  use-when "You have two or more linear equations in as many unknowns, such as 2*x+y=5 and x-y=1, and want the values." ;
  param vars "The unknowns, separated by commas; empty means every letter used." ;
  expects "One equation to a line, such as 2*x+y=5" ;
  see-also isolate ;
;
