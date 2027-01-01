\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ linalg: the public text ops of the pack. Each takes a matrix in the text form of the math pack, [[1, 2], [3, 4]], or a
\ vector [1 2 3], which is one row. Whole numbers, fractions and complex numbers of these are exact; a matrix with a
\ decimal cell is computed in decimals. Everything is FL over the words of the internal vocabulary la.
\
\   linalg:rank         ( m:str -- str )  the number of independent rows
\   linalg:row-reduce   ( m:str -- str )  the reduced row echelon form
\   linalg:null-space   ( m:str -- str )  a basis of the x with a x = 0, one vector to a line
\   linalg:eigenvalues  ( m:str -- str )  the eigenvalues, one to a line, with multiplicities
\   linalg:eigenvectors ( m:str -- str )  each eigenvalue with a basis of its eigenvectors
\   linalg:lu, qr, lq, schur, singular-values  a matrix as a product of simpler ones
\   linalg:matrix-norm, condition-number  how large a matrix is, and how much solving with it magnifies an error
\   linalg:least-squares                  the best answer to a system with none, or the shortest of many
\   linalg:fourier                        the discrete Fourier transform and its inverse
\   linalg:coordinates                    a point in rectangular, cylindrical or spherical coordinates
\   linalg:random-matrix                  a repeatable matrix of random whole numbers
IN: linalg

\ ---- private: text in, text out ----

\ A typed slot coerces the text to the kind at the call, so this is the parser.
: _mat-in ( m:ext{matrix} -- ext{matrix} ) m ;

: _mat ( t:str -- ext{matrix} )
  t util:trim-space _mat-in ;

: _vector ( v:list -- str )
  v matrix:from-list ext>text ;

: _value ( pair:list -- str )
  pair first math:show
  pair second :> times
  times 1 > [ " (multiplicity " cat times int>str cat ")" cat ] when ;

: _space ( triple:list -- str )
  triple 2 nth :> found
  triple _value ": " cat found [ _vector ] map ", " join cat
  found len triple second < [
    "  only " cat found len int>str cat " independent" cat
  ] when ;

\ ---- the ops ----

: rank ( m:str -- str )
  "The rank of a matrix: how many of its rows (or columns) are independent. [[1, 2], [2, 4]] has rank 1, because the second row is twice the first. Whole numbers, fractions and complex numbers are counted exactly. With a decimal cell, a pivot smaller than 1e-12 times the largest cell and the longer side counts as zero. At most 64 rows and columns." doc
  "Math" category
  m _mat la:rows :> rows
  rows la:max-size "rank" la:check-size
  rows rows la:tolerance la:rref second len int>str ;

META: rank
  use-when "You want to know how many of the rows of a matrix say something new, or whether a set of vectors is independent." ;
  expects "A matrix such as [[1, 2], [2, 4]]" ;
  see-also row-reduce null-space ;
;

: row-reduce ( m:str -- str )
  "The reduced row echelon form of a matrix: each pivot is 1, is the only cell of its column that is not zero, and stands to the right of the pivot above. [[1, 2], [3, 4]] gives [[1, 0], [0, 1]]. Put the right-hand side of a system in the last column to read its solutions off the result. Exact for whole numbers, fractions and complex numbers; with a decimal cell, a cell smaller than 1e-12 times the largest cell and the longer side is taken as zero. At most 64 rows and columns. A vector gives a vector." doc
  "Math" category
  m _mat :> a
  a la:rows :> rows
  rows la:max-size "row-reduce" la:check-size
  rows rows la:tolerance la:rref first :> done
  a matrix:to-list first type "list" = [ done ] [ done first ] if _vector ;

META: row-reduce
  use-when "You want to solve a linear system by hand steps, or see which columns of a matrix have pivots." ;
  expects "A matrix such as [[1, 2, 5], [3, 4, 6]]" ;
  see-also rank null-space ;
;

: null-space ( m:str -- str )
  "Every x with a x = 0, as a basis: one vector to a line, and every solution is a sum of multiples of them. [[1, 2], [2, 4]] gives [-2 1]. Exact vectors are scaled to whole numbers with no common factor, decimal ones to length 1. When only x = 0 solves it, a line says so. A decimal cell that is tiny beside the largest one is taken as zero, as rank does. At most 64 rows and columns." doc
  "Math" category
  m _mat la:rows :> rows
  rows la:max-size "null-space" la:check-size
  rows rows la:tolerance la:null-basis :> found
  found len 0 = [ "only the zero vector" ] [ found [ _vector ] map "\n" join ] if ;

META: null-space
  use-when "You want all the solutions of a x = 0, or the combinations of columns that cancel." ;
  expects "A matrix such as [[1, 2], [2, 4]]" ;
  see-also rank row-reduce ;
;

: eigenvalues ( m:str -- str )
  "The eigenvalues of a square matrix, one to a line, smallest first: the numbers k with a x = k x for some x that is not zero. [[2, 1], [1, 2]] gives 1 and 3. Exact cells give exact values, with radicals where needed (1/2+1/2*sqrt(5)) and a note of how often each repeats. Where the characteristic polynomial has no exact roots that can be found, it is E_RANGE; set \"Exact or approximate\" (math.mode) to approx for decimals. A decimal cell gives decimals, each listed as often as it is found; a repeated one can come out as several values that differ in the last places, or by about 1e-8 where there are too few eigenvectors. At most 12 rows." doc
  "Math" category
  m _mat la:eigenvalues [ _value ] map "\n" join ;

META: eigenvalues
  use-when "You have a square matrix and want its growth rates, natural frequencies or principal values." ;
  expects "A square matrix such as [[2, 1], [1, 2]]" ;
  see-also eigenvectors calc:det ;
;

: eigenvectors ( m:str -- str )
  "Each eigenvalue of a square matrix with its eigenvectors, one eigenvalue to a line: [[2, 1], [1, 2]] gives 1: [-1 1] and 3: [1 1]. The vectors of a line are a basis: any sum of multiples of them works too. A line says so when there are fewer vectors than the eigenvalue repeats. Exact vectors are whole numbers with no common factor. An eigenvalue with radicals has no exact vector here and is E_RANGE; set \"Exact or approximate\" (math.mode) to approx for decimal vectors of length 1, each checked against a x = k x. At most 12 rows." doc
  "Math" category
  m _mat la:eigenspaces [ _space ] map "\n" join ;

META: eigenvectors
  use-when "You want the directions that a square matrix only stretches, such as principal axes or modes of vibration." ;
  expects "A square matrix such as [[2, 1], [1, 2]]" ;
  see-also eigenvalues null-space ;
;

\ ---- factors ----

: _vector? ( m:any -- bool )
  m matrix:to-list first type "list" <> ;

\ One factor to a line, each with its name.
: _labelled ( names:list found:list -- str )
  names [ :> i ": " cat found i nth _vector cat ] mapi "\n" join ;

: lu ( m:str part:choice{all|p|l|u}=all -- str )
  "The LU factors of a matrix a: p a = l u, where p only puts the rows in another order, l has ones on its diagonal and zeros above it, and u has zeros below its diagonal. [[0, 1], [2, 3]] gives p: [[0, 1], [1, 0]], l: [[1, 0], [0, 1]] and u: [[2, 3], [0, 1]]. part picks one factor, as a matrix for the next step. Whole numbers, fractions and complex numbers give exact factors, with a row exchange only where a pivot would be zero; with a decimal cell the largest pivot is taken. The matrix need not be square. At most 64 rows and columns." doc
  "Math" category
  m _mat la:rows :> rows
  rows la:max-size "lu" la:check-size
  rows la:lu :> found
  part {
    "p" [ found first _vector ]
    "l" [ found second _vector ]
    "u" [ found 2 nth _vector ]
    [ { "p" "l" "u" } found _labelled ]
  } case ;

META: lu
  use-when "You want the triangular factors of a matrix, to solve with many right-hand sides or to see the steps of elimination." ;
  param part "all, or one factor on its own: p (the order of the rows), l (lower) or u (upper)." ;
  expects "A matrix such as [[2, 1], [6, 8]]" ;
  see-also qr row-reduce calc:solve ;
;

: qr ( m:str part:choice{all|q|r}=all -- str )
  "The QR factors of a matrix a: a = q r, where the columns of q have length 1 and stand at right angles, and r has zeros below its diagonal and no negative number on it. The lengths are square roots, so the factors are decimals: set \"Exact or approximate\" (math.mode) to approx, or write a cell as a decimal; else it is E_RANGE. part picks one factor, as a matrix for the next step. The matrix need not be square; q is. At most 32 rows and columns." doc
  "Math" category
  m _mat la:rows :> rows
  rows la:max-qr-size "qr" la:check-size
  rows "a QR factorisation" la:need-decimals
  rows la:qr :> found
  part {
    "q" [ found first _vector ]
    "r" [ found second _vector ]
    [ { "q" "r" } found _labelled ]
  } case ;

META: qr
  use-when "You want right-angled directions from the columns of a matrix, for example to fit data or turn axes." ;
  param part "all, or one factor on its own: q or r." ;
  expects "A matrix such as [[3.0, 1], [4, 2]]" ;
  see-also lu lq schur singular-values least-squares ;
;

: lq ( m:str part:choice{all|l|q}=all -- str )
  "The LQ factors of a matrix a: a = l q, where l has zeros above its diagonal and no negative number on it, and the rows of q have length 1 and stand at right angles. It is the QR factorisation of the matrix with its rows and columns exchanged. The lengths are square roots, so the factors are decimals: set \"Exact or approximate\" (math.mode) to approx, or write a cell as a decimal; else it is E_RANGE. part picks one factor, as a matrix for the next step. The matrix need not be square; q is. At most 32 rows and columns." doc
  "Math" category
  m _mat la:rows :> rows
  rows la:max-qr-size "lq" la:check-size
  rows "an LQ factorisation" la:need-decimals
  rows la:lq :> found
  part {
    "l" [ found first _vector ]
    "q" [ found second _vector ]
    [ { "l" "q" } found _labelled ]
  } case ;

META: lq
  use-when "You want right-angled directions from the rows of a matrix, for example to find the shortest solution of a system with too few equations." ;
  param part "all, or one factor on its own: l or q." ;
  expects "A matrix such as [[3.0, 4], [1, 2]]" ;
  see-also qr least-squares ;
;

: schur ( m:str part:choice{all|u|t}=all -- str )
  "The Schur form of a square matrix a: a = u t u*, where the columns of u have length 1 and stand at right angles, u* is u with rows and columns exchanged (and conjugated), and t has zeros below its diagonal and the eigenvalues of a on it. A real matrix has real factors: a pair of complex eigenvalues then stands in t as a block of two rows, with one number left of the diagonal. For a symmetric matrix t is diagonal and the columns of u are its eigenvectors. The factors are decimals: set \"Exact or approximate\" (math.mode) to approx, or write a cell as a decimal; else it is E_RANGE. part picks one factor, as a matrix for the next step. At most 12 rows." doc
  "Math" category
  m _mat la:rows :> rows
  rows len rows first len <> [ "a Schur form needs a square matrix" fail-range ] when
  rows la:max-eigen-size "a Schur form" la:check-size
  rows "a Schur form" la:need-decimals
  rows la:schur :> found
  part {
    "u" [ found first _vector ]
    "t" [ found second _vector ]
    [ { "u" "t" } found _labelled ]
  } case ;

META: schur
  use-when "You want the eigenvalues of a square matrix with axes at right angles, which exist even where there are too few eigenvectors." ;
  param part "all, or one factor on its own: u (the axes) or t (the triangle)." ;
  expects "A square matrix such as [[2.0, 1], [1, 2]]" ;
  see-also eigenvalues eigenvectors qr ;
;

: singular-values ( m:str part:choice{values|all|u|v}=values -- str )
  "The singular values of a matrix, one to a line, largest first: how far it stretches space in each of its main directions. part set to all gives the whole decomposition a = u diag(s) v*, where the columns of u and v have length 1 and stand at right angles and v* is v with rows and columns exchanged (and conjugated); u or v gives one factor. They are square roots, so they are decimals: set \"Exact or approximate\" (math.mode) to approx, or write a cell as a decimal; else it is E_RANGE. A value below 2.2e-16 times the largest and the longer side is only rounding and is given as 0.0. At most 16 rows and 256 columns, or the other way round." doc
  "Math" category
  m _mat la:rows :> rows
  rows "a singular value" la:need-decimals
  rows la:svd :> found
  part {
    "values" [ found second [ value:to-text ] map "\n" join ]
    "u" [ found first _vector ]
    "v" [ found 2 nth _vector ]
    [ { "u" "s" "v" } found _labelled ]
  } case ;

META: singular-values
  use-when "You want the main directions of data, the true rank of a noisy matrix, or how close a matrix is to singular." ;
  param part "values, all (u, s and v), or one factor on its own: u or v." ;
  expects "A matrix such as [[3.0, 1], [4, 2]]" ;
  see-also condition-number rank eigenvalues ;
  alias svd ;
;

\ ---- sizes ----

: matrix-norm ( m:str kind:choice{column|row|frobenius|spectral}=column -- str )
  "The size of a matrix as one number. column is the largest sum of the sizes of the cells of a column, and row the same for the rows: both are exact for whole numbers and fractions. frobenius is the root of the sum of the squares of all cells, and spectral the most that the matrix stretches any vector (its largest singular value): these two are decimals, and need \"Exact or approximate\" (math.mode) set to approx or a decimal cell, as column and row do for a complex cell. For [[1, 2], [3, 4]] column gives 6 and row 7. spectral takes at most 16 rows and 256 columns, or the other way round." doc
  "Math" category
  m _mat la:rows kind la:size-of math:show ;

META: matrix-norm
  use-when "You want one number for how large a matrix or an error is." ;
  param kind "column (1-norm), row (infinity norm), frobenius or spectral (2-norm)." ;
  expects "A matrix such as [[1, 2], [3, 4]]" ;
  see-also condition-number singular-values ;
;

: condition-number ( m:str norm:choice{column|row|spectral}=column -- str )
  "How much solving a x = b can magnify a small error in b: 1 is best, and with 1e8 about eight digits can be lost. It is the norm of a times the norm of its inverse. column and row are exact for whole numbers and fractions: [[1, 2], [3, 4]] gives 21. spectral is the largest singular value over the smallest, a decimal that needs \"Exact or approximate\" (math.mode) set to approx or a decimal cell, and takes a matrix that is not square too, up to 16 by 256. A singular matrix is E_RANGE. At most 32 rows for column and row." doc
  "Math" category
  m _mat la:rows :> rows
  norm "spectral" <> [ rows la:max-qr-size "condition-number" la:check-size ] when
  rows norm la:condition math:show ;

META: condition-number
  use-when "You solved a linear system, or are about to, and want to know how far to trust the digits." ;
  param norm "The norm to measure with: column (1-norm), row (infinity norm) or spectral (2-norm)." ;
  expects "A square matrix such as [[1, 2], [3, 4]]" ;
  see-also matrix-norm singular-values calc:solve ;
;

\ ---- least squares ----

: _as-columns ( m:any -- list )
  m la:rows m _vector? [ la:flip ] when ;

: _as-given ( rows:list b:any -- str )
  rows b _vector? [ la:flip first ] when _vector ;

: least-squares ( a:str b:ext{matrix} what:choice{solution|residual}=solution -- str )
  "The x that comes closest to a x = b when no x solves it, as with more equations than unknowns: the sum of the squares of the errors is the least there is. Where many are equally close, as with fewer equations than unknowns, it is the shortest. b is a vector with one number for each row of a, or a matrix with one column for each system. a = [[1, 1], [1, 2], [1, 3]] and b = [1 2 2] give [2/3 1/2]: the best line is y = 2/3 + x/2. what set to residual gives b - a x, the errors left. Whole numbers, fractions and complex numbers of these give an exact answer; with a decimal cell it comes from the singular values. a is at most 16 by 256, either way round." doc
  "Math" category
  a _mat la:rows :> rows
  b _as-columns :> right
  rows right la:least-squares :> x
  what "residual" = [ rows x right la:residual ] [ x ] if b _as-given ;

META: least-squares
  use-when "You have more equations than unknowns, such as measurements to fit a formula to, or a system with no solution or many." ;
  param b "The right-hand side: a vector such as [1 2 2], or a matrix with one column for each system." ;
  param what "solution, or residual for the errors b - a x." ;
  expects "The coefficients, a row for each equation: [[1, 1], [1, 2]]" ;
  see-also calc:solve condition-number ;
  alias lsq ;
;

\ ---- Fourier ----

: fourier ( m:str direction:choice{forward|inverse}=forward -- str )
  "The discrete Fourier transform of a vector: how much of each frequency its numbers hold. Term k (from 0) is the sum of x_j exp(-2 pi i j k / n), with no factor; inverse has the other sign and divides by n, so it brings the vector back. [1 0 0 0] gives [1 1 1 1]. A matrix is transformed along its rows and then its columns. Any length up to 256 works, not only powers of 2, but a large matrix whose sides have large prime factors can pass the limit of steps. Exact cells with sides of 1, 2 or 4 stay exact; any other length needs \"Exact or approximate\" (math.mode) set to approx, or a decimal cell. A part no larger than the rounding of the sums is given as 0.0." doc
  "Math" category
  m _mat :> v
  v la:rows direction "inverse" = la:fourier v _vector? [ first ] when _vector ;

META: fourier
  use-when "You have samples of a signal and want its frequencies, or have the frequencies and want the signal." ;
  param direction "forward, or inverse to go back." ;
  expects "A vector such as [1.0 2 3 4], or a matrix" ;
  see-also calc:show-matrix ;
  alias fft dft ;
;

\ ---- coordinates in space ----

\ A length and an angle as the two sides { a b } at right angles, and back.
: _sides ( r:any angle:any -- list )
  r angle cplx:polar :> z { z math:re z math:im } ;

: _length-angle ( a:any b:any -- list )
  a b cplx:make cplx:norm :> z { z abs z math:arg } ;

: _lower ( p:list -- list )
  p first p 2 nth _sides :> s
  { s second p second s first } ;

: _raise ( p:list -- list )
  p 2 nth p first _length-angle :> s
  { s first p second s second } ;

: _to-cylindrical ( p:list from:str -- list )
  from {
    "rectangular" [ p first p second _length-angle p 2 nth append ]
    "spherical" [ p _lower ]
    [ p ]
  } case ;

: _from-cylindrical ( p:list to:str -- list )
  to {
    "rectangular" [ p first p second _sides p 2 nth append ]
    "spherical" [ p _raise ]
    [ p ]
  } case ;

: coordinates ( v:str from:choice{rectangular|cylindrical|spherical}=rectangular to:choice{rectangular|cylindrical|spherical}=spherical -- str )
  "A point in space in other coordinates. rectangular is [x y z]. cylindrical is [r a z]: the distance from the z axis, the angle around it from the x axis, and the height. spherical is [d a b]: the distance from the origin, the same angle a, and the angle b down from the z axis. Mathematics often writes a as theta and b as phi, physics the other way round. Angles are in radians, or in degrees or gradians when the option \"Angle unit\" (math.angle) is deg or grad. [0 3 4] in degrees is [3 90 4] in cylindrical coordinates, exactly; where there is no exact result it is E_RANGE, unless \"Exact or approximate\" (math.mode) is approx or a number is written as a decimal. A distance below 0 is E_RANGE." doc
  "Math" category
  v _mat :> m
  m _vector? not m matrix:to-list len 3 <> or [ "a point is a vector of three numbers, [x y z]" fail-range ] when
  m matrix:to-list :> p
  p [ math:im 0 = not ] any? [ "coordinates are real numbers" fail-range ] when
  from "rectangular" <> [ p first 0 < ] [ false ] if [ "a distance cannot be below 0" fail-range ] when
  from to = [ p ] [ p from _to-cylindrical to _from-cylindrical ] if _vector ;

META: coordinates
  use-when "You have a point or a force as [x y z] and want its distance and angles, or the other way round." ;
  param from "What the three numbers of the input are." ;
  param to "What the result is." ;
  expects "A vector of three numbers such as [0 3 4]" ;
  see-also calc:polar calc:rect ;
;

\ ---- random ----

: random-matrix ( seed:str rows:int[1..64]=3 columns:int[1..64]=3 from:int[-1000000..1000000]=-9 to:int[-1000000..1000000]=9 -- str )
  "A matrix of random whole numbers that can be repeated: the data input is the seed, any text, and the same seed with the same settings always gives the same matrix. The cells are from the lower limit to the upper one, both included, and are filled row by row. It is for tests and exercises, not for keys: anyone who knows the seed can work it out. A lower limit above the upper one is E_RANGE." doc
  "Math" category
  to from < [ "the lower limit is above the upper one" fail-range ] when
  to from - 1 + :> span
  seed rows columns * math:seeded [ span * 2 53 pow div from + ] map :> cells
  0 rows range [ :> i cells i columns * i 1 + columns * slice ] map _vector ;

META: random-matrix
  use-when "You want a matrix to try something on, and the same one again later." ;
  param rows "How many rows." ;
  param columns "How many columns." ;
  param from "The smallest cell." ;
  param to "The largest cell." ;
  expects "The seed: any text, such as 42" ;
  see-also calc:random ;
;
