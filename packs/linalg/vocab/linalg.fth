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
IN: linalg

\ ---- private: text in, text out ----

: _trim ( t:str -- str )
  t [ space? ] trim-start [ space? ] trim-end ;

\ A typed slot coerces the text to the kind at the call, so this is the parser.
: _mat-in ( m:ext{matrix} -- ext{matrix} ) m ;

: _mat ( t:str -- ext{matrix} )
  t _trim _mat-in ;

\ An ext value prints itself; a plain int or num is written by value:to-text.
: _text ( x:any -- str )
  x type "ext" = [ x ext>text ] [ x value:to-text ] if ;

: _vector ( v:list -- str )
  v matrix:from-list ext>text ;

: _value ( pair:list -- str )
  pair first _text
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
