\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ iban: the International Bank Account Number (ISO 13616), written in FL on the core words; no primitives. Three words:
\ whether an IBAN is valid (its country, its length and the MOD 97-10 check of ISO 7064, which this vocabulary takes from
\ the iso7064 vocabulary), the two check digits of an account, and the print form in groups of four.
\
\ The lengths of the table below are the total IBAN lengths of the SWIFT IBAN Registry, release 99 (December 2024), the
\ registry of ISO 13616 that SWIFT maintains as the registration authority; the table is read from the Registry's
\ published list of countries and lengths. A country the registry has no entry for is not valid.
IN: iban

\ The country code and the total length of its IBANs, as CCnn items separated by spaces.
MEMO: _lengths ( -- record )
  "AD24 AE23 AL28 AT20 AZ28 BA20 BE16 BG22 BH22 BI27 BR29 BY28 CH21 CR22 CY28 CZ24 DE22 DJ27 DK18 DO28 EE20 EG29 ES24 FI18 FK18 FO18 FR27 GB22 GE22 GI23 GL18 GR27 GT28 HN28 HR21 HU28 IE22 IL23 IQ23 IS26 IT27 JO30 KW30 KZ20 LB28 LC32 LI21 LT20 LU20 LV21 LY25 MC27 MD24 ME22 MK19 MN20 MR27 MT31 MU30 NI28 NL18 NO15 OM23 PK24 PL28 PS29 PT25 QA29 RO24 RS22 RU33 SA24 SC31 SD18 SE24 SI19 SK24 SM27 SO23 ST25 SV28 TL23 TN24 TR26 UA29 VA22 VG24 XK20 YE30"
  " " split [
    :> item
    [ item 0 2 slice emit item 2 4 slice str>int emit ] collect
  ] map >record ;

\ The text without spaces and hyphens, which are allowed as separators, in upper case. A character that is not a letter
\ or a digit is E_COERCE.
: _clean ( text:str -- str )
  text upper strip-space "-" split "" join :> t
  t str>codes [ dup dec-digit? swap 65 90 between? or not ] any?
  [ "an IBAN has only letters, digits, spaces and hyphens" fail-coerce ] when
  t ;

\ The text as the digits the MOD 97-10 check works on: a digit stays, a letter becomes 10 (A) to 35 (Z).
: _numeric ( text:str -- str )
  text str>codes [ dup dec-digit? [ cp>str ] [ 55 - int>str ] if ] map "" join ;

\ True when the text begins with two letters, which are a country code the registry has.
: _known? ( text:str -- bool )
  text len 2 >=
  [ text 0 2 slice str>codes [ 65 90 between? ] all? text 0 2 slice _lengths swap has-key? and ]
  [ false ]
  if ;

: validate ( iban:str -- bool )
  "True when the IBAN is valid: it begins with a country code of the IBAN registry, then two check digits, has the length the registry gives for the country, and passes the MOD 97-10 test. Spaces and hyphens in the input are ignored and it is read in upper case. A character that is not a letter or a digit is an error. The empty input, an unknown country and a wrong length are not valid (false). Valid means well formed: it does not show that the account exists, and the account number inside is not checked against the national rules." doc
  "Hashing" category
  iban _clean :> text
  {
    [ text len 4 < ] [ false ]
    [ text _known? not ] [ false ]
    [ text 2 4 slice str>codes [ dec-digit? ] all? not ] [ false ]
    [ text len _lengths text 0 2 slice get <> ] [ false ]
    [ text 4 text len slice text 0 4 slice cat _numeric "mod-97-10" iso7064:validate ]
  } cond ;

META: validate
  use-when "You have an IBAN, with or without spaces, and want to see whether its country, length and check digits are right." ;
  see-also iban:check-digits iban:format iso7064:validate ;
  link "https://en.wikipedia.org/wiki/International_Bank_Account_Number" "IBAN on Wikipedia" ;
  link "https://www.swift.com/standards/data-standards/iban-international-bank-account-number" "SWIFT IBAN Registry" ;
;

: check-digits ( account:str -- str )
  "The two check digits of an IBAN, from the country code and the national account number (the BBAN) without the check digits: GB then the 18 characters of the BBAN gives the digits that go after GB. They are 02 to 98 (the MOD 97-10 check of ISO 7064 with 98 minus the remainder). The text must be two letters of a country code of the IBAN registry and exactly as many characters as the registry gives for the country, less the two check digits (a different length is an error). Spaces and hyphens in the input are ignored and it is read in upper case. A character that is not a letter or a digit is an error. The empty input gives the empty text." doc
  "Hashing" category
  account _clean :> text
  text len 0 = [ "" exit ] when
  text _known? not [ "the text must begin with a country code of the IBAN registry" fail-range ] when
  text len 2 + _lengths text 0 2 slice get <>
  [ "the country code and the account number must have the length of an IBAN less the two check digits" fail-range ] when
  text 2 text len slice text 0 2 slice cat _numeric "mod-97-10" iso7064:check-digit ;

META: check-digits
  use-when "You are making an IBAN and have the country code and the national account number, and need the two check digits to put after the country." ;
  see-also iban:validate iban:format iso7064:check-digit ;
  link "https://en.wikipedia.org/wiki/International_Bank_Account_Number#Generating_IBAN_check_digits" "Generating IBAN check digits" ;
;

: format ( iban:str -- str )
  "The print form of an IBAN: upper case, in groups of four characters separated by single spaces, the last group shorter if need be. Spaces and hyphens in the input are ignored. A character that is not a letter or a digit is an error. The IBAN is not checked: use validate for that. The empty input gives the empty text." doc
  "Hashing" category
  iban _clean :> text
  0 text len 4 ceil-div range [ 4 * :> a text a a 4 + text len min slice ] map " " join ;

META: format
  use-when "You have an IBAN written in one piece, with hyphens or ragged spaces, and want the form printed on paper, in groups of four." ;
  see-also iban:validate iban:check-digits ;
  link "https://en.wikipedia.org/wiki/International_Bank_Account_Number#Structure" "IBAN structure" ;
;
