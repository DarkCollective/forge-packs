\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ bubblebabble: the Bubble Babble binary data encoding of Antti Huima (2000), as used by SSH's fingerprint display
\ (ssh-keygen -B). The text begins and ends with x. Two bytes become the five letters vowel consonant vowel consonant
\ consonant (a hyphen follows the fourth), a last odd byte the three letters vowel consonant vowel, and a last group
\ of vowel x vowel closes an even length. A checksum seed (starting at 1, and updated by every pair of bytes) shifts
\ the vowels, so a wrong word is found on decoding. Written in FL on the core words; no primitives. Errors are raised
\ with fail-coerce.
IN: bubblebabble

: _vowels ( -- str ) "aeiouy" ;

: _consonants ( -- str ) "bcdfghklmnprstvzx" ;

\ ---- encode ----

\ The next seed after the bytes a and b.
: _seed ( seed:int a:int b:int -- int )
  seed 5 * a 7 * + b + 36 mod ;

\ The three letters of the byte a, as vowel consonant vowel, for the seed.
: _three ( seed:int a:int -- str )
  _vowels a 6 shr 3 band seed + 6 mod nth _consonants a 2 shr 15 band nth cat
  _vowels a 3 band seed 6 div + 6 mod nth cat ;

\ Emit the last group for the seed: three letters of the last byte when the length is odd, otherwise vowel x vowel.
: _tail ( data:bytes seed:int -- )
  data len 2 mod 1 =
  [ seed data data len 1 - nth _three emit-all ]
  [ _vowels seed 6 mod nth emit-all _consonants 16 nth emit-all _vowels seed 6 div nth emit-all ] if ;

\ Emit the group of the bytes at 2 i and 2 i + 1 of the data and return the next seed.
: _round ( seed:int data:bytes i:int -- int )
  data i 2 * nth :> a
  data i 2 * 1 + nth :> b
  seed a _three emit-all
  _consonants b 4 shr nth emit-all "-" emit-all _consonants b 15 band nth emit-all
  seed a b _seed ;

: encode ( data:bytes -- str )
  "Encode bytes as Bubble Babble text (Antti Huima, 2000): x, then groups of five letters (vowel consonant vowel consonant, a hyphen, consonant) for every two bytes, a group of three letters for a last odd byte or the closing vowel, x, vowel for an even length, and x. The empty input gives xexax." doc
  "Encodings" category
  [ "x" emit-all 0 data len 2 div range 1 [ data swap _round ] reduce data swap _tail "x" emit-all ] collect-str ;

META: encode
  use-when "You need a short, pronounceable fingerprint to read aloud or compare by eye, as ssh-keygen -B writes for a key." ;
  inverse decode ;
  see-also bubblebabble:decode ;
  link "https://web.mit.edu/kenta/www/one/bubblebabble/spec/jrtrjwzi/draft-huima-01.txt" "The Bubble Babble specification (Antti Huima)" ;
  link "https://en.wikipedia.org/wiki/Bubble_Babble" "Bubble Babble on Wikipedia" ;
  checks output charset "a-z-" ;
;

\ ---- decode ----

\ The decode tables: entry b is the value of the letter with the code b in the alphabet, 255 for any other code. Built once.
MEMO: _vtable ( -- bytes ) _vowels 255 255 util:decode-table ;

MEMO: _ctable ( -- bytes ) _consonants 255 255 util:decode-table ;

\ The value of the letter at position j of the text (as bytes) in the table, or E_COERCE.
: _letter ( s:bytes j:int table:bytes -- int )
  table s j nth nth dup 255 = [ "a letter is not in the Bubble Babble alphabets for its place" fail-coerce ] when ;

\ The byte of three letters at p of s (vowel consonant vowel), E_COERCE when it is not a byte.
: _byte3 ( seed:int s:bytes p:int -- int )
  s p _vtable _letter seed 6 mod - 6 + 6 mod :> high
  s p 1 + _ctable _letter :> mid
  s p 2 + _vtable _letter seed 6 div - 6 + 6 mod :> low
  high 3 > low 3 > or mid 15 > or
  [ "the letters do not stand for a byte: the checksum is wrong" fail-coerce ] when
  high 6 shl mid 2 shl bor low bor ;

\ The byte of two consonants at p of s.
: _byte2 ( s:bytes p:int -- int )
  s p _ctable _letter :> high
  s p 1 + _ctable _letter :> low
  high 15 > low 15 > or [ "the letters do not stand for a byte" fail-coerce ] when
  high 4 shl low bor ;

\ Emit the two bytes of the group k of s (five letters each) and return the next seed.
: _group ( seed:int s:bytes k:int -- int )
  k 5 * :> p
  seed s p _byte3 :> a
  s p 3 + _byte2 :> b
  a emit b emit
  seed a b _seed ;

\ The text after the last full group: three letters, closing an odd length with a byte or an even length with x.
: _close ( seed:int s:bytes p:int -- )
  s p 1 + _ctable _letter 16 =
  [
    s p _vtable _letter seed 6 mod <> s p 2 + _vtable _letter seed 6 div <> or
    [ "the checksum is wrong" fail-coerce ] when
  ] [ seed s p _byte3 emit ] if ;

\ True when t starts and ends with x and has room for the closing group.
: _framed? ( t:str -- bool )
  {
    [ t len 5 < ] [ false ]
    [ t 0 nth "x" <> ] [ false ]
    [ t t len 1 - nth "x" = ]
  } cond ;

: decode ( text:str -- bytes )
  "Decode Bubble Babble text to bytes. The text starts and ends with x; the hyphens are optional and the case does not matter. The checksum is verified: a letter that is wrong, a missing group, a group out of its order, or a text that is too short or too long, is an error (E_COERCE). xexax gives no bytes." doc
  "Encodings" category
  text lower :> t
  t _framed? not
  [ "a Bubble Babble text starts and ends with x" fail-coerce ] when
  t 1 t len 1 - slice "-" split "" join str>bytes :> s
  s len 5 mod 3 <> [ "the text is not a whole number of Bubble Babble groups" fail-coerce ] when
  [
    0 s len 3 - 5 div range 1 [ s swap _group ] reduce s s len 3 - _close
  ] collect-bytes ;

META: decode
  use-when "You have Bubble Babble text, such as an SSH fingerprint from ssh-keygen -B, and want its bytes, with the checksum verified." ;
  inverse encode ;
  see-also bubblebabble:encode ;
  link "https://web.mit.edu/kenta/www/one/bubblebabble/spec/jrtrjwzi/draft-huima-01.txt" "The Bubble Babble specification (Antti Huima)" ;
  checks input charset "a-zA-Z-" ;
  expects "Bubble Babble text, such as xesef-disof-gytuf-katof-movif-baxux" ;
;
