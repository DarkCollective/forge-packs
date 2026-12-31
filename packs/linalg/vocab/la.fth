\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ la: the linear algebra behind the ops of linalg, on rows (a list of row lists of scalars). Exact cells (int, fraction,
\ complex numbers of these) stay exact: elimination divides exactly, and eigenvalues are the roots of the characteristic
\ polynomial, solved by the pack solving. A matrix with any decimal cell is computed in decimals throughout: elimination
\ pivots on the largest cell and takes a cell below a tolerance as zero, and eigenvalues come from the shifted QR method
\ (Golub and Van Loan, Matrix Computations, 4th edition, sections 5.1.8, 7.4 and 7.5).
\
\   la:rows        ( m:ext{matrix} -- list )              the rows, with every cell a decimal when any is
\   la:rref        ( rows:list tol:num -- list )          { rows pivots }: the reduced row echelon form, its pivot columns
\   la:tolerance   ( rows:list -- num )                   the tolerance of la:rref: 0.0 for exact rows
\   la:null-basis  ( rows:list tol:num -- list )          a basis of the null space, one list for each vector
\   la:eigenvalues ( m:ext{matrix} -- list )              { value multiplicity } pairs in ascending order
\   la:eigenspaces ( m:ext{matrix} -- list )              { value multiplicity vectors } triples in the same order
\   la:lu            ( rows:list -- list )                { p l u } with p a = l u
\   la:qr            ( rows:list -- list )                { q r } with a = q r
\   la:lq            ( rows:list -- list )                { l q } with a = l q
\   la:schur         ( rows:list -- list )                { u t } with a = u t u*
\   la:svd           ( rows:list -- list )                { u s v } with a = u diag(s) v*
\   la:size-of       ( rows:list kind:str -- any )        the column, row, Frobenius or spectral norm
\   la:condition     ( rows:list kind:str -- any )        the condition number in one of these norms
\   la:least-squares ( a:list b:list -- list )            the shortest x for which a x is nearest to b
\   la:fourier       ( rows:list inverse:bool -- list )   the discrete Fourier transform, of rows and then of columns
\
\ The factors of LU are exact for exact cells. QR and singular values have square roots, so they are decimals: QR by
\ rotations, the Schur form by QR steps (a double shift for real cells, sections 7.4 and 7.5), singular values by the one-sided Jacobi method (Golub and Van Loan, sections 3.4, 5.2.5 and 8.6.3).
IN: la

\ The most rows or columns of elimination, and of the eigenvalue ops.
64 CONSTANT max-size
12 CONSTANT max-eigen-size
32 CONSTANT max-qr-size

\ ---- cells ----

: _two ( a:any b:any -- list ) { a b } ;

: _three ( a:any b:any c:any -- list ) { a b c } ;

: _int? ( x:any -- bool ) x type "int" = ;

: _re ( x:any -- any ) x math:re ;

: _im ( x:any -- any ) x math:im ;

: _real? ( x:any -- bool ) x _im 0 = ;

\ The core / of two ints is a decimal, so two ints divide as a fraction.
: _quot ( a:any b:any -- any )
  a _int? b _int? and [ a b rat:ratio ] [ a b / ] if ;

\ The modulus of a cell as a decimal; hypot is scaled so that a large cell does not overflow.
: _size ( x:any -- num )
  x _re math:>num abs :> a
  x _im math:>num abs :> b
  a b max :> big
  big 0.0 = [ 0.0 ] [ a big / dup * b big / dup * + sqrt big * ] if ;

\ With a tolerance of 0.0 the test is exact: the modulus of a tiny exact cell can round to 0.0.
: _null? ( x:any tol:num -- bool )
  tol 0.0 = [ x _re 0 = x _im 0 = and ] [ x _size tol <= ] if ;

\ ---- rows ----

: _exact-rows? ( rows:list -- bool ) rows [ [ math:exact? ] all? ] all? ;

: _largest ( rows:list -- num )
  rows 0.0 [ 0.0 [ _size max ] reduce max ] reduce ;

: _width ( rows:list -- int ) rows first len ;

: rows ( m:any -- list )
  "The cells of a matrix as a list of rows; a vector is one row. When any cell is a decimal, every cell is made one." doc
  "Matrices" category
  m math:exact? [ m ] [ m math:>num ] if :> n
  n matrix:to-list :> cells
  cells first type "list" = [ cells ] [ { cells } ] if ;

: check-size ( rows:list limit:int what:str -- )
  "Refuse rows with more than limit rows or columns." doc
  "Matrices" category
  rows len limit > rows _width limit > or [
    what " takes at most " cat limit int>str cat " rows and columns" cat fail-range
  ] when ;

\ The sides of a matrix whose singular values are found: the work grows with the square of the shorter one.
16 CONSTANT _max-short
256 CONSTANT _max-long

: _check-singular ( rows:list what:str -- )
  rows len rows _width min _max-short > rows len rows _width max _max-long > or [
    what " takes at most " cat _max-short int>str cat " by " cat _max-long int>str cat " cells, either way round" cat fail-range
  ] when ;

\ The tolerance of a decimal matrix of zeros: 0.0 would select the exact test.
1e-300 CONSTANT _least

: tolerance ( rows:list -- num )
  "The size below which a cell counts as zero: 0.0 for exact rows, else 1e-12 times the largest cell and the larger side." doc
  "Matrices" category
  rows _exact-rows? [ 0.0 ] [ rows len rows _width max int>num rows _largest * 1e-12 * _least max ] if ;

\ a - f * b, cell by cell.
: _minus-times ( a:list b:list f:any -- list )
  a [ :> i :> x x f b i nth * - ] mapi ;

: _swap-rows ( rows:list i:int j:int -- list )
  i j = [ rows ] [
    rows [ :> k :> row {
        [ k i = ] [ rows j nth ]
        [ k j = ] [ rows i nth ]
        [ row ]
      } cond ] mapi
  ] if ;

\ The row, from r down, to pivot on in column c, or -1. Exact rows take the first that is not zero, decimals the largest.
: _pivot-row ( rows:list r:int c:int tol:num -- int )
  tol 0.0 = [
    rows r rows len slice [ c nth 0.0 _null? not ] find :> at
    at 0 < [ -1 ] [ at r + ] if
  ] [
    r rows len range { -1 tol } [
      :> i :> best
      rows i nth c nth _size :> s
      s best second > [ { i s } ] [ best ] if
    ] reduce first
  ] if ;

\ Clear column c with the pivot in row at: { rows pivots } with the row moved to r, scaled to a pivot of 1.
: _clear ( rows:list pivots:list at:int c:int tol:num -- list )
  pivots len :> r
  rows r at _swap-rows :> moved
  moved r nth c nth :> p
  tol 0.0 = [ 1 ] [ 1.0 ] if :> one
  moved r nth [ :> j :> x j c = [ one ] [ x p _quot ] if ] mapi :> lead
  moved [ :> i :> row
    i r = [ lead ] [
      row c nth :> f
      f 0.0 _null? [ row ] [
        row lead f _minus-times [ :> j :> x j c = [ one one - ] [ x ] if ] mapi
      ] if
    ] if
  ] mapi :> done
  { done pivots c append } ;

: rref ( rows:list tol:num -- list )
  "The reduced row echelon form of the rows and the list of its pivot columns, as { rows pivots }. Cells whose size is at most tol are not pivots; 0.0 is the exact test." doc
  "Matrices" category
  0 rows _width range { rows { } } [
    :> c :> st
    st first :> now
    st second :> pivots
    pivots len now len >= [ st ] [
      now pivots len c tol _pivot-row :> at
      at 0 < [ st ] [ now pivots at c tol _clear ] if
    ] if
  ] reduce :> st
  tol 0.0 = [ st ] [
    st first [ [ :> x x tol _null? [ 0.0 ] [ x ] if ] map ] map :> clean
    { clean st second }
  ] if ;

\ ---- the null space ----

\ The least common multiple of the denominators of a cell and of n.
: _with-den ( n:int x:any -- int )
  x _re rat:den x _im rat:den dup 0 = [ drop 1 ] when :> b :> a
  n a * n a gcd div :> m
  m b * m b gcd div ;

\ An exact vector scaled to whole cells with no common factor.
: _whole ( v:list -- list )
  v 1 [ _with-den ] reduce :> d
  v [ d * ] map :> big
  big 0 [ :> x :> g g x _re gcd x _im gcd ] reduce :> g
  g 1 > [ big [ g _quot ] map ] [ big ] if ;

\ A part of a cell of a unit vector that is only rounding, as 0.0.
: _dust-off ( x:any -- num )
  x math:>num :> v
  v abs 1e-15 <= [ 0.0 ] [ v ] if ;

: _dusted ( x:any -- any )
  x _re _dust-off x _im _dust-off :> im
  im 0.0 = [ ] [ im cplx:make ] if ;

\ A decimal vector scaled to length 1, with its largest cell real and positive.
: _unit ( v:list -- list )
  v 0.0 [ _size max ] reduce :> big
  v [ big / ] map :> near
  near [ _size 1.0 1e-9 - >= ] find near swap nth :> turn
  near [ turn / ] map :> up
  up 0.0 [ _size dup * + ] reduce sqrt :> size
  up [ size / _dusted ] map ;

: null-basis ( rows:list tol:num -- list )
  "A basis of the vectors x with a x = 0, one list of cells for each. Exact vectors are scaled to whole numbers with no common factor, decimal ones to length 1." doc
  "Matrices" category
  rows tol rref :> st
  st first :> done
  st second :> pivots
  tol 0.0 = :> exact
  rows _width :> n
  0 n range [ pivots swap contains? not ] filter [
    :> free
    0 n range [
      :> j
      pivots [ j = ] find :> r
      {
        [ j free = ] [ exact [ 1 ] [ 1.0 ] if ]
        [ r 0 < ] [ exact [ 0 ] [ 0.0 ] if ]
        [ exact [ 0 ] [ 0.0 ] if done r nth free nth - ]
      } cond
    ] map exact [ _whole ] [ _unit ] if
  ] map ;

\ ---- exact eigenvalues ----

: _square ( rows:list what:str -- )
  rows len rows _width = [
    what " needs a square matrix, not " cat rows len int>str cat " by " cat rows _width int>str cat fail-range
  ] unless ;

: _diagonal ( rows:list -- list )
  rows [ nth ] mapi ;

: _triangular? ( rows:list -- bool )
  rows [ :> i 0 i slice [ 0.0 _null? ] all? ] mapi [ ] all?
  rows [ :> i :> row row i 1 + row len slice [ 0.0 _null? ] all? ] mapi [ ] all? or ;

\ The coefficients of det(x I - a), the constant first, by the method of Faddeev and Le Verrier.
: _characteristic ( rows:list -- list )
  rows len :> n
  rows matrix:from-list :> a
  n matrix:identity :> one
  1 n 1 + range { { 1 } one } [
    :> k :> st
    a st second * :> am
    am matrix:trace -1 k rat:make * :> c
    { c } st first cat :> cs
    am one c * + :> next
    { cs next }
  ] reduce first ;

\ A root as a number of the matrix kind when it is a fraction or a complex number of fractions, else the expression.
: _scalar ( v:any -- any )
  [
    v math:re :> a
    v math:im :> b
    a rat:num a rat:den rat:make b rat:num b rat:den rat:make cplx:make
  ] [ drop v ] try ;

\ Whether a value is an int, a fraction or a complex number of these.
: _exact-number? ( v:any -- bool )
  [ v math:re rat:num drop v math:im rat:num drop true ] [ drop false ] try ;

\ By the real part, then by the imaginary part: the sort is stable.
: _ascending ( pairs:list -- list )
  pairs [ first math:>num _im ] sort-by [ first math:>num _re ] sort-by ;

\ Equal values together, as { value multiplicity } pairs.
: _tally ( values:list -- list )
  values { } [
    :> v :> acc
    acc [ first v = ] find :> at
    at 0 < [ acc { v 1 } append ] [
      acc [ :> i :> pair i at = [ pair first pair second 1 + _two ] [ pair ] if ] mapi
    ] if
  ] reduce ;

: _exact-roots ( rows:list -- list )
  rows _characteristic :> cs
  cs [ _real? ] all? [
    cs "x" sym:from-coeffs :> poly
    [ poly "x" solve:polynomial "solutions" get ] [
      drop
      "the characteristic polynomial " poly sym:>str cat
      " has no exact roots that this can find; set the option \"Exact or approximate\" (math.mode) to approx for decimals" cat fail-range
      { }
    ] try [ dup "value" get _scalar swap "multiplicity" get _two ] map
  ] [
    "the characteristic polynomial has complex coefficients, which are not solved exactly; set the option \"Exact or approximate\" (math.mode) to approx for decimals" fail-range
    { }
  ] if ;

\ ---- decimal eigenvalues: Hessenberg form, then QR steps with a Wilkinson shift on blocks that split ----

2.220446049250313e-16 CONSTANT _eps

\ { c s } with c and s complex, |c|^2 + |s|^2 = 1, so that the rotation takes (a b) to (r 0).
: _givens ( a:any b:any -- list )
  a _size :> p
  b _size :> q
  p q max :> big
  big 0.0 = [ { 1.0 0.0 } ] [
    p big / dup * q big / dup * + sqrt big * :> r
    { a r / b r / }
  ] if ;

\ Rows i and i+1 replaced by the rotation of the two.
: _turn-rows ( h:list i:int g:list -- list )
  g first :> c
  g second :> s
  h i nth :> up
  h i 1 + nth :> low
  h [ :> k :> row {
      [ k i = ] [ up [ low swap nth s math:conj * swap c math:conj * + ] mapi ]
      [ k i 1 + = ] [ low [ up swap nth s * swap c * swap - ] mapi ]
      [ row ]
    } cond ] mapi ;

\ Columns i and i+1 replaced by the same rotation from the right, which makes the pair a similarity.
: _turn-columns ( h:list i:int g:list -- list )
  g first :> c
  g second :> s
  h [
    :> row
    row i nth :> a
    row i 1 + nth :> b
    row [ :> k :> x {
        [ k i = ] [ a c * b s * + ]
        [ k i 1 + = ] [ b c math:conj * a s math:conj * - ]
        [ x ]
      } cond ] mapi
  ] map ;

\ st is { h u }: the rotation as a similarity of h, and collected in the columns of u.
: _rotate ( st:list i:int g:list -- list )
  st first i g _turn-rows i g _turn-columns
  st second i g _turn-columns _two ;

\ { h u } with h zero below its first subdiagonal and a = u h u*. Only a u with rows is collected.
: _hessenberg ( a:list u:list -- list )
  a len :> n
  0 n 2 - 0 max range { a u } [
    :> k
    k 2 + n range rev swap [
      :> i :> st
      st first i 1 - nth k nth :> up
      st first i nth k nth :> low
      low 0.0 _null? [ st ] [ st i 1 - up low _givens _rotate ] if
    ] reduce
  ] reduce ;

\ The square root in the upper or right half plane, whatever the option math.complex says.
: _root ( z:any -- any )
  z _size :> r
  r z _re math:>num + 2.0 / 0.0 max sqrt :> a
  r z _re math:>num - 2.0 / 0.0 max sqrt :> b
  a z _im math:>num 0.0 < [ 0.0 b - ] [ b ] if cplx:make ;

\ The two eigenvalues of [[a b] [c d]]: the larger root first, the other from the determinant, which keeps small ones.
: _pair ( a:any b:any c:any d:any -- list )
  a d + 2.0 / :> mid
  a d - 2.0 / :> half
  half half * b c * + _root :> off
  mid off + :> p
  mid off - :> q
  p _size q _size >= [ p ] [ q ] if :> big
  big _size 0.0 = [ 0.0 0.0 _two ] [ big a d * b c * - big / _two ] if ;

\ The last row whose link to the row above is negligible, or 0.
: _split-at ( h:list scale:num -- int )
  1 h len range 0 [
    :> i :> found
    h i nth i 1 - nth _size :> link
    h i nth i nth _size h i 1 - nth i 1 - nth _size + :> near
    link near 0.0 = [ scale ] [ near ] if _eps * <= [ i ] [ found ] if
  ] reduce ;

: _block ( h:list from:int to:int -- list )
  h from to slice [ from to slice ] map ;

: _shift ( h:list turn:int -- any )
  h len :> n
  h n 1 - nth :> last
  turn 10 mod 9 = [ last n 1 - nth last n 2 - nth _size + ] [
    h n 2 - nth :> prev
    last n 1 - nth :> d
    prev n 2 - nth prev n 1 - nth last n 2 - nth d _pair :> two
    two first d - _size two second d - _size <= [ two first ] [ two second ] if
  ] if ;

: _add-diagonal ( h:list mu:any -- list )
  h [ :> i [ :> j :> x j i = [ x mu + ] [ x ] if ] mapi ] mapi ;

: _qr-step ( h:list turn:int -- list )
  h turn _shift :> mu
  0 h len 1 - range { h 0.0 mu - _add-diagonal { } } [
    :> i :> st
    st first :> now
    now i nth i nth now i 1 + nth i nth _givens :> g
    now i g _turn-rows st second g append _two
  ] reduce :> st
  st second :> turns
  0 turns len range st first [ :> i i turns i nth _turn-columns ] reduce
  mu _add-diagonal ;

\ A block of three rows or more: split where a link is negligible, else take one QR step. The work list with the result.
: _advance ( rest:list h:list turn:int scale:num -- list )
  h scale _split-at :> at
  turn 60 >= at 0 = and [ "the eigenvalues did not settle in 60 steps" fail-range ] when
  at 0 > [
    rest h 0 at _block 0 _two append h at h len _block 0 _two append
  ] [ rest h turn _qr-step turn 1 + _two append ] if ;

\ One turn of the search: the last block of the work list gives its eigenvalues, or is made smaller.
: _work-off ( work:list found:list scale:num -- list list )
  work last :> job
  work 0 work len 1 - slice :> rest
  job first :> h
  {
    [ h len 1 = ] [ rest found h first first append ]
    [ h len 2 = ] [ rest found h first first h first second h second first h second second _pair cat ]
    [ rest h job second scale _advance found ]
  } cond ;

\ The work list holds blocks { rows turns }, the found list the eigenvalues.
: _qr-values ( a:list -- list )
  a _largest a len int>num * :> scale
  a { } _hessenberg first 0 _two :> all
  { all } { }
  [ over len 0 > ] [ scale _work-off ] while nip ;

: _hermitian? ( rows:list -- bool )
  rows [ :> i [ :> j rows j nth i nth math:conj = ] mapi [ ] all? ] mapi [ ] all? ;

\ Rounding leaves a real or an imaginary eigenvalue just off its axis; a Hermitian matrix has only real ones.
: _settle ( v:any scale:num always:bool -- any )
  v _re math:>num :> a
  v _im math:>num :> b
  scale _eps * 16.0 * :> dust
  {
    [ always b abs dust <= or ] [ a 0.0 + ]
    [ a abs dust <= ] [ 0.0 b cplx:make ]
    [ v ]
  } cond ;

: _decimal-roots ( rows:list -- list )
  rows [ [ math:>num ] map ] map :> a
  a _largest a len int>num * :> scale
  a _hermitian? :> always
  a _qr-values :> found
  found 0.0 [ + ] reduce a _diagonal 0.0 [ + ] reduce - _size scale 1e-9 * > [
    "the eigenvalues found do not add up to the trace" fail-range
  ] when
  found [ scale always _settle 1 _two ] map ;

\ Decimals are wanted: exact roots where every one is a number, else the QR method.
: _approximate-roots ( rows:list -- list )
  [ rows _exact-roots ] [ drop { } ] try :> found
  found len 0 > found [ first _exact-number? ] all? and [ found ] [ rows _decimal-roots ] if ;

: eigenvalues ( m:any -- list )
  "The eigenvalues of a square matrix as { value multiplicity } pairs, in ascending order of the real and then the imaginary part. Exact cells give exact values: numbers, or expressions with radicals. Where the characteristic polynomial has no exact roots that solve:polynomial finds, it is E_RANGE in exact mode, and decimals when math.mode is approx. Decimal cells give decimals, each listed as often as it is found." doc
  "Matrices" category
  m rows :> a
  a "an eigenvalue" _square
  a max-eigen-size "an eigenvalue calculation" check-size
  {
    [ a _exact-rows? not ] [ a _decimal-roots ]
    [ a _triangular? ] [ a _diagonal _tally ]
    [ math:mode "approx" = ] [ a _approximate-roots ]
    [ a _exact-roots ]
  } cond _ascending ;

\ ---- eigenvectors ----

\ Two decimal eigenvalues closer than this times the size of the matrix share one space.
1e-9 CONSTANT _same

: _gather ( pairs:list tol:num -- list )
  pairs { } [
    :> pair :> acc
    acc [ first pair first - _size tol <= ] find :> at
    at 0 < [ acc pair append ] [
      acc [ :> i :> old i at = [ old first old second pair second + _two ] [ old ] if ] mapi
    ] if
  ] reduce ;

: _times ( rows:list v:list -- list )
  rows [ :> row 0 v len range 0 [ :> j row j nth v j nth * + ] reduce ] map ;

\ Refuse a decimal eigenvector that a x = value x does not hold for.
: _check-vector ( rows:list value:any v:list scale:num -- )
  rows v _times [ :> i v i nth value * - _size ] mapi 0.0 [ max ] reduce scale 1e-7 * > [
    "an eigenvector could not be found to enough places: the matrix is too close to one with fewer eigenvectors" fail-range
  ] when ;

: _exact-space ( rows:list pair:list -- list )
  pair first :> value
  value _exact-number? [
    rows value -1 * _add-diagonal 0.0 null-basis
  ] [
    "the eigenvectors of the eigenvalue " value sym:>sym sym:>str cat
    " have radicals in their cells, which a matrix cannot hold; set the option \"Exact or approximate\" (math.mode) to approx for decimals" cat fail-range
    { }
  ] if ;

: _decimal-space ( rows:list pair:list scale:num -- list )
  pair first :> value
  rows 0.0 value - _add-diagonal scale 1e-9 * _least max null-basis :> found
  found len 0 = [ "no eigenvector was found for an eigenvalue: its decimals are not close enough" fail-range ] when
  found [ :> v rows value v scale _check-vector v ] map ;

: eigenspaces ( m:any -- list )
  "The eigenvalues of a square matrix with a basis of the eigenvectors of each, as { value multiplicity vectors } in the order of eigenvalues. Exact vectors have whole cells with no common factor, decimal ones have length 1 and are checked against a x = value x. There can be fewer vectors than the multiplicity. A value with radicals is E_RANGE in exact mode." doc
  "Matrices" category
  m eigenvalues :> pairs
  m rows :> a
  a _exact-rows? pairs [ first math:exact? ] all? and [
    pairs [ :> pair pair a pair _exact-space append ] map
  ] [
    a [ [ math:>num ] map ] map :> b
    b _largest b len int>num * :> scale
    pairs scale _same * _gather [ :> pair pair b pair scale _decimal-space append ] map
  ] if ;

\ ---- results with no exact form ----

: need-decimals ( rows:list what:str -- )
  "Refuse exact rows for a result with no exact form (what names it), unless math.mode is approx." doc
  "Matrices" category
  rows _exact-rows? math:mode "approx" = not and [
    what " has square roots, so it is not exact: set the option \"Exact or approximate\" (math.mode) to approx for decimals" cat fail-range
  ] when ;

: _decimals ( rows:list -- list )
  rows [ [ math:>num ] map ] map ;

: flip ( rows:list -- list )
  "Rows and columns exchanged." doc
  "Matrices" category
  0 rows _width range [ :> j rows [ j nth ] map ] map ;

\ Rows and columns exchanged, every cell replaced by its conjugate.
: _adjoint ( rows:list -- list )
  0 rows _width range [ :> j rows [ j nth math:conj ] map ] map ;

: _unit-rows ( n:int one:any zero:any -- list )
  0 n range [ :> i 0 n range [ i = [ one ] [ zero ] if ] map ] map ;

\ ---- P A = L U ----

\ The work rows are { u l at }: a row of u, its multipliers so far, and the row of a that it came from.
: _lu-step ( work:list k:int tol:num -- list )
  work [ first ] map k k tol _pivot-row :> at
  at 0 < [
    work [ :> i :> w i k > [ { w first w second 0 append w 2 nth } ] [ w ] if ] mapi
  ] [
    work k at _swap-rows :> now
    now k nth first :> lead
    now [ :> i :> w i k <= [ w ] [
      w first k nth lead k nth _quot :> f
      w first lead f _minus-times [ :> j :> x j k = [ f f - ] [ x ] if ] mapi :> u
      { u w second f append w 2 nth }
    ] if ] mapi
  ] if ;

: lu ( rows:list -- list )
  "Row-pivoted LU factors { p l u } as rows, with p a = l u: p orders the rows, l has ones on its diagonal and zeros above it, u has zeros below its diagonal. Exact rows take the first pivot that is not zero, decimals the largest." doc
  "Matrices" category
  rows len :> m
  rows _exact-rows? :> exact
  exact [ 1 ] [ 1.0 ] if :> one
  one one - :> zero
  0 m rows _width min range
  rows [ :> i :> row { row { } i } ] mapi
  [ exact [ 0.0 ] [ _least ] if _lu-step ] reduce :> work
  work [ 2 nth :> at 0 m range [ at = [ 1 ] [ 0 ] if ] map ] map :> p
  work [ :> i :> w 0 m range [ :> j {
      [ j i = ] [ one ]
      [ j w second len i min < ] [ w second j nth zero + ]
      [ zero ]
    } cond ] map ] mapi :> l
  { p l work [ first ] map } ;

\ ---- A = Q R, by Householder reflections ----

: _zeros ( n:int -- list )
  0 n range [ drop 0.0 ] map ;

\ |x|^2 of a decimal cell.
: _square-of ( x:any -- num )
  x type "num" = [ x x * ] [ x _re math:>num dup * x _im math:>num dup * + ] if ;

: _square-sum ( v:list -- num )
  v 0.0 [ _square-of + ] reduce ;

\ c * a + s * b, cell by cell.
: _blend ( a:list c:any b:list s:any -- list )
  a [ :> i c * b i nth s * + ] mapi ;

\ The reflection { from v f } that turns the vector x, the cells from row from down, along its first axis: v is x with its first
\ cell moved away from 0 by the length of x, and f is 2 / |v|^2, or 0.0 where x has nothing to clear.
: _mirror ( x:list from:int -- list )
  x _square-sum sqrt :> size
  x first :> lead
  lead _size :> r
  lead r 0.0 = [ drop size ] [ size * r / ] if lead + :> top
  size r size + * :> half
  { from { top } x 1 x len slice cat half 0.0 = [ 0.0 ] [ 1.0 half / ] if } ;

\ The rows reflected: from each row from on, as many as v has cells, its part of v times one combination of these rows.
: _reflect ( rows:list mirror:list -- list )
  mirror first :> from
  mirror second :> v
  mirror 2 nth :> f
  f 0.0 = [ rows ] [
    v len 1 = [ rows ] [
      0 v len range rows _width _zeros [ :> i 1.0 rows from i + nth v i nth math:conj f * _blend ] reduce :> sum
      rows [ :> i :> row i from < i from v len + >= or [ row ] [ row 1.0 sum 0.0 v i from - nth - _blend ] if ] mapi
    ] if
  ] if ;

\ Clear column c below the diagonal, and keep the reflection. st is { rows mirrors }.
: _clear-below ( st:list c:int -- list )
  st first :> rows
  rows c rows len slice [ c nth ] map c _mirror :> m
  rows m _reflect [ :> i :> row i c > [ row [ :> j :> x j c = [ 0.0 ] [ x ] if ] mapi ] [ row ] if ] mapi
  st second m append _two ;

\ { r mirrors } for decimal rows.
: _triangle ( rows:list -- list )
  0 rows len 1 - rows _width min range { rows { } } [ _clear-below ] reduce ;

: _reflect-back ( rows:list mirrors:list -- list )
  mirrors rev rows [ _reflect ] reduce ;

\ The unit numbers that turn the diagonal of r real and not below 0.
: _diagonal-turns ( r:list -- list )
  r [ :> i :> row
    i row len >= [ 1.0 ] [
      row i nth :> d
      d _size :> size
      size 0.0 = [ 1.0 ] [ d math:conj size / ] if
    ] if
  ] mapi ;

\ Rounding left in the imaginary part of the diagonal is dropped.
: _turned ( row:list i:int turn:any -- list )
  row [ :> j :> x j i < [ 0.0 ] [ x turn * 0.0 + j i = [ _size ] when ] if ] mapi ;

: qr ( rows:list -- list )
  "The factors { q r } as rows, with a = q r: q is square with columns of length 1 at right angles, r has zeros below its diagonal and no negative number on it. Decimals only." doc
  "Matrices" category
  rows _decimals :> a
  a _largest dup 0.0 = [ drop 1.0 ] when :> scale
  a [ [ scale / ] map ] map _triangle :> st
  st first _diagonal-turns :> turns
  rows len 1.0 0.0 _unit-rows st second _reflect-back
  [ [ :> i turns i nth math:conj * 0.0 + ] mapi ] map
  st first [ :> i i turns i nth _turned [ scale * ] map ] mapi _two ;

: lq ( rows:list -- list )
  "The factors { l q } as rows, with a = l q: q is square with rows of length 1 at right angles, l has zeros above its diagonal and no negative number on it. Decimals only." doc
  "Matrices" category
  rows _adjoint qr :> found
  { found second _adjoint found first _adjoint } ;

\ ---- A = U T U*: QR steps on the last block that has not split, on the whole matrix ----

\ st is { h u } here; h is changed as a similarity, and u collects the changes in its columns.
: _reflect-both ( st:list mirror:list -- list )
  st first mirror _reflect flip mirror _reflect flip
  st second flip mirror _reflect flip _two ;

: _set-zero ( h:list i:int j:int -- list )
  h [ :> k :> row k i = [ row [ :> m :> x m j = [ 0.0 ] [ x ] if ] mapi ] [ row ] if ] mapi ;

: _cell ( h:list i:int j:int -- any )
  h i nth j nth ;

\ The start of a double step on the block from lo to hi: the first column of h h - s h + t, where s and t are the sum and the
\ product of the two shifts. These are the eigenvalues of the last two rows, or numbers made up after ten steps in vain.
: _double-start ( h:list lo:int hi:int turn:int -- list )
  h hi 1 - hi 1 - _cell :> a
  h hi hi _cell :> d
  h hi hi 1 - _cell abs h hi 1 - hi 2 - _cell abs + :> w
  turn 10 mod 9 = :> stuck
  stuck [ 1.5 w * ] [ a d + ] if :> s
  stuck [ w w * ] [ a d * h hi 1 - hi _cell h hi hi 1 - _cell * - ] if :> t
  h lo lo _cell :> p
  h lo 1 + lo _cell :> q
  {
    p p s - * h lo lo 1 + _cell q * + t +
    q p h lo 1 + lo 1 + _cell + s - *
    q h lo 2 + lo 1 + _cell *
  } ;

\ Both shifts at once, so that real cells stay real: reflections of three rows chase the bulge down.
: _double-step ( st:list lo:int hi:int turn:int -- list )
  lo hi range st [
    :> k :> now
    now first :> h
    k lo = [ h lo hi turn _double-start ] [
      k k 3 + hi 1 + min range [ h swap k 1 - _cell ] map
    ] if k _mirror :> m
    now m _reflect-both :> next
    k lo = [ next ] [
      k 1 + k 3 + hi 1 + min range next first [ k 1 - _set-zero ] reduce next second _two
    ] if
  ] reduce ;

\ One shift, for complex cells.
: _single-step ( st:list lo:int hi:int turn:int -- list )
  st first lo hi 1 + _block turn _shift :> mu
  lo hi range { st first 0.0 mu - _add-diagonal { } } [
    :> i :> job
    job first :> now
    now i i _cell now i 1 + i _cell _givens :> g
    now i g _turn-rows i 1 + i _set-zero job second i g _two append _two
  ] reduce :> job
  job second { job first st second } [
    :> turn-of :> now
    turn-of first :> i
    turn-of second :> g
    now first i g _turn-columns now second i g _turn-columns _two
  ] reduce :> done
  done first mu _add-diagonal done second _two ;

\ Two real rows at i: with real eigenvalues, turned so that the lower left cell is 0; a complex pair keeps its block.
: _open-pair ( st:list i:int -- list )
  st first :> h
  h i i _cell :> a
  h i i 1 + _cell :> b
  h i 1 + i _cell :> c
  h i 1 + i 1 + _cell :> d
  a d - 2.0 / :> half
  half half * b c * + 0.0 < [ st ] [
    a b c d _pair first _re math:>num :> v
    v d - :> x
    b abs v a - abs + c abs x abs + > [ b v a - ] [ x c ] if _givens :> g
    st i g _rotate :> next
    next first i 1 + i _set-zero next second _two
  ] if ;

\ One turn of the search. The job is { st hi turn }: rows below hi are done.
: _settle-last ( job:list real:bool scale:num -- list )
  job first :> now
  job second :> hi
  job 2 nth :> turn
  now first 0 hi 1 + _block scale _split-at :> at
  at 0 > [ now first at at 1 - _set-zero now second _two ] [ now ] if :> st
  turn 60 > [ "the Schur form did not settle in 60 steps" fail-range ] when
  {
    [ at hi = ] [ st hi 1 - 0 _three ]
    [ real at hi 1 - = and ] [ st at _open-pair hi 2 - 0 _three ]
    [ st at hi turn real [ _double-step ] [ _single-step ] if hi turn 1 + _three ]
  } cond ;

\ The unit number that makes the largest cell of a column real and positive.
: _column-turn ( v:list -- any )
  v 0.0 [ _size max ] reduce :> big
  v [ _size big 1.0 1e-9 - * >= ] find v swap nth :> lead
  lead math:conj lead _size / ;

: schur ( rows:list -- list )
  "The Schur form { u t } of square rows, with a = u t u*: the columns of u have length 1 and stand at right angles, and t is upper triangular with the eigenvalues on its diagonal. Real rows give real factors, where a complex pair of eigenvalues is a block of two rows. The largest cell of each column of u is positive. Decimals only." doc
  "Matrices" category
  rows _decimals :> a
  a _largest dup 0.0 = [ drop 1.0 ] when :> scale
  a [ [ scale / ] map ] map :> near
  near [ [ _real? ] all? ] all? :> real
  near len :> n
  near n 1.0 0.0 _unit-rows _hessenberg :> bent
  \ The rounding that the rotations left where zeros belong would grow in the steps below.
  bent first [ :> i [ :> j :> x j i 1 - < [ 0.0 ] [ x ] if ] mapi ] mapi bent second _two n 1 - 0 _three
  [ dup second 0 > ] [ real n int>num _settle-last ] while first :> st
  st second flip [ _column-turn ] map :> turns
  st second [ [ :> j turns j nth * _dusted ] mapi ] map
  st first [ :> i :> row row [ :> j :> x
    j i 1 - < [ 0.0 ] [ x turns j nth * turns i nth math:conj * _dusted scale * ] if
  ] mapi ] mapi _two ;

\ ---- singular values: rotations on pairs of columns until all are at right angles ----

: _inner ( a:list b:list -- any )
  0 a len range 0.0 [ :> i a i nth math:conj b i nth * + ] reduce ;

\ st is { columns turned }, a column { a v size }: a column of the matrix, the same mixture of the identity's, and |a|^2.
: _jacobi-pair ( st:list p:int q:int -- list )
  st first :> cols
  cols p nth :> x
  cols q nth :> y
  x 2 nth :> aa
  y 2 nth :> bb
  x first y first _inner :> g
  g _size :> r
  r aa sqrt bb sqrt * _eps * <= [ st ] [
    bb aa - 2.0 r * / :> z
    1.0 z abs z z * 1.0 + sqrt + / z 0.0 < [ neg ] when :> t
    1.0 t t * 1.0 + sqrt / :> c
    g r / :> turn
    c t * :> s
    0.0 s turn math:conj * - :> down
    s turn * :> up
    { x first c y first down _blend x second c y second down _blend aa t r * - 0.0 max } :> x2
    { x first up y first c _blend x second up y second c _blend bb t r * + } :> y2
    cols [ :> k :> old { [ k p = ] [ x2 ] [ k q = ] [ y2 ] [ old ] } cond ] mapi true _two
  ] if ;

\ The sizes are taken anew before each round, so that their rounding does not build up.
: _sweep ( cols:list -- list )
  cols len :> n
  cols [ :> pair { pair first pair second pair first _square-sum } ] map :> fresh
  0 n range { fresh false } [ :> p :> st p 1 + n range st [ p swap _jacobi-pair ] reduce ] reduce ;

: _settle-columns ( cols:list -- list )
  { cols true 0 } [ dup second ] [
    :> st
    st 2 nth 60 > [ "the singular values did not settle in 60 rounds" fail-range ] when
    st first _sweep :> next
    { next first next second st 2 nth 1 + }
  ] while first ;

\ A vector of length 1 at right angles to those of the list, which are too: the unit vector that keeps the most of its length,
\ with their parts taken off twice.
: _strip ( v:list others:list -- list )
  others v [ :> u :> now now 1.0 u 0.0 u now _inner - _blend ] reduce ;

: _fresh ( others:list n:int -- list )
  n 1.0 0.0 _unit-rows [ others _strip ] map [ _square-sum neg ] sort-by first others _strip :> v
  1.0 v _square-sum sqrt / :> f
  v [ f * ] map ;

\ { u s v } with u and v as lists of columns, for square rows with a largest cell near 1; long is the longer side of the matrix.
: _svd-square ( rows:list long:int -- list )
  rows len :> m
  rows _width :> n
  n 1.0 0.0 _unit-rows :> one
  rows flip [ :> j one j nth _two ] mapi _settle-columns
  [ :> pair { pair first _square-sum sqrt pair first pair second } ] map
  [ first neg ] sort-by :> found
  found first first long int>num _eps * * :> dust
  found { { } { } { } } [
    :> one-of :> acc
    one-of first :> s
    s dust <= [ acc first m _fresh ] [ one-of second [ s / ] map ] if :> u
    { acc first u append acc second s dust <= [ 0.0 ] [ s ] if append acc 2 nth one-of 2 nth append }
  ] reduce ;

\ The same for rows longer than wide: the triangle under them has the same s and v.
: _svd-tall ( rows:list -- list )
  rows len :> m
  rows _width :> n
  m n = [ rows m _svd-square ] [
    rows _triangle :> st
    st first 0 n slice m _svd-square :> found
    found first flip 0 m n - range [ drop n _zeros ] map cat st second _reflect-back flip
    found second found 2 nth _three
  ] if ;

\ The largest cell of the column of v made real and positive, and the column of u turned with it.
: _face ( u:list v:list -- list )
  v 0.0 [ _size max ] reduce :> big
  v [ _size big 1.0 1e-9 - * >= ] find v swap nth :> lead
  lead math:conj lead _size / :> turn
  { u [ turn * _dusted ] map v [ turn * _dusted ] map } ;

: svd ( rows:list -- list )
  "The singular value decomposition { u s v } with a = u diag(s) v*: s is a list of numbers from the largest down, as many as the shorter side of a, and u and v are rows whose columns have length 1 and stand at right angles. A value below 2.2e-16 times the largest and the longer side is 0.0. Decimals only." doc
  "Matrices" category
  rows "a singular value calculation" _check-singular
  rows _decimals :> a
  a _largest dup 0.0 = [ drop 1.0 ] when :> scale
  a [ [ scale / ] map ] map :> b
  a len a _width >= :> tall
  tall [ b ] [ b _adjoint ] if _svd-tall :> found
  tall [ found first ] [ found 2 nth ] if :> u
  tall [ found 2 nth ] [ found first ] if :> v
  u [ :> i v i nth _face ] mapi :> faced
  {
    faced [ first ] map flip
    found second [ scale * ] map
    faced [ second ] map flip
  } ;

\ ---- norms and the condition number ----

\ The modulus of a cell: exact for a real or an imaginary one, else a decimal where decimals are wanted.
: _modulus ( x:any what:str -- any )
  {
    [ x _im 0 = ] [ x _re abs ]
    [ x _re 0 = ] [ x _im abs ]
    [ { { x } } what need-decimals x _size ]
  } cond ;

: _row-size ( rows:list what:str -- any )
  rows [ 0 [ what _modulus + ] reduce ] map 0 [ max ] reduce ;

: _frobenius ( rows:list -- num )
  rows "the Frobenius norm" need-decimals
  rows _largest :> big
  big 0.0 = [ 0.0 ] [ rows [ [ big / ] map _square-sum ] map 0.0 [ + ] reduce sqrt big * ] if ;

: size-of ( rows:list kind:str -- any )
  "The norm of a matrix: column (the largest sum of the sizes of a column), row (the same for rows), frobenius (the root of the sum of the squares) or spectral (the largest singular value)." doc
  "Matrices" category
  kind {
    "column" [ rows _adjoint "the column norm" _row-size ]
    "row" [ rows "the row norm" _row-size ]
    "frobenius" [ rows _frobenius ]
    [ rows "the spectral norm" need-decimals rows svd second first ]
  } case ;

: _singular ( -- )
  "the matrix is singular, so its condition number is infinite" fail-range ;

: _spread ( rows:list -- num )
  rows "the spectral condition number" need-decimals
  rows svd second :> s
  s last 0.0 = [ _singular ] when
  s first s last / ;

: condition ( rows:list kind:str -- any )
  "The condition number of a matrix: its norm times the norm of its inverse, or for spectral, which needs no square matrix, the largest singular value over the smallest. A singular matrix is E_RANGE." doc
  "Matrices" category
  kind "spectral" = [ rows _spread ] [
    rows "a condition number" _square
    rows rows tolerance rref second len rows len < rows _exact-rows? and [ _singular ] when
    [ rows matrix:from-list matrix:inv ] [ drop _singular rows ] try la:rows kind size-of
    rows kind size-of *
  ] if ;

\ ---- least squares ----

: _product ( a:list b:list -- list )
  b flip :> cols
  a [ :> row cols [ :> col 0 col len range 0 [ :> k row k nth col k nth * + ] reduce ] map ] map ;

\ (m* m)^-1 m* b for m with independent columns, exactly.
: _normal ( m:list b:list -- list )
  m _adjoint :> t
  t b _product :> right
  t m _product [ :> i :> row row right i nth cat ] mapi 0.0 rref first
  [ m _width m _width b _width + slice ] map ;

\ With a = c f, where c has the pivot columns of a and f the rows of its echelon form, x = f* (f f*)^-1 (c* c)^-1 c* b.
: _exact-least ( a:list b:list -- list )
  a 0.0 rref :> st
  st second :> pivots
  pivots len 0 = [ 0 a _width range [ drop 0 b _width range [ drop 0 ] map ] map ] [
    a [ :> row pivots [ row swap nth ] map ] map :> c
    st first 0 pivots len slice :> f
    c b _normal :> y
    f _adjoint :> t
    t f t _product [ :> i :> row row y i nth cat ] mapi 0.0 rref first
    [ pivots len pivots len b _width + slice ] map _product
  ] if ;

\ x = v diag(1 / s) u* b, without the directions whose singular value is rounding.
: _decimal-least ( a:list b:list -- list )
  a svd :> found
  found second :> s
  s first a len a _width max int>num * 2.0 * _eps * :> least
  found first _adjoint b _decimals _product
  [ :> i s i nth least <= [ [ 0.0 * ] map ] [ [ s i nth / ] map ] if ] mapi
  found 2 nth swap _product ;

: least-squares ( a:list b:list -- list )
  "The x that makes the length of a x - b least, one column for each column of b; where many do, the shortest of them. Exact rows give an exact x, whatever the shape and rank of a." doc
  "Matrices" category
  a len b len <> [
    "the right-hand side has " b len int>str cat " rows and the matrix " cat a len int>str cat fail-range
  ] when
  a "least-squares" _check-singular
  a _exact-rows? b _exact-rows? and [ a b _exact-least ] [ a b _decimal-least ] if ;

: residual ( a:list x:list b:list -- list )
  "b - a x, row by row." doc
  "Matrices" category
  a x _product [ :> i :> row row [ :> j b i nth j nth swap - ] mapi ] mapi ;

\ ---- the discrete Fourier transform ----

0.7071067811865476 CONSTANT _half-root

\ { cos sin } of a quarter turn times r / n.
: _cos-sin ( r:int n:int -- list )
  1.5707963267948966 r int>num * n int>num / :> t
  { t cos t sin } ;

\ The same for r from 0 to n - 1, from an angle of at most an eighth of a turn.
: _quarter-part ( r:int n:int -- list )
  {
    [ r 0 = ] [ { 1 0 } ]
    [ r 2 * n = ] [ { _half-root _half-root } ]
    [ r 2 * n < ] [ r n _cos-sin ]
    [ n r - n _cos-sin rev ]
  } cond ;

: _number ( re:any im:any -- any )
  im 0 = [ re ] [ re im cplx:make ] if ;

\ exp(-2 pi i k / n), exact at the quarter turns.
: _turn-of ( k:int n:int -- any )
  k 4 * n div :> quarter
  k 4 * n mod n _quarter-part :> at
  at first :> c
  at second :> s
  quarter {
    0 [ c 0 s - _number ]
    1 [ 0 s - 0 c - _number ]
    2 [ 0 c - s _number ]
    [ s c _number ]
  } case ;

: _smallest-factor ( n:int -- int )
  2 [ dup dup * n <= over n swap mod 0 <> and ] [ 1 + ] while :> p
  p p * n <= [ p ] [ n ] if ;

\ The transform of xs, where turns has the powers of the root of the whole length and step is the whole length over this one.
: _transform ( xs:list turns:list step:int -- list )
  xs len :> n
  n 1 = [ xs ] [
    n _smallest-factor :> p
    n p div :> m
    turns len :> whole
    0 p range [ :> r 0 m range [ p * r + xs swap nth ] map turns step p * recurse ] map :> parts
    0 n range [
      :> k
      0 p range 0 [
        :> r
        parts r nth k m mod nth :> x
        r k * step * whole mod :> at
        at 0 = [ x ] [ x turns at nth * ] if +
      ] reduce
    ] map
  ] if ;

: _transform-rows ( rows:list -- list )
  rows _width :> n
  0 n range [ n _turn-of ] map :> turns
  rows [ turns 1 _transform ] map ;

\ A part of a cell that is only rounding, as 0.0.
: _clear-dust ( x:any dust:num -- any )
  x _re math:>num :> a
  x _im math:>num :> b
  a abs dust <= [ 0.0 ] [ a ] if b abs dust <= [ ] [ b cplx:make ] if ;

: fourier ( rows:list inverse:bool -- list )
  "The discrete Fourier transform of every row and then of every column, with exp(-2 pi i j k / n) and no factor; the inverse has the other sign and divides by the number of cells. Exact for exact cells where both sides are 1, 2 or 4 long." doc
  "Matrices" category
  { 1 2 4 } :> quarters
  rows _exact-rows? quarters rows len contains? and quarters rows _width contains? and :> exact
  exact [ rows ] [ rows "this transform" need-decimals rows _decimals ] if
  inverse [ [ [ math:conj ] map ] map ] when :> now
  now _transform-rows flip _transform-rows flip :> done
  rows len rows _width * :> n
  inverse [ done [ [ math:conj n _quot ] map ] map ] [ done ] if :> scaled
  exact [ scaled ] [
    rows 0.0 [ 0.0 [ _size + ] reduce + ] reduce _eps * :> dust
    inverse [ dust n int>num / ] [ dust ] if :> least
    scaled [ [ least _clear-dust ] map ] map
  ] if ;
