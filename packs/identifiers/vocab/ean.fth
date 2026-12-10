\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ ean: the GS1 check digit of EAN-8, EAN-13, UPC-A and GTIN-14, written in FL on the core words; no primitives. The four
\ numbers are told apart by their length. Two words: the check digit, and a validity flag.
IN: ean

\ The text without spaces and hyphens, which are allowed as separators.
: _clean ( text:str -- str )
  text strip-space "-" split "" join ;

\ The digit values of the text, most significant first; a character that is not a decimal digit is E_COERCE.
: _values ( digits:str -- list )
  digits str>codes [
    dup dec-digit? not [ "a character is not a decimal digit" fail-coerce ] when
    48 -
  ] map ;

\ The GS1 weighted sum: counting from the right, the digits at positions p with (p + shift) even weigh 3 and the others 1.
: _sum ( vals:list shift:int -- int )
  vals rev [ shift + 2 mod 0 = [ 3 * ] when ] mapi sum ;

: check-digit ( digits:str -- str )
  "The GS1 check digit of a number without its check digit, as one decimal digit: 7 digits for an EAN-8, 11 for a UPC-A, 12 for an EAN-13 and 13 for a GTIN-14. Spaces and hyphens in the input are ignored. A character that is not a decimal digit is an error, and so is any other length. The empty input gives the empty text." doc
  "Hashing" category
  digits _clean :> text
  text len 0 = [ "" exit ] when
  text _values :> vals
  vals len { 7 11 12 13 } swap contains? not
  [ "an EAN-8 has 7 digits before the check digit, a UPC-A 11, an EAN-13 12 and a GTIN-14 13" fail-range ] when
  10 vals 0 _sum 10 mod - 10 mod int>str ;

META: check-digit
  use-when "You are making a barcode number (EAN-13, EAN-8, UPC-A, GTIN-14) and need the check digit to append." ;
  see-also ean:validate luhn:check-digit ;
  link "https://www.gs1.org/services/how-calculate-check-digit-manually" "GS1: how to calculate a check digit" ;
;

: validate ( digits:str -- bool )
  "True when the number, with its last digit as the check digit, passes the GS1 test and is 8 digits (EAN-8), 12 (UPC-A), 13 (EAN-13) or 14 (GTIN-14) long. Spaces and hyphens in the input are ignored. Any other length is not valid. A character that is not a decimal digit is an error. The empty input is not valid." doc
  "Hashing" category
  digits _clean _values :> vals
  vals len { 8 12 13 14 } swap contains?
  [ vals 1 _sum 10 mod 0 = ] [ false ] if ;

META: validate
  use-when "You have a barcode number (EAN-13, EAN-8, UPC-A, GTIN-14) and want to see whether its check digit is right. A pass is not proof the product exists." ;
  see-also ean:check-digit luhn:validate ;
  link "https://www.gs1.org/services/how-calculate-check-digit-manually" "GS1: how to calculate a check digit" ;
;
