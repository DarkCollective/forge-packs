\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ eqform: the engine of the solver form of the console (UI.md section 5.4). The form has an equation, a field for each
\ variable and one unknown; these words answer it with lists and records, so that the page reads no text. An equation is
\ one of eqlib, by its id, or one that the user writes, whose values may have units or not.
\
\   eqform:library  ( -- list )                      { id topic title equation } of each equation of eqlib
\   eqform:describe ( id:str -- list )               { equation holds-when source variables }
\   eqform:names    ( eq:str -- list )               the variables of an equation as it is written
\   eqform:known    ( id values var guess to -- record )  an equation of eqlib solved for var
\   eqform:written  ( eq given var guess to -- record )   a written equation solved for var
\
\ An answer record has method (formula or search), answers and notes. Each answer is { value text decimal conditions }:
\ the value for the stack, its text, its decimal when the text is not one, and the conditions it needs.
IN: eqform

\ ---- the library ----

: library ( -- list )
  "The id, topic, title and text of every equation of eqlib." doc
  "Equations" category
  eqlib:rows [ 0 4 slice ] map ;

: describe ( id:str -- list )
  "An equation of eqlib as { equation holds-when source variables }, each variable { name unit description constant }." doc
  "Equations" category
  id lower :> n
  eqlib:rows [ 0 nth n = ] filter :> hits
  hits len 0 = [ "no equation " n cat fail-range ] when
  hits first :> row
  { row 3 nth row 5 nth row 6 nth n eqlib:variables } ;

\ ---- a written equation ----

: _trimmed ( t:str -- str )
  t [ space? ] trim-start [ space? ] trim-end ;

: _constants ( -- list ) { "pi" "e" "i" } ;

\ The two sides; an expression alone is a side that equals 0.
: _sides ( eq:str -- list )
  eq "=" split [ _trimmed ] map :> sides
  sides len 2 > sides [ len 0 = ] any? or [
    "write one equation, such as F = m*a (use * for products)" fail-range
  ] when
  sides len 1 = [ sides "0" append ] [ sides ] if ;

: names ( eq:str -- list )
  "The variables of a written equation, in the order in which they first stand in it." doc
  "Equations" category
  eq _sides [ sym:parse drop ] each
  eq _sides " + " join solve:names-of [ _constants swap contains? not ] filter
  { } [ :> x :> acc acc x contains? [ acc ] [ acc x append ] if ] reduce ;

\ ---- numbers ----

: _quantity? ( x:any -- bool )
  [ x qty:unit "1" <> ] [ drop false ] try ;

\ A value as a decimal, keeping its unit.
: _decimal ( x:any -- any )
  x _quantity? [ x qty:value math:>num x qty:unit eqlib:units qty:make-with ] [ x math:>num ] if ;

: _real ( x:any -- any )
  x math:re math:>num :> re
  x math:im math:>num abs re abs 1.0e-9 * 1.0e-12 + <= [ re ] [ false ] if ;

\ The number of a value in base units, false when it is not real.
: _size ( x:any -- any )
  x _quantity? [ x qty:base qty:value ] [ x ] if _real ;

: _number-text ( x:num -- str )
  x value:to-text :> t
  t ".0" ends-with? [ t 0 t len 2 - slice ] [ t ] if ;

\ A value as text, without the .0 of a whole decimal.
: _text ( x:any -- str )
  {
    [ x type "num" = ] [ x _number-text ]
    [ x type "ext" = ] [
      x _quantity? [ x qty:value type "num" = ] [ false ] if
      [ x qty:value _number-text "[" cat x qty:unit cat "]" cat ] [ x ext>text ] if
    ]
    [ x value:to-text ]
  } cond ;

\ ---- the search ----

\ The difference of the sides where the unknown is t, as { difference size }, or false where it has no real value.
\ An error of units is one for every t, so it is passed on.
: _gap ( l:any r:any v:str env:record unit:str t:num -- any )
  [
    env v unit "1" = [ t ] [ t unit eqlib:units qty:make-with ] if put :> at
    l at sym:eval :> a
    r at sym:eval :> b
    a b - _size :> d
    a _size b _size :> y :> x
    d type "bool" = x type "bool" = or y type "bool" = or
    [ false ] [ { d x abs y abs max } ] if
  ] [ :> err err "code" get "E_UNITS" = [ err "message" get fail-range ] when false ] try ;

: _two ( a:any b:any -- list ) { a b } ;

: _sign ( gap:any -- int )
  gap type "bool" = [ 0 ] [ gap first :> d { [ d 0.0 > ] [ 1 ] [ d 0.0 < ] [ -1 ] [ 0 ] } cond ] if ;

\ Halve [a, b], whose ends differ in sign, until it no longer gets smaller; { t gap } at the end, or false at a hole.
: _halve ( f:quot a:num b:num sa:int -- any )
  { a b 0 }
  [
    :> st
    st first st second + 2.0 / :> m
    m st first = m st second = or st 2 nth 200 >= or [ st false ] [
      m f call _sign :> s
      { [ s 0 = ] [ { m m 200 } ] [ s sa = ] [ { m st second st 2 nth 1 + } ] [ { st first m st 2 nth 1 + } ] } cond true
    ] if
  ] loop :> st
  st first f call :> ga
  st second f call :> gb
  ga type "bool" = gb type "bool" = or [ false ] [
    ga first abs gb first abs <= [ st first ga ] [ st second gb ] if :> gap :> t
    t gap _two
  ] if ;

\ A sign change is a root when the sides meet there, and not a pole or a jump.
: _meets? ( gap:list ga:list gb:list -- bool )
  gap first abs :> d
  d gap second 1.0e-9 * <= d ga first abs gb first abs min 1.0e-6 * <= or ;

\ An exact zero counts when the sides differ on both sides of it: exp(-x) that has rounded to 0 is no root of exp(-x)=0.
: _true-zero? ( f:quot t:num -- bool )
  t abs 1.0e-6 * 1.0e-9 max :> h
  t h - f call _sign 0 <> t h + f call _sign 0 <> and ;

\ The root between two neighbours of the search, or false.
: _between ( f:quot a:num ga:any b:num gb:any -- any )
  ga _sign gb _sign * -1 = [
    f a b ga _sign _halve :> hit
    hit type "bool" = [ false ] [ hit second ga gb _meets? [ hit first ] [ false ] if ] if
  ] [ false ] if ;

\ A point of the search that is a root itself, or false.
: _on ( f:quot t:num gap:any -- any )
  gap type "bool" = [ false ] [ gap _sign 0 = [ f t _true-zero? [ t ] [ false ] if ] [ false ] if ] if ;

\ One step outwards on one side: { t gap hit } from the last point there.
: _outwards ( f:quot last:list next:num -- list )
  next f call :> gap
  f last first last second next gap _between :> hit
  hit type "bool" = [ f next gap _on ] [ hit ] if :> found
  { next gap found } ;

\ The state is { up low k }: the last point on each side and the number of steps.
: _spread ( f:quot guess:num h:num st:list -- list )
  h 1.5 st 2 nth int>num fpow * :> far
  { f st first guess far + _outwards f st second guess far - _outwards st 2 nth 1 + } ;

: _hit ( st:list -- any )
  st first 2 nth :> a
  a type "bool" = [ st second 2 nth ] [ a ] if ;

\ The root next to the guess: steps that grow on both sides of it, until two neighbours differ in sign.
: _search ( f:quot guess:num v:str -- num )
  guess 0.0 = [ 1.0e-6 ] [ guess abs 1.0e-3 * ] if :> h
  guess f call :> start
  { { guess start f guess start _on } { guess start false } 0 }
  [ :> st st _hit type "bool" = st 2 nth 90 < and [ f guess h st _spread true ] [ st false ] if ]
  loop _hit :> found
  found type "bool" = [
    "no value of " v cat " was found from the guess " cat guess _number-text cat ": try another guess" cat fail-range 0.0
  ] [ found ] if ;

\ ---- answers ----

\ The size of a value, complex or not, in base units.
: _norm ( x:any -- num )
  x _quantity? [ x qty:base qty:value ] [ x ] if abs math:>num ;

: _answer ( value:any conds:list -- record )
  value _text :> text
  [ value _decimal dup _norm drop _text ] [ drop "" ] try :> decimal
  { { "value" value } { "text" text } { "decimal" decimal text = [ "" ] [ decimal ] if } { "conditions" conds } } >record ;

: _result ( method:str answers:list notes:list -- record )
  { { "method" method } { "answers" answers } { "notes" notes } } >record ;

\ A value in the unit `to`, when one is asked for.
: _in-unit ( x:any to:str -- any )
  to len 0 = [ x ] [ x to eqlib:units qty:convert-with ] if ;

\ The guess as a number of the unit, or 0.0 when there is none.
: _guess-in ( guess:str unit:str -- num )
  {
    [ guess len 0 = ] [ 0.0 ]
    [ guess "[" index-of 0 >= ] [ guess eqlib:quantity unit eqlib:units qty:convert-with qty:value math:>num ]
    [ guess sym:parse { } >record sym:eval math:>num ]
  } cond ;

: known ( id:str values:str var:str guess:str to:str -- record )
  "An equation of eqlib solved for var from the values name=value[unit], as eqlib:evaluate does, or by a search from the guess when there is no formula." doc
  "Equations" category
  to _trimmed :> want
  values id var [
    :> unit :> env :> v :> eq
    eq _sides :> sides
    sides first sym:parse :> l
    sides second sym:parse :> r
    [ :> t l r v env "1" t _gap ] guess _trimmed unit _guess-in v _search
  ] eqlib:numbers :> got
  got "unit" get :> unit
  got "method" get
  got "values" get [
    :> x
    unit "1" = [ x ] [ x unit eqlib:units qty:make-with ] if want _in-unit { } _answer
  ] map { } _result ;

\ The values of a written equation: a record of name to quantity, number or expression.
: _values ( given:list -- record )
  given { } >record [
    :> item :> acc
    item first :> name
    item second _trimmed :> t
    t len 0 = [ acc ] [
      acc name t "[" index-of 0 >= [ t eqlib:quantity ] [ t sym:parse { } >record sym:eval ] if put
    ] if
  ] reduce ;

: _missing ( eq:str var:str env:record -- list )
  eq names [ :> n n var <> env n has-key? not and ] filter ;

\ Whether the two sides agree at the value: a branch of a formula with quantities put in is checked here.
: _holds? ( l:any r:any at:record -- bool )
  [
    l at sym:eval :> a
    r at sym:eval :> b
    a b - _decimal _norm a _decimal _norm b _decimal _norm max 1.0e-9 * 1.0e-300 + <=
  ] [ drop false ] try ;

: _condition ( c:any -- str )
  c sym:>str :> t
  t "neq(" starts-with? t ",0)" ends-with? and [ t 4 t len 3 - slice " != 0" cat ] [ t ] if ;

\ The solutions of solve:isolate, or false when the unknown cannot be isolated.
: _isolated ( eq:any var:str -- any )
  [ eq var solve:isolate ] [ drop false ] try ;

\ The solutions of a result that has some.
: _solutions ( res:record var:str -- list )
  res "status" get {
    "all" [ "every value of " var cat " satisfies the equation" cat fail-range { } ]
    "none" [ "no value of " var cat " satisfies the equation: " cat res "reason" get cat fail-range { } ]
    [ res "solutions" get ]
  } case ;

\ Without units the numbers go into the equation first, and a variable with no value stays a letter.
: _plain-answers ( res:record var:str to:str -- record )
  to len 0 > [ "a unit for the answer needs values with units" fail-range ] when
  "formula" res var _solutions [ :> b b "value" get b "conditions" get [ _condition ] map _answer ] map
  res "notes" get _result ;

\ An expression that holds quantities, such as sqrt(2[m^2]), as one quantity in decimals.
: _measure ( x:any -- any )
  x _quantity? x math:exact? not or [ x ] [ x _decimal :> d d _quantity? [ d ] [ x ] if ] if ;

\ The value of a branch with the quantities put in, or false when it has none or the sides do not agree there.
: _put-in ( b:record l:any r:any var:str env:record -- any )
  [ b "value" get env sym:eval ] [ drop false ] try :> x
  x type "bool" = [ false ] [ l r env var x put _holds? [ x _measure ] [ false ] if ] if ;

\ With units the equation is solved with letters, and the quantities go into each branch.
: _unit-answers ( res:record l:any r:any var:str env:record to:str -- record )
  res var _solutions [ l r var env _put-in ] map [ type "bool" <> ] filter :> found
  found len 0 = [
    "no value of " var cat " satisfies the equation with these values" cat fail-range
  ] when
  "formula" found [ to _in-unit { } _answer ] map res "notes" get _result ;

: _guess-unit ( guess:str to:str units:bool var:str -- str )
  guess "[" index-of :> at
  {
    [ at 0 >= ] [ guess at 1 + guess len 1 - slice ]
    [ to len 0 > ] [ to ]
    [ units guess len 0 = and ] [ "there is no formula for " var cat ": give a guess with its unit, such as 1[m], or 1 for a plain number" cat fail-range "1" ]
    [ "1" ]
  } cond ;

: _searched ( l:any r:any var:str env:record guess:str to:str units:bool -- record )
  guess to units var _guess-unit :> unit
  env keys { } >record [ :> k :> acc acc k env k get _decimal put ] reduce :> numbers
  [ :> t l r var numbers unit t _gap ] guess unit _guess-in var _search :> x
  "search" { } unit "1" = [ x ] [ x unit eqlib:units qty:make-with ] if to _in-unit { } _answer append { } _result ;

: written ( eq:str given:list var:str guess:str to:str -- record )
  "A written equation solved for var, given { name text } pairs. Numbers without units may leave other variables as letters; a value such as 3[m] makes every value needed. When the equation cannot be solved by a formula, the root next to the guess is searched for." doc
  "Equations" category
  eq _sides :> sides
  sides first sym:parse :> l
  sides second sym:parse :> r
  eq names var contains? not [ "the equation has no variable " var cat fail-range ] when
  guess _trimmed :> start
  to _trimmed :> want
  given [ first var <> ] filter _values :> env
  eq var env _missing :> missing
  env keys [ env swap get _quantity? ] any? start "[" index-of 0 >= or want len 0 > or :> units
  units missing len 0 > and [ "give a value for " missing ", " join cat fail-range ] when
  l r sym:eq units [ env sym:where ] unless var _isolated :> res
  {
    [ res type "bool" = missing len 0 > and ]
    [ "there is no formula for " var cat ": give a value for " cat missing ", " join cat fail-range { } >record ]
    [ res type "bool" = ] [ l r var env start want units _searched ]
    [ units ] [ res l r var env want _unit-answers ]
    [ res var want _plain-answers ]
  } cond ;
