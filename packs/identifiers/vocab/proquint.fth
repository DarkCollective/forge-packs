\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ proquint: proquints, Daniel S. Wilkins' "A Proposal for Proquints: Identifiers that are Readable, Spellable, and
\ Pronounceable" (arXiv:0901.4016, 2009). Each 16 bits of data become one word of five letters: consonant, vowel,
\ consonant, vowel, consonant, taking 4, 2, 4, 2 and 4 bits from the most significant bit down. The consonants are
\ bdfghjklmnprstvz and the vowels aiou. The words are joined by hyphens, as in lusab-babad for the address 127.0.0.1.
\ Written in FL on the core words; no primitives. Errors are raised with fail-coerce and fail-range.
IN: proquint

: _consonants ( -- str ) "bdfghjklmnprstvz" ;

: _vowels ( -- str ) "aiou" ;

\ ---- encode ----

\ The word of the 16 bits w.
: _word ( w:int -- str )
  _consonants w 12 shr nth _vowels w 10 shr 3 band nth cat
  _consonants w 6 shr 15 band nth cat _vowels w 4 shr 3 band nth cat
  _consonants w 15 band nth cat ;

\ The word of the two bytes of data at 2 i.
: _data-word ( data:bytes i:int -- str )
  data i 2 * nth 8 shl data i 2 * 1 + nth bor _word ;

: encode ( data:bytes -- str )
  "Encode bytes as proquints: every two bytes (a 16-bit number, most significant byte first) become a word of five letters, consonant vowel consonant vowel consonant, and the words are joined by hyphens. The input must have an even number of bytes (E_RANGE otherwise). The empty input gives the empty text." doc
  "Encodings" category
  data len 2 mod 0 <> [ "proquints encode two bytes at a time: the data must have an even number of bytes" fail-range ] when
  0 data len 2 div range [ data swap _data-word ] map "-" join ;

META: encode
  use-when "You need a pronounceable name for a 16, 32 or 64-bit number, an IPv4 address or a short key, to say aloud or type." ;
  inverse decode ;
  see-also proquint:decode ;
  link "https://arxiv.org/abs/0901.4016" "A Proposal for Proquints (arXiv:0901.4016)" ;
  link "https://github.com/dsw/proquint" "Reference implementations on GitHub" ;
  checks output charset "a-z-" ;
;

\ ---- decode ----

\ The decode tables: entry b is the value of the letter with the code b, 255 for any other code. Built once.
MEMO: _ctable ( -- bytes ) _consonants 255 255 util:decode-table ;

MEMO: _vtable ( -- bytes ) _vowels 255 255 util:decode-table ;

\ The value of the letter with the code c in the table; a letter that is not in the alphabet is E_COERCE.
: _digit ( table:bytes c:int -- int )
  table c nth dup 255 = [ "a letter is not a proquint letter for its place" fail-coerce ] when ;

\ The 16 bits of the word of five letters at p of v, the letters as bytes.
: _bits ( v:bytes p:int -- int )
  _ctable v p nth _digit 12 shl
  _vtable v p 1 + nth _digit 10 shl bor
  _ctable v p 2 + nth _digit 6 shl bor
  _vtable v p 3 + nth _digit 4 shl bor
  _ctable v p 4 + nth _digit bor ;

\ Emit the two bytes of the word i of the letters.
: _emit-word ( letters:bytes i:int -- )
  letters i 5 * _bits :> w
  w 8 shr emit w 255 band emit ;

: decode ( text:str -- bytes )
  "Decode proquints to bytes: two bytes for every word of five letters. The words are separated by hyphens, which are optional, and the case does not matter. A word that is not consonant vowel consonant vowel consonant, or a letter outside the proquint alphabets, is an error (E_COERCE). The empty text gives no bytes." doc
  "Encodings" category
  text lower "-" split "" join str>bytes :> letters
  letters len 5 mod 0 <> [ "a proquint is made of words of five letters" fail-coerce ] when
  [ 0 letters len 5 div range [ letters swap _emit-word ] each ] collect-bytes ;

META: decode
  use-when "You have proquints, such as lusab-babad, and want the bytes or the number they stand for." ;
  inverse encode ;
  see-also proquint:encode ;
  link "https://arxiv.org/abs/0901.4016" "A Proposal for Proquints (arXiv:0901.4016)" ;
  checks input charset "a-zA-Z-" ;
  expects "proquints, such as lusab-babad" ;
;
