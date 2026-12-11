\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ multitap: letters typed on a telephone keypad, the multi-tap way. The letters are on the keys 2 to 9 with
\ the letter assignment of ITU-T E.161 (the arrangement of digits, letters and symbols on telephones):
\ 2 ABC, 3 DEF, 4 GHI, 5 JKL, 6 MNO, 7 PQRS, 8 TUV, 9 WXYZ. A letter is its key pressed as many times as its
\ place on the key (A is 2, B is 22, C is 222, S is 7777), and a space is 0. The symbols are separated by
\ a separator, so that two letters on one key stay apart. The key 1 has no letters and is not used.
\ Written for Forge from ITU-T E.161 and from the public description of multi-tap entry (Wikipedia,
\ "Multi-tap"); no table of any other tool was used.
\
\ Encoding drops every byte that is neither a letter nor a space; letters are written in upper case.
\ Decoding reads runs of one digit as one symbol and accepts any of the separators, so the separator
\ need not be the one used to encode. The T9 op writes one digit per letter (the key only): it is not
\ reversible, because the press count is lost.
IN: multitap

\ The key digit (as ASCII) of each of the 26 letters, A first.
MEMO: _mt-keys ( -- bytes )
  "22233344455566677778889999" str>bytes ;

\ The number of presses of each letter on its key: 1 for the first letter of a key, and so on.
MEMO: _mt-presses ( -- bytes )
  { 1 2 3  1 2 3  1 2 3  1 2 3  1 2 3  1 2 3 4  1 2 3  1 2 3 4 } list>bytes ;

\ The key digit (ASCII) of the letter with index i (0 to 25).
: _mt-key ( i:int -- int )
  _mt-keys i nth ;

\ n copies of the key digit d (ASCII), as bytes.
: _mt-rep ( d:int n:int -- bytes )
  0 n range [ drop d ] map list>bytes ;

\ The presses of the letter with index i (0 to 25).
: _mt-letter-seq ( i:int -- bytes )
  i _mt-key _mt-presses i nth _mt-rep ;

\ The presses of a byte: a space is one 0, a letter (either case) its key pressed as many times as its place.
: _mt-seq ( c:int -- bytes )
  c 32 = [ { 48 } list>bytes ] [ c 223 band 65 - _mt-letter-seq ] if ;

\ The T9 digit of a byte: a space is 0, a letter its key digit, once.
: _t9-seq ( c:int -- bytes )
  c 32 = [ { 48 } list>bytes ] [ c 223 band 65 - _mt-key 1 _mt-rep ] if ;

\ The bytes that are kept by encoding: spaces and letters.
: _mt-keep ( c:int -- bool )
  c 32 = c util:letter? or ;

\ The bytes of the separator chosen.
: _mt-sep ( choice:str -- bytes )
  choice { "space" [ " " ] "comma" [ "," ] "newline" [ "\n" ] "slash" [ "/" ] } case str>bytes ;

\ The letter (65 to 90) for a run of n presses of the key digit d (ASCII). Too many presses for the key,
\ and the digit 1, are E_COERCE.
: _mt-letter ( d:int n:int -- int )
  _mt-keys [ d = ] find :> k0
  k0 n + 1 - :> i
  i 26 < not [ "multitap: more presses than the letters of that key" fail-coerce ] when
  _mt-keys i nth d = not [ "multitap: more presses than the letters of that key" fail-coerce ] when
  i 65 + ;

\ The byte of a run of n presses of the digit d: 0 is a space (one press), 1 is not a key, 2 to 9 a letter.
: _mt-code ( d:int n:int -- int )
  {
    [ d 48 = ] [ n 1 = [ 32 ] [ "multitap: a 0 is one space, not a run" fail-coerce ] if ]
    [ d 49 = ] [ "multitap: the key 1 has no letters" fail-coerce ]
    [ d n _mt-letter ]
  } cond ;

\ The byte of one token: a run of the same digit.
: _mt-token ( t:str -- int )
  t str>bytes :> b
  b 0 nth b len _mt-code ;

\ ---------------------------------------------------------------------------------------------
\ The ops
\ ---------------------------------------------------------------------------------------------

: encode ( data:bytes separator:choice{space|comma|newline|slash}=space -- bytes )
  "Multi-tap: each letter A to Z (either case) is written as its telephone key pressed as many times as its place on the key (E.161: 2 ABC, 3 DEF, 4 GHI, 5 JKL, 6 MNO, 7 PQRS, 8 TUV, 9 WXYZ; so H is 44, I is 444, S is 7777), and a space is 0. The symbols are separated by the separator (a space by default). Other bytes are dropped." doc
  "Encodings" category
  data [ _mt-keep ] filter bytes>list [ _mt-seq ] map separator _mt-sep bjoin ;

META: encode
  use-when "You want a message written as a telephone keypad would type it, with multi-tap digits, for a puzzle or a lesson about phones." ;
  param separator "The text between the symbols: space (the default), comma, newline or slash. It must be there, or two letters on one key run together." ;
  inverse decode ;
  see-also multitap:t9 ;
  link "https://en.wikipedia.org/wiki/Multi-tap" "Multi-tap on Wikipedia" ;
  link "https://en.wikipedia.org/wiki/E.161" "ITU-T E.161 on Wikipedia" ;
;

: decode ( data:bytes -- bytes )
  "Undo multi-tap: each run of one digit is a letter (its key pressed as many times as its place on the key) or, for 0, a space. Symbols are separated by a space, comma, newline or slash, and a change of digit also ends a symbol. Letters are upper case. A digit 1, a run longer than its key has letters, a 00, or any other character is E_COERCE." doc
  "Encodings" category
  data bytes>str :> text
  text "^[0-9\\s,/]*$" "" regex:test not [ "multitap: only digits, spaces, commas and slashes are read" fail-coerce ] when
  text "(\\d)\\1*" "" util:match-texts [ _mt-token ] map list>bytes ;

META: decode
  use-when "You have a message typed with multi-tap digits on a telephone keypad and want the letters back, for a puzzle or a lesson." ;
  inverse encode ;
  link "https://en.wikipedia.org/wiki/Multi-tap" "Multi-tap on Wikipedia" ;
;

: t9 ( data:bytes separator:choice{space|comma|newline|slash}=space -- bytes )
  "T9 style: each letter is written as its key digit once (2 for A, B or C, 4 for G, H or I, and so on), and a space is 0. This is lossy: the press count is lost, so the text cannot be read back exactly (HI and GI are both 44). Symbols are separated by the separator. Other bytes are dropped." doc
  "Encodings" category
  data [ _mt-keep ] filter bytes>list [ _t9-seq ] map separator _mt-sep bjoin ;

META: t9
  use-when "You want the digit pattern of a word as a predictive keypad sees it, for a puzzle. It cannot be decoded: several words share each pattern." ;
  param separator "The text between the symbols: space (the default), comma, newline or slash." ;
  see-also multitap:encode ;
  link "https://en.wikipedia.org/wiki/T9_(predictive_text)" "T9 on Wikipedia" ;
;
