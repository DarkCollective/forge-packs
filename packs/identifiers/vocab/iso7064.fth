\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ iso7064: the check character systems of ISO/IEC 7064:2003, written in FL on the core words; no primitives. The five pure
\ systems (MOD 11-2, 37-2, 97-10, 661-26 and 1271-36) and the three hybrid systems (MOD 11,10, 27,26 and 37,36). Two
\ words: the check characters, and a validity flag. MOD 97-10 is the check of the IBAN (see the iban vocabulary).
\
\ A pure system MOD M-r weighs the characters by powers of r from the right and is valid when the weighted sum is 1
\ modulo M. A hybrid system MOD (r+1),r runs a sum modulo r and a doubling modulo r + 1 along the text.
IN: iso7064

\ ---- the systems ----

\ The characters of a system in value order: the character at position v has the value v. MOD 11-2 has an X for 10 and
\ MOD 37-2 a * for 36.
: _alphabet ( system:str -- str )
  {
    [ system "mod-11-2" = ] [ "0123456789X" ]
    [ system "mod-37-2" = ] [ "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ*" ]
    [ system "mod-97-10" = system "hybrid-11-10" = or ] [ "0123456789" ]
    [ system "mod-661-26" = system "hybrid-27-26" = or ] [ "ABCDEFGHIJKLMNOPQRSTUVWXYZ" ]
    [ "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ" ]
  } cond ;

\ The modulus M of the name MOD M-r or MOD M,r.
: _modulus ( system:str -- int )
  {
    [ system "mod-11-2" = system "hybrid-11-10" = or ] [ 11 ]
    [ system "mod-37-2" = system "hybrid-37-36" = or ] [ 37 ]
    [ system "mod-97-10" = ] [ 97 ]
    [ system "mod-661-26" = ] [ 661 ]
    [ system "mod-1271-36" = ] [ 1271 ]
    [ 27 ]
  } cond ;

\ The radix r of the name: the weight of a pure system's characters grows by this factor leftwards.
: _radix ( system:str -- int )
  {
    [ system "mod-11-2" = system "mod-37-2" = or ] [ 2 ]
    [ system "mod-97-10" = system "hybrid-11-10" = or ] [ 10 ]
    [ system "mod-661-26" = system "hybrid-27-26" = or ] [ 26 ]
    [ 36 ]
  } cond ;

: _hybrid? ( system:str -- bool )
  system "hybrid-" starts-with? ;

\ The number of check characters: two for MOD 97-10, 661-26 and 1271-36, one for the others.
: _width ( system:str -- int )
  system "mod-97-10" = system "mod-661-26" = or system "mod-1271-36" = or [ 2 ] [ 1 ] if ;

\ ---- reading the text ----

\ The values of the characters of the text in the alphabet, most significant first. The text is read in upper case. A
\ character that is not in the alphabet is E_COERCE.
: _values ( text:str alphabet:str -- list )
  text upper str>codes [
    cp>str alphabet swap index-of
    dup 0 < [ "a character is not allowed in this system" fail-coerce ] when
  ] map ;

\ The values of the data characters. In MOD 11-2 the X is a check character only, so data is digits.
: _data-values ( text:str system:str -- list )
  text system "mod-11-2" = [ "0123456789" ] [ system _alphabet ] if _values ;

\ The values of a whole text with its check characters: as the data, but a MOD 11-2 text may end in X.
: _all-values ( text:str system:str -- list )
  system "mod-11-2" =
  [
    text 0 text len 1 - slice "0123456789" _values
    text text len 1 - text len slice "0123456789X" _values cat
  ]
  [ text system _alphabet _values ]
  if ;

\ ---- the pure systems ----

\ The Horner sum of the values modulo M: the last value weighs 1, the one before it r, and so on.
: _horner ( vals:list system:str -- int )
  system _modulus :> m
  system _radix :> r
  vals 0 [ swap r * + m mod ] reduce ;

\ The check value of a pure system: C = M + 1 - S, where S is the sum of the data with the places of the check
\ characters left free. One check character takes C modulo M; two take C as it is (02 to 98 for MOD 97-10, as the IBAN).
: _pure-value ( vals:list system:str -- int )
  system _modulus :> m
  system _width :> w
  vals system _horner system _radix w m powmod * m mod :> s
  m 1 + s -
  w 1 = [ m mod ] when ;

\ ---- the hybrid systems ----

\ The running value of a hybrid system after the last character: start with r; add each value and take it modulo r (a 0
\ becomes r); double it modulo r + 1. The sum before doubling is 1 exactly when the running value is 2.
: _hybrid-run ( vals:list system:str -- int )
  system _radix :> r
  vals r [ + r mod dup 0 = [ drop r ] when 2 * r 1 + mod ] reduce ;

: _hybrid-value ( vals:list system:str -- int )
  system _radix :> r
  vals system _hybrid-run :> p
  r 1 + p - r mod ;

\ ---- the ops ----

\ The characters of the check value c: one character, or two (the digits of c in the radix of the alphabet).
: _chars ( c:int system:str -- str )
  system _alphabet :> alphabet
  alphabet len :> b
  system _width 1 =
  [ alphabet c nth ]
  [ alphabet c b div nth alphabet c b mod nth cat ]
  if ;

: check-digit ( text:str system:choice{mod-11-2|mod-37-2|mod-97-10|mod-661-26|mod-1271-36|hybrid-11-10|hybrid-27-26|hybrid-37-36}=mod-97-10 -- str )
  "The check characters of ISO/IEC 7064 for the text, as one character (two for MOD 97-10, 661-26 and 1271-36): append them to make a valid text. The text is read in upper case: digits for MOD 11-2, MOD 97-10 and MOD 11,10; letters for MOD 661-26 and MOD 27,26; digits and letters for MOD 1271-36 and MOD 37,36; and for MOD 37-2 digits, letters and *. A character that is not allowed is an error. The empty input gives the empty text." doc
  "Hashing" category
  text len 0 = [ "" ] [
    text system _data-values :> vals
    system _hybrid? [ vals system _hybrid-value ] [ vals system _pure-value ] if
    system _chars
  ] if ;

META: check-digit
  use-when "You are making an ORCID, a creditor reference or another identifier with an ISO/IEC 7064 check and need the check characters to append." ;
  param system "The system: MOD 11-2 (ORCID, with an X for 10), 37-2, 97-10 (IBAN and ISO 11649; two digits), 661-26, 1271-36 (two characters each), or the hybrid systems 11,10 (German tax numbers), 27,26 and 37,36." ;
  see-also iso7064:validate luhn:check-digit verhoeff:check-digit damm:check-digit ;
  link "https://en.wikipedia.org/wiki/ISO_7064" "ISO 7064 on Wikipedia" ;
;

: validate ( text:str system:choice{mod-11-2|mod-37-2|mod-97-10|mod-661-26|mod-1271-36|hybrid-11-10|hybrid-27-26|hybrid-37-36}=mod-97-10 -- bool )
  "True when the text, including its last character or two as the check characters, passes the ISO/IEC 7064 test of the system. The text is read in upper case, with the characters of check-digit (MOD 11-2 may also end in X). The empty input is not valid. A character that is not allowed is an error." doc
  "Hashing" category
  text len 0 = [ false ] [
    text system _all-values :> vals
    system _hybrid? [ vals system _hybrid-run 2 = ] [ vals system _horner 1 = ] if
  ] if ;

META: validate
  use-when "You have an ORCID, a creditor reference or another ISO/IEC 7064 identifier and want to see whether it passes. A pass is not proof it is real." ;
  param system "The system: MOD 11-2 (ORCID, with an X for 10), 37-2, 97-10 (IBAN and ISO 11649; two digits), 661-26, 1271-36 (two characters each), or the hybrid systems 11,10 (German tax numbers), 27,26 and 37,36." ;
  see-also iso7064:check-digit luhn:validate verhoeff:validate damm:validate ;
  link "https://en.wikipedia.org/wiki/ISO_7064" "ISO 7064 on Wikipedia" ;
;
