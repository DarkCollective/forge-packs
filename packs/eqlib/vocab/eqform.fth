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
\   eqform:sets         ( -- list )                 { id title } of each ready set of linked equations
\   eqform:describe-set ( id -- list )              { equations holds-when positive variables }
\   eqform:set-names    ( text -- list )            the variables of written equations, one equation to a line
\   eqform:known-set    ( id given guesses angle -- list )  a ready set solved for every variable without a value
\   eqform:written-set  ( text given guesses -- list )      the same for written equations
\
\ given and guesses are { name text } pairs. Each solution of a set is a record of values ({ name answer } pairs), steps
\ ({ names equations method }, in the order in which they were found) and missing (the names that nothing fixes).
\
\ An answer record has method (formula or search), answers and notes. Each answer is { value text decimal conditions }:
\ the value for the stack, its text, its decimal when the text is not one, and the conditions it needs.
IN: eqform

\ ---- the library ----

: library ( -- list )
  "The id, topic, title and text of every equation of eqlib." doc
  "Equations" category
  eqdata:rows [ 0 4 slice ] map ;

: describe ( id:str -- list )
  "An equation of eqlib as { equation holds-when source variables }, each variable { name unit description constant }." doc
  "Equations" category
  id lower :> n
  eqdata:rows [ 0 nth n = ] filter :> hits
  hits len 0 = [ "no equation " n cat fail-range ] when
  hits first :> row
  { row 3 nth row 5 nth row 6 nth n eqdata:variables } ;

\ ---- a written equation ----

: _constants ( -- list ) { "pi" "e" "i" } ;

\ The two sides; an expression alone is a side that equals 0.
: _sides ( eq:str -- list )
  eq "=" split [ util:trim-space ] map :> sides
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
  x _quantity? [ x qty:value math:>num x qty:unit eqdata:units qty:make-with ] [ x math:>num ] if ;

: _real ( x:any -- any )
  [ x math:re math:>num x ] [ drop x math:>num dup math:re swap ] try :> z :> re
  z math:im math:>num abs re abs 1.0e-9 * 1.0e-12 + <= [ re ] [ false ] if ;

\ The number of a value in base units, false when it is not real.
: _size ( x:any -- any )
  x _quantity? [ x qty:base qty:value ] [ x ] if _real ;

\ A value as text, without the .0 of a whole decimal.
: _text ( x:any -- str )
  {
    [ x type "num" = ] [ x solve:number-text ]
    [ x type "ext" = ] [
      x _quantity? [ x qty:value type "num" = ] [ false ] if
      [ x qty:value solve:number-text "[" cat x qty:unit cat "]" cat ] [ x ext>text ] if
    ]
    [ x value:to-text ]
  } cond ;

\ ---- the search ----

\ The difference of the sides at the values, as { difference size }, or false where it has no real value.
\ An error of units is one for every value, so it is passed on.
: _apart ( l:any r:any at:record -- any )
  [
    l at sym:eval :> a
    r at sym:eval :> b
    a b - _size :> d
    a _size b _size :> y :> x
    d type "bool" = x type "bool" = or y type "bool" = or
    [ false ] [ { d x abs y abs max } ] if
  ] [ :> err err "code" get "E_UNITS" = [ err "message" get fail-range ] when false ] try ;

\ The same where the unknown v is t of the unit.
: _gap ( l:any r:any v:str env:record unit:str t:num -- any )
  l r env v unit "1" = [ t ] [ t unit eqdata:units qty:make-with ] if put _apart ;

: _two ( a:any b:any -- list ) { a b } ;

: _three ( a:any b:any c:any -- list ) { a b c } ;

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
    "no value of " v cat " was found from the guess " cat guess solve:number-text cat ": try another guess" cat fail-range 0.0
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

\ The quantities of a record in base units, in which a root such as sqrt(W/ohm) has a unit.
: _in-base ( env:record -- record )
  env keys env [ :> k :> acc acc k env k get dup _quantity? [ qty:base ] when put ] reduce ;

: _named-units ( -- list ) { "A" "V" "ohm" "W" "J" "N" "Pa" "C" "F" "H" "T" "Wb" "kg" } ;

\ A quantity of a composed unit such as V^2/W in the named unit that it is, here ohm. N*m stays, as it may be a torque.
: _named ( x:any -- any )
  x _quantity? [ x qty:unit ] [ "1" ] if :> u
  u "N*m" = u "*" index-of 0 < u "/" index-of 0 < and u "^" index-of 0 < and or [ x ] [
    _named-units x [
      :> name :> acc
      acc qty:unit u <> [ acc ] [ [ x name eqdata:units qty:convert-with ] [ drop x ] try ] if
    ] reduce
  ] if ;

\ A value in the unit `to`, when one is asked for.
: _in-unit ( x:any to:str -- any )
  to len 0 = [ x ] [ x to eqdata:units qty:convert-with ] if ;

\ The guess as a number of the unit, or 0.0 when there is none.
: _guess-in ( guess:str unit:str -- num )
  {
    [ guess len 0 = ] [ 0.0 ]
    [ guess "[" index-of 0 >= ] [ guess eqdata:quantity unit eqdata:units qty:convert-with qty:value math:>num ]
    [ guess sym:parse { } >record sym:eval math:>num ]
  } cond ;

: known ( id:str values:str var:str guess:str to:str -- record )
  "An equation of eqlib solved for var from the values name=value[unit], as eqlib:evaluate does, or by a search from the guess when there is no formula." doc
  "Equations" category
  to util:trim-space :> want
  values id var [
    :> unit :> env :> v :> eq
    eq _sides :> sides
    sides first sym:parse :> l
    sides second sym:parse :> r
    [ :> t l r v env "1" t _gap ] guess util:trim-space unit _guess-in v _search
  ] eqdata:numbers :> got
  got "unit" get :> unit
  got "method" get
  got "values" get [
    :> x
    unit "1" = [ x ] [ x unit eqdata:units qty:make-with ] if want _in-unit { } _answer
  ] map { } _result ;

\ The values of a written equation: a record of name to quantity, number or expression.
: _values ( given:list -- record )
  given { } >record [
    :> item :> acc
    item first :> name
    item second util:trim-space :> t
    t len 0 = [ acc ] [
      acc name t "[" index-of 0 >= [ t eqdata:quantity ] [ t sym:parse { } >record sym:eval ] if put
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
  "formula" res var _solutions [ :> b b "value" get b "conditions" get [ solve:condition-text ] map _answer ] map
  res "notes" get _result ;

\ An expression that holds quantities, such as sqrt(2[m^2]), as one quantity in decimals.
: _measure ( x:any -- any )
  x _quantity? x math:exact? not or [ x ] [ x _decimal :> d d _quantity? [ d ] [ x ] if ] if ;

\ The value of a branch with the quantities put in, or false when it has none or the sides do not agree there.
: _put-in ( b:record l:any r:any var:str env:record -- any )
  [ b "value" get env sym:eval ] [ drop false ] try :> x
  x type "bool" = [ false ] [ l r env var x put _holds? [ x _measure ] [ false ] if ] if ;

\ The values of the branches with the quantities put in.
: _all-put-in ( res:record l:any r:any var:str env:record -- list )
  res var _solutions [ l r var env _put-in ] map [ type "bool" <> ] filter ;

\ With units the equation is solved with letters, and the quantities go into each branch, in base units when their own fail.
: _unit-answers ( res:record l:any r:any var:str env:record to:str -- record )
  res l r var env _all-put-in :> own
  own len 0 = [ res l r var env _in-base _all-put-in [ _named ] map ] [ own ] if :> found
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
  "search" { } unit "1" = [ x ] [ x unit eqdata:units qty:make-with ] if to _in-unit { } _answer append { } _result ;

\ When the numbers leave no solution, the letters may: solve:isolate takes a coefficient below 1e-12, such as G, for 0.
: _lettered-answers ( res:record l:any r:any var:str env:record -- record )
  l r sym:eq var _isolated :> other
  other type "record" = [ other "status" get "solutions" = ] [ false ] if
  [ other l r var env _all-put-in ] [ { } ] if :> found
  found len 0 = [ res var _solutions drop ] when
  "formula" found [ { } _answer ] map { } _result ;

: written ( eq:str given:list var:str guess:str to:str -- record )
  "A written equation solved for var, given { name text } pairs. Numbers without units may leave other variables as letters; a value such as 3[m] makes every value needed. When the equation cannot be solved by a formula, the root next to the guess is searched for." doc
  "Equations" category
  eq _sides :> sides
  sides first sym:parse :> l
  sides second sym:parse :> r
  eq names var contains? not [ "the equation has no variable " var cat fail-range ] when
  guess util:trim-space :> start
  to util:trim-space :> want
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
    [ res "status" get "none" = missing len 0 = and env keys len 0 > and ]
    [ res l r var env _lettered-answers ]
    [ res var want _plain-answers ]
  } cond ;

\ ==== linked equations ====
\
\ A set is solved by a list of states, { env open steps }: the values known, the equations still open and how each value
\ was found. An equation whose variables are all known is a check, and a state that fails one is dropped. One with a single
\ unknown gives a state for each of its real solutions. When there is none, two or more equations with as many
\ unknowns are solved together, by elimination. What is left when nothing more can be found is a solution.

\ ---- the ready sets: the equations of a set use each letter in one meaning ----

\ id | title | equations | variables that are positive | when they all hold
: _set-table ( -- str )
  "straight-line|Motion with constant acceleration|kin-velocity kin-displacement kin-speed kin-average||the acceleration is constant and the motion is along a straight line
projectile|Projectile over level ground|kin-range kin-peak kin-flight|v0 theta g R H Tf|the projectile lands at the height it left, uniform gravity and no air resistance
moving-mass|Force, momentum and energy of a moving mass|dyn-newton2 dyn-momentum en-kinetic|m|the mass is constant, the frame is inertial and speeds are far below that of light
circular-orbit|Circular orbit|dyn-orbit-speed dyn-orbit-period|v G M r Tp|a circular orbit about a much heavier body
spring|Mass on a spring|dyn-hooke en-spring wv-mass-spring|k m Tp|within the elastic limit, no damping and a light spring
series-resistors|Two resistors in series|el-ohm el-power el-series|R R1 R2|ohmic resistors, steady current and the same current in both
parallel-resistors|Two resistors in parallel|el-ohm el-power el-parallel|R R1 R2|ohmic resistors, steady current and the same voltage across both
plate-capacitor|Parallel-plate capacitor|el-capacitance el-plates el-capacitor-energy|C kappa eps0 A d U|the plates are wide beside their separation and carry equal and opposite charge
ac-series|Series circuit on alternating current|el-reactance-l el-reactance-c el-impedance el-resonance|XL XC f L C Z R f0|a series RLC circuit in the sinusoidal steady state
thin-lens|Thin lens and its image|op-lens op-magnification||a thin lens and rays near the axis
string-wave|Wave on a string|wv-speed wv-angular wv-string|v f lambda omega Ft mu|small periodic transverse waves on a flexible string
ideal-gas|Ideal gas and its molecules|th-ideal th-kinetic th-rms|p V n R T K kB vr M|a dilute gas in equilibrium
circle|Circle|geo-circle-area geo-circumference|A r Cc|a flat circle
sphere|Sphere|geo-sphere-volume geo-sphere-area|V r A|a sphere
turning|Turning with constant angular acceleration|rot-speed kin-rotation rot-speed-angle||the angular acceleration is constant
elastic-collision|Head-on elastic collision|dyn-elastic-first dyn-elastic-second|m1 m2|a head-on collision that keeps the kinetic energy
beam-centre|Rectangular beam with a load at the middle|bm-inertia-rectangle bm-simple-centre bm-simple-centre-moment bm-bending-stress|Ia b h dfl P L Ey M sb y|both ends rest on supports, bending only and a small deflection
cantilever|Rectangular cantilever with a load at the end|bm-inertia-rectangle bm-cantilever-end bm-cantilever-end-slope bm-cantilever-end-moment bm-bending-stress|Ia b h dfl P L Ey theta M sb y|one end fixed and one free, bending only and a small deflection
shaft|Twisted round shaft|st-polar-circle st-torsion st-twist|Jp do di tau Tq r theta L Gs|an elastic round shaft
plane-stress|Principal stresses in a plane|st-max-shear st-stress-sum st-principal-shear st-von-mises|tm sv|plane stress in a ductile material
isentropic-flow|Isentropic flow of a gas|gf-mach gf-sound gf-temperature gf-pressure gf-density|Ma v a gamma Rs T Tt p pt rho rhot|an ideal gas, reversible flow with no heat exchanged
normal-shock|Normal shock wave|gf-shock-mach gf-shock-pressure gf-shock-density|M1 M2 gamma p1 p2 rho1 rho2|an ideal gas and M1 above 1
magnetic-orbit|Charge circling in a magnetic field|mg-orbit mg-orbit-period|r m v q B Tp|a uniform field and speeds far below that of light
transformer|Ideal transformer|el-transformer el-transformer-current|Vs Vp Ns Np Is Ip|an ideal transformer
junction|Depletion layer of a junction|sc-built-in sc-depletion sc-junction-capacitance|Vbi kB T Na Nd ni q Wd eps C A|an abrupt junction with a reverse voltage
mos-saturation|MOS transistor in saturation|sc-mos-saturation sc-mos-transconductance|Id mun Cox W mb L gm|a long channel and Vds above (Vgs-Vt)/mb
fast-particle|Particle near the speed of light|mp-momentum mp-energy mp-energy-parts mp-energy-momentum|p m v c E K|any speed below that of light
radioactivity|Decay of a radioactive sample|nu-half-life nu-decay nu-activity|Th lam N N0 t Ac|a large number of nuclei
cell|Electrochemical cell|ch-nernst ch-cell-energy|R T Qr n F|a cell that delivers no current
triangle|Triangle and its circles|geo-half-perimeter geo-heron geo-inscribed geo-circumscribed|s a b c A r R|a flat triangle" ;

MEMO: _set-rows ( -- list )
  _set-table "\n" split [ "|" split ] map ;

: _set ( id:str -- list )
  _set-rows [ first id = ] filter :> hits
  hits len 0 = [ "no set " id cat ": see eqlib:sets" cat fail-range ] when
  hits first ;

: sets ( -- list )
  "The id and title of every ready set of linked equations." doc
  "Equations" category
  _set-rows [ 0 2 slice ] map ;

: _joined ( lists:list -- list )
  lists { } [ cat ] reduce ;

\ The variables of a set, each once, with the meaning it has where it stands first.
: _set-variables ( ids:list -- list )
  ids [ eqdata:variables ] map _joined { } [
    :> v :> acc
    acc [ first v first = ] any? [ acc ] [ acc v append ] if
  ] reduce ;

: describe-set ( id:str -- list )
  "A ready set as { equations holds-when positive variables }: the equations with their titles, when they hold, the names of the variables that are positive, and the variables as eqform:describe gives them." doc
  "Equations" category
  id _set :> set
  set 2 nth util:words :> ids
  {
    ids [ describe first ] map
    set 4 nth
    set 3 nth util:words
    ids _set-variables
  } ;

\ ---- a problem: { sides names units positive guesses } ----

\ The lines of written equations.
: _lines ( t:str -- list )
  t util:lines :> lines
  lines len 0 = [ "write one equation to a line" fail-range ] when
  lines len 12 > [ "a set has at most 12 equations" fail-range ] when
  lines ;

: set-names ( t:str -- list )
  "The variables of written equations, one equation to a line, in the order in which they first stand there." doc
  "Equations" category
  t _lines [ names ] map _joined util:distinct ;

\ ---- values ----

: _has-units? ( env:record -- bool )
  env keys [ env swap get _quantity? ] any? ;

: _decimals ( env:record -- record )
  env keys { } >record [ :> k :> acc acc k env k get _decimal put ] reduce ;

: _same? ( a:any b:any -- bool )
  a _size :> x
  b _size :> y
  x type "bool" = y type "bool" = or [ false ] [ x y - abs x abs y abs max 1.0e-9 * <= ] if ;

\ The real values of a list, each once.
: _real-values ( found:list -- list )
  found { } [
    :> x :> acc
    x _size type "bool" = acc [ x _same? ] any? or [ acc ] [ acc x append ] if
  ] reduce ;

\ How much the difference moves when one value moves by a millionth: the size that rounding is measured by.
: _shift-by ( l:any r:any env:record name:str base:num -- num )
  l r env name env name get _decimal 1.000001 * put _apart :> moved
  moved type "bool" = [ 0.0 ] [ moved first base - abs ] if ;

\ How far rounding of the values can move the difference.
: _slack ( l:any r:any names:list env:record base:num -- num )
  names 0.0 [ :> n l r env n base _shift-by + ] reduce 0.01 * ;

\ Whether an equation with every value known holds, up to the rounding of its values.
: _agrees? ( side:list names:list env:record -- bool )
  side first :> l
  side second :> r
  l r env _apart :> gap
  {
    [ gap type "bool" = ] [ false ]
    [ gap first abs gap second 1.0e-9 * <= ] [ true ]
    [ l r names env gap first _slack gap first abs >= ]
  } cond ;

\ ---- one equation in one unknown ----

\ The values of a branch list with the known values put in.
: _branches ( res:record env:record -- list )
  res "solutions" get [ :> b [ b "value" get env sym:eval _measure ] [ drop false ] try ] map
  [ type "bool" <> ] filter ;

\ The values at which the equation holds.
: _fitting ( found:list side:list names:list v:str env:record -- list )
  found [ :> x side names env v x put _agrees? ] filter ;

\ The values that the solutions of an isolated equation give, or false when there is no formula or every value will do.
: _from-result ( res:any side:list names:list v:str env:record -- any )
  {
    [ res type "bool" = ] [ false ]
    [ res "status" get "all" = ] [ false ]
    [ res "status" get "none" = ] [ { } ]
    [ res env _branches _real-values side names v env _fitting ]
  } cond ;

: _some? ( found:any -- bool )
  found type "list" = [ found len 0 > ] [ false ] if ;

\ By a formula: a list of real values, or false. The numbers go in first, which lets a coefficient vanish. When that
\ gives nothing the equation is solved with letters, since solve:isolate takes a number below 1e-12, such as G, for 0.
: _by-formula ( side:list names:list v:str env:record -- any )
  side first side second sym:eq :> eq
  env _has-units? env keys len 0 = or :> lettered
  lettered [ false ] [ eq env sym:where v _isolated side names v env _from-result ] if :> first-try
  first-try _some? [ first-try ] [
    eq v _isolated side names v env _from-result :> second-try
    lettered second-try _some? or [ second-try ] [ first-try ] if
  ] if ;

\ By a search: a list of one value, or false. A positive unknown is searched for by its logarithm.
: _by-search ( side:list v:str env:record guess:str positive:bool -- any )
  [
    guess "[" index-of 0 >= [ guess "[" index-of 1 + guess len 1 - guess -rot slice ] [ "1" ] if :> unit
    env _has-units? guess len 0 = and [ "no guess" fail-range ] when
    env _decimals :> numbers
    side first :> l
    side second :> r
    guess len 0 = [ 1.0 ] [ guess unit _guess-in ] if :> start
    positive start 0.0 > and [
      [ :> u u 700.0 > [ false ] [ l r v numbers unit u exp _gap ] if ] start ln v _search exp
    ] [ [ :> t l r v numbers unit t _gap ] start v _search ] if :> x
    unit "1" = [ x ] [ x unit eqdata:units qty:make-with ] if :> value
    { value }
  ] [ drop false ] try ;

\ ---- several equations together ----

\ A branch is { sides unknowns taken }. Put the value x of v in the equations other than the one at `at`.
: _taken ( branch:list at:int v:str x:any -- list )
  { { v x } } >record :> put-in
  branch first [ :> i :> s i at = [ { } ] [ s [ put-in sym:where ] map ] if ] mapi [ len 0 > ] filter
  branch second [ v <> ] filter
  branch 2 nth v x _two append
  _three ;

\ Take the unknown v out of the other equations by each solution of one of them, or false.
: _eliminate ( branch:list at:int v:str -- any )
  branch first :> sides
  sides at nth :> one
  one first one second sym:eq v _isolated :> res
  {
    [ res type "bool" = ] [ false ]
    [ res "status" get "solutions" <> ] [ false ]
    [ res "solutions" get [ "value" get branch at rot v swap _taken ] map ]
  } cond ;

\ The first way, from the turn-th on, to take one unknown out of a branch, or false.
: _reduce-branch ( branch:list turn:int -- any )
  branch first len :> k
  branch second len :> n
  0 k n * range false [
    :> i :> got
    got type "bool" <> [ got ] [
      i turn + k n * mod :> j
      branch j n div branch second j n mod nth _eliminate
    ] if
  ] reduce ;

\ Every branch taken down to one equation, or false.
: _reduce-all ( branch:list turn:int -- any )
  1 branch first len range { branch } [
    drop :> all
    all type "bool" = [ false ] [
      all [ turn _reduce-branch ] map :> next
      next [ type "bool" = ] any? [ false ] [ next _joined ] if
    ] if
  ] reduce ;

\ The values known once the last unknown of a branch is x: the others are taken back in turn.
: _back ( branch:list env:record x:any -- record )
  branch 2 nth rev env branch second first x put [
    :> pair :> acc
    acc pair first pair second acc sym:eval _measure put
  ] reduce ;

: _all-agree? ( sides:list unknowns:list env:record -- bool )
  unknowns [ env swap get _size type "bool" = ] any? [ false ] [ sides [ unknowns env _agrees? ] all? ] if ;

\ Whether the equations hold at x, which is no solution but a value taken at random: then they do not fix the unknowns.
: _loose-at? ( branch:list sides:list unknowns:list env:record x:any -- bool )
  [ sides unknowns branch env x _back _all-agree? ] [ drop false ] try ;

: _samples ( found:any env:record -- list )
  env _has-units? [ { } ] [ { 1.37 0.53 -1.7 12.3 } ] if
  found type "list" = [ found [ :> x x 1.1 * x 0.9 * _two ] map _joined cat ] when ;

\ The solutions { values method } of a branch with one equation left, "loose" when the equations depend on each other,
\ or false when it cannot be solved. `search` allows a search where there is no formula.
: _finish-branch ( branch:list sides:list unknowns:list env:record guesses:record positive:list search:bool -- any )
  branch first first :> side
  branch second first :> v
  side env keys v append v env _by-formula :> found
  found env _samples [ :> x branch sides unknowns env x _loose-at? ] any? [ "loose" ] [
    found type "bool" = search and [
      side v env guesses v has-key? [ guesses v get ] [ "" ] if positive v contains? _by-search
    ] [ found ] if :> all
    found type "bool" = [ "search" ] [ "formula" ] if :> method
    all type "bool" = [ false ] [
      all [ :> x [ branch env x _back method _two ] [ drop false ] try ] map [ type "bool" <> ] filter
    ] if
  ] if ;

\ One turn of the elimination, from the turn-th choice on: { env method } of each solution, "loose" or false.
: _together-from ( put-in:list sides:list unknowns:list env:record guesses:record positive:list search:bool turn:int -- any )
  put-in unknowns { } _three turn _reduce-all :> all
  all type "bool" = [ false ] [
    all [ sides unknowns env guesses positive search _finish-branch ] map :> done
    {
      [ done [ type "str" = ] any? ] [ "loose" ]
      [ done [ type "bool" = ] any? ] [ false ]
      [ done _joined [ first sides swap unknowns swap _all-agree? ] filter ]
    } cond
  ] if ;

\ The more equations, the longer a turn takes.
: _max-turns ( k:int -- int )
  12 k div 2 max ;

\ Some turns, until one gives solutions or finds that there are none.
: _turns ( put-in:list sides:list unknowns:list env:record guesses:record positive:list search:bool -- any )
  0 sides len unknowns len * sides len _max-turns min range false [
    :> turn :> got
    got type "bool" <> [ got ] [
      [ put-in sides unknowns env guesses positive search turn _together-from ] [ drop false ] try
    ] if
  ] reduce ;

\ Formulas come before a search, which gives one value where there may be more.
: _both-turns ( put-in:list sides:list unknowns:list env:record guesses:record positive:list -- any )
  put-in sides unknowns env guesses positive false _turns :> exact
  exact type "bool" <> [ exact ] [ put-in sides unknowns env guesses positive true _turns ] if ;

\ Whether a value is so small or large that a coefficient made of it may be taken for 0.
: _extreme? ( env:record -- bool )
  env keys [ :> k env k get _size :> x x type "bool" = [ false ] [ x abs :> a a 0.0 > a 1.0e-3 < and a 1.0e3 > or ] if ] any? ;

\ With the numbers in the equations first, and then, where one is extreme, with letters, as in _by-formula.
: _together ( sides:list unknowns:list env:record guesses:record positive:list -- any )
  env _has-units? env keys len 0 = or :> lettered
  lettered [ false ] [
    sides [ [ env sym:where ] map ] map sides unknowns env guesses positive _both-turns
  ] if :> first-try
  first-try _some? first-try type "str" = or lettered env _extreme? or not or [ first-try ] [
    sides sides unknowns env guesses positive _both-turns :> second-try
    lettered second-try type "bool" <> or [ second-try ] [ first-try ] if
  ] if ;

\ ---- the states ----

: _unknowns ( names:list env:record -- list )
  names [ env swap has-key? not ] filter ;

: _step ( names:list text:str method:str -- record )
  { { "names" names } { "equations" text } { "method" method } } >record ;

\ The state after new values for some unknowns, or false when one that must be positive is not.
: _next ( state:list env:record names:list step:record positive:list -- any )
  names [ :> n positive n contains? [ env n get _size 0.0 <= ] [ false ] if ] any?
  [ false ] [ env state second state 2 nth step append _three ] if ;

\ What a try gives: { states reason }, or false when it found nothing to do.
: _outcome ( states:list reason:str -- list )
  states [ type "bool" <> ] filter reason _two ;

\ A guess as text, empty when there is none.
: _guess-of ( problem:record v:str -- str )
  problem "guesses" get v has-key? [ problem "guesses" get v get ] [ "" ] if ;

\ Solve one open equation that has a single unknown; `search` allows the slower way.
: _try-one ( problem:record state:list search:bool -- any )
  state first :> env
  problem "positive" get :> positive
  state second false [
    :> i :> got
    got type "bool" <> [ got ] [
      problem "sides" get i nth :> side
      problem "names" get i nth :> all
      all env _unknowns :> open
      open len 1 <> [ false ] [
        open first :> v
        search [ side v env problem v _guess-of positive v contains? _by-search ] [ side all v env _by-formula ] if :> found
        found type "bool" = [ false ] [
          problem "texts" get i nth :> text
          open text search [ "search" ] [ "formula" ] if _step :> step
          found [ :> x state env v x put open step positive _next ] map
          "no value of " v cat " fits " cat text cat _outcome
        ] if
      ] if
    ] if
  ] reduce ;

\ The groups of k open equations.
: _groups ( open:list k:int -- list )
  open len k = [ { open } ] [
    open [ :> i { i } ] map
    1 k range [ drop [ :> g open [ g last > ] filter [ :> i g i append ] map ] map _joined ] each
  ] if ;

\ Solve k open equations that have k unknowns between them.
: _try-group ( problem:record state:list k:int -- any )
  state first :> env
  problem "positive" get :> positive
  state second [ :> i problem "names" get i nth env _unknowns len k <= ] filter k _groups false [
    :> group :> got
    got type "bool" <> [ got ] [
      group [ :> i problem "names" get i nth env _unknowns ] map _joined util:distinct :> open
      open len k <> [ false ] [
        group [ :> i problem "sides" get i nth ] map open env problem "guesses" get positive _together :> found
        found type "list" <> [ false ] [
          group [ :> i problem "texts" get i nth ] map " and " join :> text
          found [ :> hit state hit first open open text hit second _step positive _next ] map
          "no values fit " text cat _outcome
        ] if
      ] if
    ] if
  ] reduce ;

\ How many equations are solved together: two, three and four, and then all that are open.
: _group-sizes ( open:list -- list )
  open len :> n
  { 2 3 4 n } [ n <= ] filter [ 1 > ] filter util:distinct ;

\ The first try that does something: one equation by a formula, one by a search, then several together.
: _advance ( problem:record state:list -- any )
  { false true } false [
    :> search :> got
    got type "bool" <> [ got ] [ problem state search _try-one ] if
  ] reduce :> one
  one type "bool" <> [ one ] [
    state second _group-sizes false [
      :> k :> got
      got type "bool" <> [ got ] [ problem state k _try-group ] if
    ] reduce
  ] if ;

\ The open equations of a state without those that are checks now; or the text of the first that fails.
: _checked ( problem:record state:list -- any )
  state first :> env
  state second { } [
    :> i :> acc
    acc type "str" = [ acc ] [
      problem "names" get i nth :> all
      {
        [ all env _unknowns len 0 > ] [ acc i append ]
        [ problem "sides" get i nth all env _agrees? ] [ acc ]
        [ problem "texts" get i nth ]
      } cond
    ] if
  ] reduce ;

24 CONSTANT _max-states

\ The run is { work done reasons }. One turn takes the last state of the work list as far as one step.
: _turn-state ( problem:record run:list -- list )
  run first last :> state
  run first 0 run first len 1 - slice :> work
  problem state _checked :> open
  open type "str" = [
    work run second run 2 nth "the values do not fit " open cat append _three
  ] [
    state first open state 2 nth _three :> now
    open len 0 = [ false ] [ problem now _advance ] if :> got
    got type "bool" = [ work run second now append run 2 nth _three ] [
      work got first rev cat run second
      got first len 0 = [ run 2 nth got second append ] [ run 2 nth ] if _three
    ] if
  ] if ;

: _alike? ( a:record b:record -- bool )
  a keys [ :> k b k has-key? [ a k get b k get _same? ] [ false ] if ] all? ;

\ The states in which every equation holds or is still open.
: _solve-states ( problem:record env:record -- list )
  { } :> none
  env 0 problem "sides" get len range none _three :> start
  { start } none none _three
  [
    :> run
    run first len 0 > run first len run second len + _max-states <= and
    [ problem run _turn-state true ] [ run false ] if
  ] loop :> run
  run first len 0 > [ "there are too many solutions: give more values" fail-range ] when
  run second len 0 = [
    run 2 nth util:distinct :> why
    why len 1 = [ why first ] [ "no real values fit all the equations" ] if fail-range
  ] when
  run second { } [
    :> s :> acc
    acc [ first s first _alike? ] any? [ acc ] [ acc s append ] if
  ] reduce ;

\ ---- the answer to a set ----

: _solution ( state:list given:record all:list present:quot -- record )
  state first :> env
  all [ :> n env n has-key? given n has-key? not and ] filter [
    :> n
    n n env n get present call { } _answer _two
  ] map :> values
  {
    { "values" values }
    { "steps" state 2 nth }
    { "missing" all env _unknowns }
  } >record ;

: _solved-set ( problem:record env:record all:list present:quot -- list )
  all env _unknowns len 0 = [ "every variable has a value: leave the ones to find empty" fail-range ] when
  problem env _solve-states :> states
  states [ first :> at all [ :> n at n has-key? env n has-key? not and ] any? ] any? not [
    "nothing more can be found from these values: give one more of " all env _unknowns ", " join cat fail-range
  ] when
  states [ env all present _solution ] map ;

: _problem ( texts:list positive:list guesses:record -- record )
  {
    { "texts" texts }
    { "sides" texts [ _sides [ sym:parse ] map ] map }
    { "names" texts [ names ] map }
    { "positive" positive }
    { "guesses" guesses }
  } >record ;

\ { name text } pairs that have a text, as a record.
: _texts ( pairs:list -- record )
  pairs [ second util:trim-space len 0 > ] filter { } >record [ :> p :> acc acc p first p second util:trim-space put ] reduce ;

: written-set ( t:str given:list guesses:list -- list )
  "Written equations, one to a line, solved for every variable that has no value, given { name text } pairs of the known values and of guesses. Each solution is a record of values, steps and the names that could not be found." doc
  "Equations" category
  t _lines :> texts
  t set-names :> all
  given [ first all swap contains? ] filter _values :> env
  texts { } guesses _texts _problem :> problem
  [ :> run problem run all [ _named swap drop ] _solved-set ] :> solve-in
  env _has-units? not [ env solve-in call ] [
    [ env solve-in call ] [ drop env _in-base solve-in call ] try
  ] if ;

\ Whether the angles of a set have to be in degrees, or in gradians, because the run reads the argument of a sine so.
: _degrees? ( ids:list -- bool )
  math:half-turn 0 > ids [ describe first :> eq { "sin(" "cos(" "tan(" } [ eq swap index-of 0 >= ] any? ] any? and ;

\ The number of a variable { name unit ... } as the run needs it.
: _turned ( n:num v:list turn:bool -- num )
  turn v second "rad" = and [ n math:half-turn int>num * pi / ] [ n ] if ;

\ The number of a variable of a ready set as a quantity, an angle in the unit asked for.
: _as-quantity ( vars:list angle:str turn:bool name:str x:any -- any )
  vars [ first name = ] filter first second :> unit
  x math:>num :> found
  unit "rad" = turn and [ found pi * math:half-turn int>num / ] [ found ] if :> n
  {
    [ unit "1" = ] [ n ]
    [ unit "rad" = angle "rad" <> and ] [ n angle "deg" = [ 180.0 ] [ 200.0 ] if * pi / angle eqdata:units qty:make-with ]
    [ n unit eqdata:units qty:make-with ]
  } cond ;

: known-set ( id:str given:list guesses:list angle:str -- list )
  "A ready set solved for every variable that has no value, as eqform:written-set does. The calculation is in decimals of the units of the variables; the angles found are given in the unit `angle`." doc
  "Equations" category
  id _set :> set
  set 2 nth util:words :> ids
  ids _set-variables :> vars
  ids _degrees? :> turn
  given _texts :> have
  vars [ :> v have v first has-key? v 3 nth len 0 > or ] filter { } >record [
    :> v :> acc
    acc v first have v first has-key? [ have v first get ] [ "" ] if v eqdata:number v turn _turned put
  ] reduce :> env
  guesses _texts :> texts
  vars [ :> v texts v first has-key? ] filter { } >record [
    :> v :> acc
    acc v first texts v first get v eqdata:number v turn _turned value:to-text put
  ] reduce :> starts
  ids [ describe first ] map set 3 nth util:words starts _problem env vars [ first ] map
  [ :> x :> n vars angle turn n x _as-quantity ] _solved-set ;
