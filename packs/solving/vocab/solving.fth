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
\   solving:from-roots ( roots:str var:str -- str )                      the polynomial with given roots
IN: solving

\ ---- private: text in, text out ----

: _in ( t:str -- any )
  t util:trim-space sym:parse ;

: _when ( conds:list -- str )
  conds len 0 = [ "" ] [ "  if " conds [ solve:condition-text ] map " and " join cat ] if ;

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

\ The line is parsed as written first, so malformed text stays an error.
: _in-exact ( t:str -- any )
  t sym:parse drop
  t solve:exact-decimals sym:parse ;

: _lines ( t:str -- list )
  t util:trim-space "\n" split ";" join ";" split [ util:trim-space ] map [ len 0 > ] filter ;

: _names-list ( t:str -- list )
  t "," split [ util:trim-space ] map [ len 0 > ] filter ;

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
  "Solve an equation for one letter by undoing the operations around it (+ - * / ^ and sqrt, exp, ln, log10, the trigonometric and hyperbolic functions and their inverses) or, for a polynomial, by its formula (with letters below the leading term: a quadratic in x^k, or in (x+s)^2). Where the letter stands below a fraction line and more than once, the two sides are written as one fraction and its top is solved; a root that makes a denominator zero is left out and named, and decimals are read as the fractions they write. Every branch is given, one to a line, with the conditions it needs after 'if'; for a periodic function the principal solutions are given and a line names those not listed. Each solution is checked by substitution. A form that cannot be inverted is E_RANGE." doc
  "Solving" category
  var sym:var sym:>str :> v
  x _in v solve:isolate v _report ;

META: isolate
  use-when "You want one letter out of a formula such as v = u + a*t, or out of one with that letter below a fraction line, with every branch and its conditions." ;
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

\ ---- the way back ----

\ The number before the closing parenthesis of "(multiplicity n)".
: _times ( t:str -- int )
  t ")" split first util:trim-space :> n
  [ n str>int ] [ drop "the multiplicity must be a whole number" fail-coerce 0 ] try :> k
  k 1 < k 32 > or [ "a multiplicity is from 1 to 32" fail-range ] when k ;

\ One root as { value times }: a value alone, or a line as polynomial and roots write it.
: _root-entry ( t:str -- list )
  t "(multiplicity" split :> parts
  parts len 2 > [ "a root is written once on its line" fail-coerce ] when
  parts first "~=" split len 1 > [ parts first "~=" split last _in ] [ parts first "=" split last _in-exact ] if :> root
  parts len 2 = [ parts second _times ] [ 1 ] if :> times-given
  { root times-given } ;

\ The coefficients, highest power first, times one more factor x - root.
: _grown ( cs:list root:any -- list )
  0 cs len 1 + range [ :> k
    k cs len < [ cs k nth ] [ 0 ] if
    k 0 > [ cs k 1 - nth root * - ] when
    sym:>sym sym:expand sym:simplify sym:expand sym:simplify
  ] map ;

\ The term c v^n with its sign in front.
: _term ( c:any v:any n:int -- str )
  n 0 = [ c ] [ c v n pow * ] if sym:>sym sym:>str :> t
  t "-" starts-with? [ t ] [ "+" t cat ] if ;

: from-roots ( roots:str var:str="x" -- str )
  "The polynomial that has the given roots and starts with a 1, multiplied out: 1, 2, 3 gives x^3-6*x^2+11*x-6. The roots are separated by commas, semicolons or line breaks, and one that repeats is written as often as it does. Whole numbers, fractions, radicals such as sqrt(2), complex numbers such as 2+3*i and letters stay exact, and a decimal is read as the fraction it writes. It also reads the lines that polynomial and roots give, with their multiplicities; a value after ~= stays a decimal. At most 32 roots; none is E_RANGE." doc
  "Solving" category
  var sym:var :> v
  roots "," split ";" join _lines [ _root-entry ] map :> found
  found len 0 = [ "at least one root is needed" fail-range ] when
  found 0 [ second + ] reduce 32 > [ "at most 32 roots" fail-range ] when
  found [ first v sym:>str sym:free-of not ] any? [ "a root cannot hold the letter of the polynomial" fail-range ] when
  found { 1 } [ :> root :> acc
    acc root second [ root first _grown ] times
  ] reduce :> cs
  cs [ :> k :> c c sym:zero? [ "" ] [ c v cs len 1 - k - _term ] if ] mapi "" join :> t
  t 1 t len slice ;

META: from-roots
  use-when "You know where a polynomial is zero and want its coefficients, or want to check roots by going back." ;
  param var "The letter of the polynomial." ;
  expects "Roots such as 1, 2, 3" ;
  see-also polynomial roots ;
;
