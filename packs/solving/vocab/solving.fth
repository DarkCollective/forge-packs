\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ solving: the public text ops of the pack (MATH.md M5.2). Each takes an equation in the text grammar of sym:parse (an
\ expression alone means expression = 0) and gives its solutions as text, one to a line. Conditions on a solution follow
\ it on its line after "if" (MD9). Everything is FL over the words of the internal vocabulary solve.
\
\   solving:isolate    ( x:str var:str -- str )                          solve an equation for one letter
\   solving:quadratic  ( x:str var:str -- str )                          the two roots of a quadratic
\   solving:polynomial ( x:str var:str -- str )                          exact roots with multiplicities
\   solving:roots      ( x:str var:str sweeps:int -- str )               all complex roots, numeric
\   solving:root       ( x:str lo:str hi:str var:str steps:int -- str )  one real root in a bracket, numeric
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

: _lines ( t:str -- list )
  t _trim "\n" split ";" join ";" split [ _trim ] map [ len 0 > ] filter ;

: _names-list ( t:str -- list )
  t "," split [ _trim ] map [ len 0 > ] filter ;

\ One line for each unknown of a solved system.
: _assignments ( res:record -- str )
  res "names" get :> names
  res "values" get :> values
  0 names len range [ :> i names i nth " = " cat values i nth sym:>sym sym:>str cat ] map "\n" join ;

\ ---- the ops ----

: isolate ( x:str var:str="x" -- str )
  "Solve an equation for one letter by undoing the operations around it (+ - * / ^ and sqrt, exp, ln, log10, the trigonometric and hyperbolic functions and their inverses) or, for a polynomial, by its formula. Every branch is given, one to a line, with the conditions it needs after 'if'; for a periodic function the principal solutions are given and a line names those not listed. Each solution is checked by substitution. A form that cannot be inverted is E_RANGE." doc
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
  "The roots of a polynomial with exact integer or fraction coefficients, degree at most 32, each with its multiplicity: rational roots by the rational-root theorem, then the quadratic formula for factors of degree 2. A factor that neither solves is E_RANGE naming it (set math.mode to approx for decimals, or use solving:roots); no partial list is given. Coefficients over 10^10 are not searched." doc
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

: root ( x:str lo:str="0" hi:str="1" var:str="x" steps:int[1..200]=200 -- str )
  "One real root between lo and hi, where the difference of the two sides changes sign, by Newton's method kept inside the bracket by bisection. The root is given as a decimal and checked: the difference there is at most 1e-6 of its smaller size at the ends, so a pole or a jump is E_RANGE. No sign change, or no convergence in the step limit, is E_RANGE." doc
  "Solving" category
  var sym:var sym:>str :> v
  x _in v lo _in hi _in steps solve:root :> found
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
  "Solve a system of linear equations, one to a line or separated by semicolons, with whole or fraction coefficients, exactly. The answer is one line per unknown, or says there is no solution or there are infinitely many. The unknowns are all the letters used, or those of vars (separated by commas). At most 32 equations and 16 unknowns; a product of unknowns or a decimal is E_RANGE." doc
  "Solving" category
  x _lines [ sym:parse ] map vars _names-list solve:linear :> res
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
