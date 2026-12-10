\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ vin: the check digit of the vehicle identification number (ISO 3779 / 49 CFR 565), written in FL on the core words; no
\ primitives. Position 9 of a North American VIN holds a check digit: the letters become numbers, each place has a weight,
\ and the weighted sum modulo 11 is the check digit (10 is written X). Two words: the check digit, and a validity flag.
\ Vehicles made for other regions do not always have a check digit in position 9: this test is for North America.
IN: vin

\ The values of the letters A to Z (0 where the letter is not used in a VIN: I, O and Q), one digit per letter.
: _letter-values ( -- str )
  "123456780123450709" "23456789" cat ;

\ The weight of each of the 17 places; place 9 (the check digit) weighs 0.
: _weights ( -- list )
  { 8 7 6 5 4 3 2 10 0 9 8 7 6 5 4 3 2 } ;

\ The text without spaces and hyphens, which are allowed as separators, in upper case.
: _clean ( text:str -- str )
  text upper strip-space "-" split "" join ;

\ The transliterated value of a character: a digit is itself, a letter other than I, O and Q is its number, anything
\ else is E_COERCE.
: _value ( c:int -- int )
  {
    [ c dec-digit? ] [ c 48 - ]
    [ c 65 90 between? c 73 <> and c 79 <> and c 81 <> and ] [ _letter-values c 65 - c 64 - slice str>int ]
    [ "a character is not allowed in a VIN (letters other than I, O and Q, and digits)" fail-coerce 0 ]
  } cond ;

\ The check digit of the 17 characters, as a value from 0 to 10.
: _check ( text:str -- int )
  text str>codes [ _value ] map [ _weights swap nth * ] mapi sum 11 mod ;

: _show ( v:int -- str )
  v 10 = [ "X" ] [ v int>str ] if ;

: check-digit ( vin:str -- str )
  "The check digit of a VIN, as one character: a digit, or X for 10. The VIN has 17 characters; the character in position 9 is not used (it may be the old check digit or any placeholder such as 0, but must itself be a VIN character). Spaces and hyphens in the input are ignored and it is read in upper case. The letters I, O and Q and any other character that is not a letter or a digit are an error. Any other length is an error. The empty input gives the empty text. This is the check of North America (49 CFR 565); other regions do not always have a check digit." doc
  "Hashing" category
  vin _clean :> text
  text len 0 = [ "" exit ] when
  text str>codes [ _value ] map drop
  text len 17 = not [ "a VIN has 17 characters" fail-range ] when
  text _check _show ;

META: check-digit
  use-when "You are making or fixing a North American VIN and need the check digit that goes in position 9." ;
  see-also vin:validate ean:check-digit ;
  link "https://en.wikipedia.org/wiki/Vehicle_identification_number#Check-digit_calculation" "VIN check-digit calculation" ;
;

: validate ( vin:str -- bool )
  "True when the VIN has 17 characters and the character in position 9 is the check digit of the other 16 (a digit or X). Spaces and hyphens in the input are ignored and it is read in upper case. The letters I, O and Q and any other character that is not a letter or a digit are an error. Any other length is not valid (false), as is the empty input. A pass is the North American test (49 CFR 565): other regions do not always have a check digit in position 9, so a real VIN of such a vehicle can fail." doc
  "Hashing" category
  vin _clean :> text
  text str>codes [ _value ] map drop
  text len 17 =
  [ text _check _show text 8 9 slice = ]
  [ false ]
  if ;

META: validate
  use-when "You have a VIN of a North American vehicle and want to see whether its check digit in position 9 is right." ;
  see-also vin:check-digit ean:validate ;
  link "https://en.wikipedia.org/wiki/Vehicle_identification_number#Check-digit_calculation" "VIN check-digit calculation" ;
;
