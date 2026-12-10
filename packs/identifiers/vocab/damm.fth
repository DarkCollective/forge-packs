\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ damm: the Damm check digit (H. Michael Damm, 2004), written in FL on the core words; no primitives. It uses a
\ weakly totally anti-symmetric quasigroup of order 10 and catches every single-digit error and every adjacent
\ transposition. Two words: the check digit, and a validity flag.
IN: damm

\ The operation table of the quasigroup from Damm's doctoral thesis (2004), the 100 products t(row, column) row by row.
\ It is a Latin square with a zero diagonal that is weakly totally anti-symmetric; the table is the algorithm.
: _t ( -- list )
  { 0 3 1 7 5 9 8 6 4 2
    7 0 9 2 1 5 4 8 6 3
    4 2 0 6 8 7 1 3 5 9
    1 7 5 0 9 8 3 4 2 6
    6 1 2 3 0 4 5 9 7 8
    3 6 7 4 2 0 9 5 8 1
    5 8 6 9 7 2 0 1 3 4
    8 9 4 5 3 6 2 0 1 7
    9 4 3 8 6 1 7 2 0 5
    2 5 8 1 4 3 6 7 9 0 } ;

\ The interim digit after all the digits of the text, from 0: each digit d turns the interim i into t(i, d). A character
\ that is not a decimal digit is E_COERCE.
: _interim ( digits:str -- int )
  digits str>codes 0 [
    dup dec-digit? not [ "a character is not a decimal digit" fail-coerce ] when
    48 - swap 10 * + _t swap nth
  ] reduce ;

: check-digit ( digits:str -- str )
  "The Damm check digit for the digits, as one decimal digit: append it to make a valid number (the interim digit of the digits is the check digit). A character that is not a decimal digit is an error. The empty input gives the empty text." doc
  "Hashing" category
  digits len 0 = [ "" ] [ digits _interim int>str ] if ;

META: check-digit
  use-when "You are making an identifier and need the Damm check digit to append, so that the whole number passes the Damm test." ;
  see-also damm:validate verhoeff:check-digit luhn:check-digit ;
  link "https://en.wikipedia.org/wiki/Damm_algorithm" "Damm algorithm on Wikipedia" ;
;

: validate ( digits:str -- bool )
  "True when the digits, including their last digit as the check digit, pass the Damm test (the interim digit is 0). The empty input is not valid. A character that is not a decimal digit is an error." doc
  "Hashing" category
  digits len 0 = [ false ] [ digits _interim 0 = ] if ;

META: validate
  use-when "You have a number with its Damm check digit and want to see whether it passes the test. A pass is not proof the number is real." ;
  see-also damm:check-digit verhoeff:validate luhn:validate ;
  link "https://en.wikipedia.org/wiki/Damm_algorithm" "Damm algorithm on Wikipedia" ;
;
