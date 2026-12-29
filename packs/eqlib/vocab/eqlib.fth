\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ eqlib: an equation library over the qty, symbolic, solving and constants packs (MATH.md M5.6). The equations are in
\ eqdata, the solving in eqform; these are the public ops, text in and text out.
\
\   eqlib:list      ( topic:str -- str )              the topics, or the equations of a topic
\   eqlib:search    ( query:str -- str )              the equations that mention a word
\   eqlib:show      ( id:str -- str )                 one equation with its variables and source
\   eqlib:solve     ( id:str var:str -- str )         solved for one variable, through solving:isolate
\   eqlib:evaluate  ( values:str id:str var:str to:str guess:str -- str )  the value of one variable from the others
\   eqlib:sets      ( set:str -- str )                the sets of linked equations, or one of them
\   eqlib:solve-set ( values:str set:str guess:str -- str )  a set solved for all that is not given
\
\ A result is a line name = value[unit], which is a value for the next evaluate or solve-set; what else there is to say
\ stands on lines that start with #, which those ops leave out.
IN: eqlib

\ ---- listing ----

: _summary ( row:list -- str )
  row 0 nth "  " cat row 2 nth cat ": " cat row 3 nth cat ;

MEMO: _topics ( -- list )
  eqdata:rows { } [ 1 nth :> g :> acc acc g contains? [ acc ] [ acc g append ] if ] reduce ;

: _variable-line ( v:list -- str )
  v 0 nth ": " cat v 2 nth cat " [" cat v 1 nth cat "]" cat
  v 3 nth len 0 > [ " (default " cat v 3 nth cat ")" cat ] when ;

: list ( topic:str -- str )
  "The equations of one topic, one to a line as id, title and equation. Empty text lists the topics with how many equations each has: mechanics in kinematics, dynamics, rotation, energy, beams and stress; fluids, gas-flow, heat-transfer and gases-thermodynamics; electrostatics, circuits, magnetism and semiconductors; optics and waves; modern-physics, nuclear and chemistry; geometry and solids. An unknown topic is E_RANGE." doc
  "Equations" category
  topic util:trim-space lower :> g
  g len 0 = [
    _topics [ :> x x "  " cat eqdata:rows [ 1 nth x = ] filter len int>str cat ] map "\n" join
  ] [
    eqdata:rows [ 1 nth g = ] filter :> hits
    hits len 0 = [ "no topic " g cat ": give empty text to list the topics" cat fail-range ] when
    hits [ _summary ] map "\n" join
  ] if ;

META: list
  use-when "You want to see which equations the library has for a subject, such as circuits or optics." ;
  expects "A topic name, or empty text for the list of topics" ;
  see-also search show ;
;

: _haystack ( row:list -- str )
  row 0 nth " " cat row 1 nth cat " " cat row 2 nth cat " " cat row 3 nth cat " " cat
  row 4 nth ";" split [ "~" split 2 nth ] map " " join cat lower ;

: search ( query:str -- str )
  "The equations whose id, topic, title, text or variable descriptions hold the text, whatever its case, one to a line as id, title and equation; a line says so when none does. Empty text is E_RANGE." doc
  "Equations" category
  query util:trim-space lower :> want
  want len 0 = [ "give a word to search for, such as pressure" fail-range ] when
  eqdata:rows [ _haystack want index-of 0 >= ] filter :> hits
  hits len 0 = [ "no equation matches " want cat ] [ hits [ _summary ] map "\n" join ] if ;

META: search
  use-when "You know what you want to calculate, such as pressure or wavelength, and want the equations that hold it." ;
  expects "A word, such as pressure" ;
  see-also list show ;
;

: show ( id:str -- str )
  "One equation: its id and title, the equation, each variable with its meaning and SI unit (and the constant it defaults to), the conditions under which it holds and the source. The id is read without regard to case; an unknown or empty one is E_RANGE." doc
  "Equations" category
  id eqdata:row :> row
  { row 0 nth "  " cat row 2 nth cat row 3 nth }
  id eqdata:variables [ _variable-line ] map cat
  "holds when: " row 5 nth cat append
  "source: " row 6 nth cat append
  "\n" join ;

META: show
  use-when "You have the id of an equation and want its variables, units, conditions and source." ;
  expects "An equation id such as kin-velocity" ;
  see-also solve evaluate ;
;

\ ---- solving ----

: solve ( id:str var:str -- str )
  "An equation of the library solved for one of its variables, by solving:isolate: every branch, one to a line, with the conditions it needs after 'if', then the conditions under which the equation holds. An unknown id or variable is E_RANGE, as is a form solving:isolate cannot invert." doc
  "Equations" category
  id eqdata:row :> row
  id var eqdata:variable :> v
  row 3 nth v solving:isolate "\nholds when: " cat row 5 nth cat ;

META: solve
  use-when "You want an equation of the library rearranged for one of its letters." ;
  param var "The variable to solve for, as eqlib:show names it." ;
  expects "An equation id such as kin-velocity" ;
  see-also show evaluate ;
;

\ ---- evaluating ----

: _remark ( t:str -- str )
  "# " t cat ;

: evaluate ( values:str id:str var:str to:str="" guess:str="" -- str )
  "The value of one variable of an equation from the others, given as name=value with units, separated by commas, semicolons or lines: v0=3[m/s], a=2[m/s^2], t=4[s]. A line that starts with # is left out. A constant of the equation (g, G, c, h, R, b) takes its standard value unless it is given. A unit may be any of the base library or a constant of constants:lib, such as eV. Units are converted and checked (E_UNITS); a value without a unit, a missing or unknown name and a value with no real answer are E_RANGE. The answer is in decimals and in SI units, or in the unit `to`; each branch that satisfies the equation is one line. Where no formula gives the variable, one value is found by a search that starts at the guess, or at 0, and a remark says so: there may be others." doc
  "Equations" category
  id var eqdata:variable :> v
  id values v guess to eqform:known :> got
  got "answers" get [ v " = " cat swap "text" get cat ] map
  got "method" get "search" = [
    guess util:trim-space len 0 = [ "0" ] [ guess util:trim-space ] if :> start
    "no formula gives " v cat ": found by a search from " cat start cat ", and there may be other values" cat _remark append
  ] when
  "\n" join ;

META: evaluate
  use-when "You know all but one quantity of a physics or geometry formula and want the missing one, with units checked." ;
  param id "The id of the equation, such as kin-velocity (see eqlib:list)." ;
  param var "The variable to find." ;
  param to "A unit to write the result in, such as km/h; empty means the SI unit of the variable." ;
  param guess "Where to start searching when there is no formula, such as 2e8[m/s]; empty means 0." ;
  expects "Values such as v0=3[m/s], a=2[m/s^2], t=4[s]" ;
  see-also show solve solve-set ;
;

\ ---- linked equations ----

: sets ( set:str -- str )
  "The sets of linked equations: equations that share their letters and are solved together by eqlib:solve-set. Empty text lists them, one to a line as id and title; the id of a set, whatever its case, gives its equations, each variable with its meaning and SI unit (and the constant it defaults to) and the conditions under which they all hold. An unknown id is E_RANGE." doc
  "Equations" category
  set util:trim-space lower :> id
  id len 0 = [ eqform:sets [ "  " join ] map ] [
    id eqform:describe-set :> found
    eqform:sets [ first id = ] filter first "  " join { } swap append
    found first cat
    found 3 nth [ _variable-line ] map cat
    "holds when: " found second cat append
    found 2 nth len 0 > [ "positive: " found 2 nth ", " join cat append ] when
  ] if "\n" join ;

META: sets
  use-when "You want to see which groups of equations can be solved together, or the letters of one of them." ;
  expects "The id of a set, or empty text for the list of sets" ;
  see-also solve-set list ;
;

\ Texts name=value as { name text } pairs, each name one of the set and given once.
: _pairs ( t:str set:str all:list -- list )
  t eqdata:items { } [
    :> item :> acc
    item "=" index-of :> at
    at 0 < [ "write a value as name=value, such as t=4[s], and not " item cat fail-range ] when
    item 0 at slice util:trim-space :> name
    item at 1 + item len slice util:trim-space :> text
    all name contains? not [ set " has no variable " cat name cat ": it has " cat all ", " join cat fail-range ] when
    acc [ first name = ] any? [ name " is given twice" cat fail-range ] when
    text len 0 = [ "give a value for " name cat fail-range ] when
    acc { name text } append
  ] reduce ;

: _solution-lines ( s:record -- list )
  s "values" get [ :> x x first " = " cat x second "text" get cat ] map
  s "steps" get [ "method" get "search" = ] filter [ "names" get ", " join ] map :> searched
  searched len 0 > [
    "found by a search, and there may be other values: " searched ", " join cat _remark append
  ] when
  s "missing" get :> missing
  missing len 0 > [ "not fixed by these values: " missing ", " join cat _remark append ] when ;

: solve-set ( values:str set:str guess:str="" -- str )
  "A set of linked equations (see eqlib:sets) solved for every variable that has no value. The values are name=value with units, separated by commas, semicolons or lines, as eqlib:evaluate takes them; a line that starts with # is left out, and a constant of the set takes its standard value unless it is given. The answer has one line name = value[unit] for each variable found, in decimals and SI units, an angle in the unit of math.angle. Several solutions are all given, each under a remark with its number. Where no formula gives a variable it is found by a search that starts at its guess, or at 0, and a remark says so. A remark names the variables that the values do not fix. An unknown name, a value without a unit and values that fit no solution are E_RANGE." doc
  "Equations" category
  set util:trim-space lower :> id
  id eqform:describe-set 3 nth [ first ] map :> all
  id values id all _pairs guess id all _pairs math:angle eqform:known-set :> found
  found len 1 = [ found first _solution-lines "\n" join ] [
    0 found len range [
      :> k
      { "solution " k 1 + int>str cat " of " cat found len int>str cat _remark } found k nth _solution-lines cat "\n" join
    ] map "\n\n" join
  ] if ;

META: solve-set
  use-when "You know some quantities of a problem with several equations, such as a beam or a projectile, and want all the others at once." ;
  param set "The id of the set, such as straight-line (see eqlib:sets)." ;
  param guess "Where to start searching when there is no formula, as name=value: theta=0.5[rad]. Empty means 0." ;
  expects "Values such as v0=3[m/s], a=2[m/s^2], s=40[m]" ;
  see-also sets evaluate ;
;
