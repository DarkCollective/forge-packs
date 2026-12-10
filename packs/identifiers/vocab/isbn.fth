\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ isbn: the check digits of the International Standard Book Number, ISBN-10 (modulus 11, with an X for 10) and
\ ISBN-13 (the GS1 check of the EAN-13), written in FL on the core words; no primitives. Four words: the check digit, a
\ validity flag, and the conversions between the two forms.
IN: isbn

\ The text without spaces and hyphens, which are allowed as separators, in upper case.
: _clean ( text:str -- str )
  text upper strip-space "-" split "" join ;

\ The values of the characters of the text, most significant first. A character that is not a decimal digit is E_COERCE,
\ except an X in the last place when x-ok is true, which has the value 10 (the check digit of an ISBN-10).
: _values ( text:str x-ok:bool -- list )
  text len 1 - :> last
  text str>codes [
    :> i
    :> c
    {
      [ c dec-digit? ] [ c 48 - ]
      [ c 88 = x-ok and i last = and ] [ 10 ]
      [ "a character is not allowed in an ISBN" fail-coerce 0 ]
    } cond
  ] mapi ;

\ The check digit of an ISBN-10 with the nine digits vals: 11 minus the sum of digit times (10 - position), modulo 11.
: _check10 ( vals:list -- str )
  vals rev [ 2 + * ] mapi sum :> total
  11 total 11 mod - 11 mod :> c
  c 10 = [ "X" ] [ c int>str ] if ;

\ The check digit of an ISBN-13 with the twelve digits vals: the GS1 check, the digits at odd places weighing 3.
: _check13 ( vals:list -- str )
  vals rev [ 2 mod 0 = [ 3 * ] when ] mapi sum :> total
  10 total 10 mod - 10 mod int>str ;

\ Which form a number of n characters is, given how many characters the ISBN-10 and the ISBN-13 forms have here
\ (the check digit counted or not): "isbn-10", "isbn-13" or "none".
: _form ( n:int format:str n10:int n13:int -- str )
  {
    [ format "isbn-10" = ] [ n n10 = [ "isbn-10" ] [ "none" ] if ]
    [ format "isbn-13" = ] [ n n13 = [ "isbn-13" ] [ "none" ] if ]
    [ n n10 = ] [ "isbn-10" ]
    [ n n13 = ] [ "isbn-13" ]
    [ "none" ]
  } cond ;

: _valid10? ( text:str -- bool )
  text true _values rev [ 1 + * ] mapi sum 11 mod 0 = ;

: _valid13? ( text:str -- bool )
  text false _values rev [ 2 mod 1 = [ 3 * ] when ] mapi sum 10 mod 0 = ;

: check-digit ( digits:str format:choice{auto|isbn-10|isbn-13}=auto -- str )
  "The check digit of an ISBN without its check digit, as one character: 9 digits for an ISBN-10 (the check digit is a digit or X) and 12 for an ISBN-13, told apart by the length when the format is auto. Spaces and hyphens in the input are ignored. A character that is not a decimal digit is an error, and so is a length that is not 9 or 12 (or not the one the format says). The empty input gives the empty text." doc
  "Hashing" category
  digits _clean :> text
  text len 0 = [ "" exit ] when
  text false _values :> vals
  text len format 9 12 _form :> form
  form "none" = [ "an ISBN has 9 digits (ISBN-10) or 12 digits (ISBN-13) before the check digit" fail-range ] when
  form "isbn-10" = [ vals _check10 ] [ vals _check13 ] if ;

META: check-digit
  use-when "You have the first digits of an ISBN (a book number) and need the check digit to append." ;
  param format "isbn-10 for nine digits, isbn-13 for twelve, or auto to go by the length." ;
  see-also isbn:validate isbn:to-13 ean:check-digit ;
  link "https://en.wikipedia.org/wiki/ISBN" "ISBN on Wikipedia" ;
;

: validate ( isbn:str format:choice{auto|isbn-10|isbn-13}=auto -- bool )
  "True when the ISBN, with its last character as the check digit, passes the test of its form: an ISBN-10 (10 characters, the last may be X) or an ISBN-13 (13 digits), told apart by the length when the format is auto. Spaces and hyphens in the input are ignored. Any other length is not valid. A character that is not a decimal digit, or an X anywhere but last, is an error. The empty input is not valid." doc
  "Hashing" category
  isbn _clean :> text
  text true _values drop
  text len format 10 13 _form :> form
  {
    [ form "isbn-10" = ] [ text _valid10? ]
    [ form "isbn-13" = ] [ text _valid13? ]
    [ false ]
  } cond ;

META: validate
  use-when "You have an ISBN-10 or ISBN-13 and want to see whether its check digit is right. A pass is not proof the book exists." ;
  param format "isbn-10, isbn-13, or auto to go by the length." ;
  see-also isbn:check-digit isbn:to-13 ean:validate ;
  link "https://en.wikipedia.org/wiki/ISBN" "ISBN on Wikipedia" ;
;

: to-13 ( isbn:str -- str )
  "The ISBN-13 of an ISBN-10: 978, then its first nine digits, then the new check digit, as 13 digits without hyphens. The ISBN-10 must have a valid check digit. Spaces and hyphens in the input are ignored. A character that is not a decimal digit, or an X anywhere but last, is an error. The empty input gives the empty text." doc
  "Hashing" category
  isbn _clean :> text
  text len 0 = [ "" exit ] when
  text true _values drop
  text len 10 = not [ "an ISBN-10 has 10 characters" fail-range ] when
  text _valid10? not [ "the check digit of the ISBN-10 is wrong" fail-range ] when
  "978" text 0 9 slice cat :> body
  body false _values _check13 :> c
  body c cat ;

META: to-13
  use-when "You have an ISBN-10 and need the ISBN-13 of the same book, the number used in barcodes and catalogues." ;
  see-also isbn:to-10 isbn:validate ean:validate ;
  link "https://en.wikipedia.org/wiki/ISBN#ISBN-10_to_ISBN-13_conversion" "ISBN-10 to ISBN-13 conversion" ;
;

: to-10 ( isbn:str -- str )
  "The ISBN-10 of an ISBN-13 that begins with 978: its digits 4 to 12, then the new check digit (a digit or X), as 10 characters without hyphens. The ISBN-13 must have a valid check digit, and one that begins with 979 has no ISBN-10 (an error). Spaces and hyphens in the input are ignored. A character that is not a decimal digit is an error. The empty input gives the empty text." doc
  "Hashing" category
  isbn _clean :> text
  text len 0 = [ "" exit ] when
  text false _values drop
  text len 13 = not [ "an ISBN-13 has 13 digits" fail-range ] when
  text _valid13? not [ "the check digit of the ISBN-13 is wrong" fail-range ] when
  text 0 3 slice "978" = not [ "only an ISBN-13 that begins with 978 has an ISBN-10" fail-range ] when
  text 3 12 slice :> body
  body body false _values _check10 cat ;

META: to-10
  use-when "You have an ISBN-13 that begins with 978 and need the older ISBN-10 of the same book." ;
  see-also isbn:to-13 isbn:validate ean:validate ;
  link "https://en.wikipedia.org/wiki/ISBN#ISBN-13_to_ISBN-10_conversion" "ISBN-13 to ISBN-10 conversion" ;
;
