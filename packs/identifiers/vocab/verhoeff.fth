\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ verhoeff: the Verhoeff check digit (Jacobus Verhoeff, 1969), written in FL on the core words; no primitives. It
\ catches every single-digit error and every adjacent transposition. Two words: the check digit, and a validity flag.
IN: verhoeff

\ The multiplication table of the dihedral group D5, the 100 products d(row, column) row by row: elements 0 to 4 are the
\ rotations and 5 to 9 the reflections. The table is the definition of the algorithm.
: _d ( -- list )
  { 0 1 2 3 4 5 6 7 8 9
    1 2 3 4 0 6 7 8 9 5
    2 3 4 0 1 7 8 9 5 6
    3 4 0 1 2 8 9 5 6 7
    4 0 1 2 3 9 5 6 7 8
    5 9 8 7 6 0 4 3 2 1
    6 5 9 8 7 1 0 4 3 2
    7 6 5 9 8 2 1 0 4 3
    8 7 6 5 9 3 2 1 0 4
    9 8 7 6 5 4 3 2 1 0 } ;

\ The permutation table: row i is the permutation (1 5 7 6 2 8 3 0 9 4) applied i times, for i from 0 to 7.
: _p ( -- list )
  { 0 1 2 3 4 5 6 7 8 9
    1 5 7 6 2 8 3 0 9 4
    5 8 0 3 7 9 6 1 4 2
    8 9 1 6 0 4 3 5 2 7
    9 4 5 3 1 2 6 8 7 0
    4 2 8 6 5 7 3 9 0 1
    2 7 9 3 8 0 6 4 1 5
    7 0 4 6 9 1 3 2 5 8 } ;

\ The inverse of each element of D5: the j with d(i, j) = 0.
: _inv ( -- list )
  { 0 4 3 2 1 5 6 7 8 9 } ;

\ The digit values of the text, most significant first; a character that is not a decimal digit is E_COERCE.
: _values ( digits:str -- list )
  digits str>codes [
    dup dec-digit? not [ "a character is not a decimal digit" fail-coerce ] when
    48 -
  ] map ;

\ The running value c of the algorithm. Counting from the right, the digit at position i goes through row
\ (i + shift) mod 8 of the permutation table, and c becomes d(c, that value).
: _run ( vals:list shift:int -- int )
  vals rev [ shift + 8 mod 10 * + _p swap nth ] mapi
  0 [ swap 10 * + _d swap nth ] reduce ;

: check-digit ( digits:str -- str )
  "The Verhoeff check digit for the digits, as one decimal digit: append it to make a valid number. A character that is not a decimal digit is an error. The empty input gives the empty text." doc
  "Hashing" category
  digits len 0 =
  [ "" ]
  [ digits _values 1 _run _inv swap nth int>str ]
  if ;

META: check-digit
  use-when "You are making an identifier number and need the Verhoeff check digit to append, so that the whole number passes the Verhoeff test." ;
  see-also verhoeff:validate luhn:check-digit ;
  link "https://en.wikipedia.org/wiki/Verhoeff_algorithm" "Verhoeff algorithm on Wikipedia" ;
;

: validate ( digits:str -- bool )
  "True when the digits, including their last digit as the check digit, pass the Verhoeff test. The empty input is not valid. A character that is not a decimal digit is an error." doc
  "Hashing" category
  digits len 0 = [ false ] [ digits _values 0 _run 0 = ] if ;

META: validate
  use-when "You have a number with its Verhoeff check digit and want to see whether it passes the test. A pass is not proof the number is real." ;
  see-also verhoeff:check-digit luhn:validate ;
  link "https://en.wikipedia.org/wiki/Verhoeff_algorithm" "Verhoeff algorithm on Wikipedia" ;
;
