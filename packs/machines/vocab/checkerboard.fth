\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ checkerboard: the straddling checkerboard, the first stage of the VIC cipher and of many Cold War hand ciphers. It turns
\ text into digits of uneven length: the eight most common letters take one digit each and every other symbol two.
\ Written for Forge from the public description of the cipher (see the Wikipedia article "Straddling checkerboard").
\
\ THE BOARD: 28 symbols in reading order are laid out on a board of ten columns, 0 to 9, and three rows. The top row has
\ two blank columns (the `blanks` parameter) and holds the first eight symbols in the other eight columns, left to right.
\ The next two rows hold the other twenty symbols, ten each; their row labels are the two blank digits, in the order the
\ blanks are written. A top-row symbol is written as its column digit; any other as its row label then its column digit.
\ Because the two labels are never used as a one-digit code, the digits can be read back without separators.
\ The default board is the usual one: ETAONRIS on top with blanks 2 and 6, then BCDFGHJKLM and PQ/UVWXYZ. (with the
\ escape / in the third row and a full stop).
\
\ FORGE'S CONVENTIONS (the cipher has no single standard for them):
\  - Letters are read in either case and written in upper case. Bytes that are not on the board (and not digits) are dropped.
\  - Figures: the symbol / is the escape. A run of digits in the message is written as the escape code, then each digit
\    written twice, then the escape code again (a number at the very end may leave the closing escape out when
\    decrypting). Reading the digits back, a pair of equal digits is a figure and the escape code ends the run, so the
\    escape code must be two different digits (the / in a lower row, not under a label that is also its column).
\  - The optional numeric key (keynum) is added to the ciphertext digits, digit by digit, modulo 10 without carry, the key
\    repeating; decrypting subtracts it first. This is the second stage of the VIC cipher.
IN: checkerboard

0 VARIABLE _ck-i
false VARIABLE _ck-num
#[ ] VARIABLE _ck-B
#[ ] VARIABLE _ck-BL
#[ ] VARIABLE _ck-TC
#[ ] VARIABLE _ck-T
255 VARIABLE _ck-ESC
#[ ] VARIABLE _ck-CODE

\ ---- the board ----

\ The 28 symbols as upper-case bytes; they must be distinct and not digits.
: _ck-board ( s:str -- bytes )
  s upper str>bytes :> b
  b len 28 <> [ "board: it needs 28 distinct ASCII symbols (the first eight on the top row)" fail-range ] when
  b [ dec-digit? ] any? [ "board: a symbol may not be a digit, digits are what the board writes" fail-range ] when
  0 28 range [ b swap nth b swap machutil:count-of 1 > ] any?
  [ "board: a symbol is used twice" fail-range ] when
  b ;

\ The two blank column digits, as numbers.
: _ck-blanks ( s:str -- bytes )
  s util:digits? s len 2 = and not [ "blanks: write two digits, like 26" fail-range ] when
  s machutil:digit-values :> v
  v 0 nth v 1 nth = [ "blanks: the two digits must differ" fail-range ] when
  v ;

\ The eight columns that are not blank, left to right.
: _ck-columns ( bl:bytes -- bytes )
  0 10 range [ bl swap machutil:count-of 0 = ] filter list>bytes ;

\ The two bytes that write the symbol at board position p (0 to 7 the top row, then two rows of ten): its digit values,
\ the second 255 when the code has one digit only.
: _ck-code ( p:int cols:bytes bl:bytes -- bytes )
  {
    [ p 8 < ] [ { cols p nth 255 } list>bytes ]
    [ { bl p 8 - 10 div nth p 8 - 10 mod } list>bytes ]
  } cond ;

\ What a byte of the message is: its board position, 100 plus its value for a digit, 255 for a byte to drop.
: _ck-entry ( b:int pos:bytes -- int )
  {
    [ b dec-digit? ] [ b 52 + ]
    [ b util:letter? ] [ pos b 223 band nth ]
    [ pos b nth ]
  } cond ;

: _ck-setup ( board:str blanks:str -- )
  board _ck-board :> b
  blanks _ck-blanks :> bl
  bl _ck-columns :> cols
  b _ck-B!
  bl _ck-BL!
  0 10 range [ cols swap index-of dup 0 < [ drop 255 ] when ] map list>bytes _ck-TC!
  0 28 range [ cols bl _ck-code ] map #[ ] bjoin _ck-CODE!
  b util:square-positions :> pos
  0 256 range [ pos _ck-entry ] map list>bytes _ck-T!
  pos 47 nth _ck-ESC! ;

\ Digit k (0 or 1) of the code of the escape (/).
: _ck-edigit ( k:int -- int )
  _ck-CODE _ck-ESC 2 * k + nth ;

\ The escape (/) must be written with two different digits, so it can be told from a figure.
: _ck-check-escape ( -- )
  { [ _ck-ESC 255 = _ck-ESC 8 < or ] [ true ] [ 0 _ck-edigit 1 _ck-edigit = ] } cond
  [ "the escape / needs a place in a lower row of the board where its two digits differ" fail-range ] when ;

\ ---- encrypting ----

\ The digits of the symbol at board position p.
: _ck-emit-code ( p:int -- )
  _ck-CODE p 2 * nth 48 + emit
  _ck-CODE p 2 * 1 + nth :> d2
  d2 255 <> [ d2 48 + emit ] when ;

: _ck-escape ( -- )
  _ck-check-escape
  _ck-ESC _ck-emit-code ;

\ One message byte, as classified by _ck-entry: a symbol is written as its digits, a figure between two escapes.
: _ck-put ( v:int -- )
  v 100 >= [
    _ck-num not [ _ck-escape true _ck-num! ] when
    v 52 - dup emit emit
  ] [
    _ck-num [ _ck-escape false _ck-num! ] when
    v _ck-emit-code
  ] if ;

: _ck-encode ( data:bytes -- bytes )
  false _ck-num!
  [
    data _ck-T translate [ 255 <> ] filter [ _ck-put ] each
    _ck-num [ _ck-escape ] when
  ] collect-bytes ;

\ Add (sign 1) or subtract (sign -1) the digits of the key, repeating, to digit values.
: _ck-add ( ds:bytes keyd:bytes sign:int -- bytes )
  keyd len 0 = [ ds ] [ ds [ keyd len mod keyd swap nth sign * + 10 mod ] mapi ] if ;

: encrypt ( data:bytes board:str[28]="ETAONRISBCDFGHJKLMPQ/UVWXYZ." blanks:str[2,/[0-9]+/]="26" keynum:str[0..256,/[0-9]*/]="" -- bytes )
  "Straddling checkerboard: each symbol of the data becomes digits by a board of 28 symbols (the first eight on the top row, with two blank columns; the other twenty in two rows labelled by the blank digits). A top-row symbol is one digit and every other symbol two, so the digits need no separators. Letters are read in either case; bytes that are not on the board are dropped. Digits in the message are written between two escapes (the / symbol), each digit twice. A numeric key is added to the digits mod 10 without carry (the VIC cipher's second stage). A bad board or blanks is E_RANGE." doc
  "Classical ciphers" category
  board blanks _ck-setup
  data _ck-encode [ 48 - ] map keynum machutil:digit-values 1 _ck-add [ 48 + ] map ;

META: encrypt
  use-when "You have a message and want it as digits by a straddling checkerboard, the first stage of the VIC cipher, for a puzzle or a lesson on hand ciphers." ;
  param board "The 28 symbols of the board in reading order: eight for the top row, then ten for each of the two rows below. Default: ETAONRIS BCDFGHJKLM PQ/UVWXYZ. without the spaces." ;
  param blanks "Two different digits: the blank columns of the top row, which also label the other two rows in this order. Default 26." ;
  param keynum "Optional digits added to the ciphertext digits mod 10 without carry, repeating (the VIC cipher's second stage). Empty for none." ;
  inverse decrypt ;
  see-also fractionating:polybius-encrypt ;
  link "https://en.wikipedia.org/wiki/Straddling_checkerboard" "Straddling checkerboard on Wikipedia" ;
;

\ ---- decrypting ----

\ The board position and the number of digits of the symbol whose code starts at ds[i].
: _ck-read ( ds:bytes i:int -- int int )
  ds i nth :> d
  d _ck-BL 0 nth = d _ck-BL 1 nth = or [
    i 1 + ds len >= [ "checkerboard:decrypt: the digits end after a blank column digit, so a code is missing its second digit" fail-coerce ] when
    d _ck-BL 0 nth = [ 8 ] [ 18 ] if ds i 1 + nth + 2
  ] [
    _ck-TC d nth 1
  ] if ;

\ One symbol: a figure introducer starts number mode, any other symbol is written.
: _ck-symbol ( ds:bytes -- )
  ds _ck-i _ck-read :> n :> p
  _ck-i n + _ck-i!
  _ck-B p nth :> sym
  sym 47 = [ _ck-check-escape true _ck-num! ] [ sym emit ] if ;

\ Inside number mode: the escape code ends it, a doubled digit is a figure, anything else is E_COERCE.
: _ck-figure ( ds:bytes -- )
  _ck-i 1 + ds len < :> pair
  {
    [ pair ds _ck-i nth 0 _ck-edigit = and ds _ck-i 1 + nth 1 _ck-edigit = and ]
    [ _ck-i 2 + _ck-i! false _ck-num! ]
    [ pair ds _ck-i nth ds _ck-i 1 + nth = and ]
    [ ds _ck-i nth 48 + emit _ck-i 2 + _ck-i! ]
    [ "checkerboard:decrypt: in a figure run each digit must be written twice, ended by the escape code" fail-coerce ]
  } cond ;

: _ck-decode ( ds:bytes -- bytes )
  0 _ck-i! false _ck-num!
  [ [ _ck-i ds len < ] [ _ck-num [ ds _ck-figure ] [ ds _ck-symbol ] if ] while ] collect-bytes ;

: decrypt ( data:bytes board:str[28]="ETAONRISBCDFGHJKLMPQ/UVWXYZ." blanks:str[2,/[0-9]+/]="26" keynum:str[0..256,/[0-9]*/]="" -- bytes )
  "Undo the straddling checkerboard with the same board, blanks and numeric key: the key is subtracted from the digits mod 10, then the digits are read as one-digit top-row codes and two-digit codes that start with a blank digit; figures between escapes are written back as digits. Bytes that are not digits (spaces, group breaks) are ignored. A blank digit with no digit after it, or a damaged figure run, is E_COERCE." doc
  "Classical ciphers" category
  board blanks _ck-setup
  data [ dec-digit? ] filter [ 48 - ] map keynum machutil:digit-values -1 _ck-add _ck-decode ;

META: decrypt
  use-when "You have digits made by a straddling checkerboard, with the board and blanks used, and want the text back, as in a VIC cipher exercise or a puzzle." ;
  expects "checkerboard digits" ;
  param board "The board used to encrypt: 28 symbols in reading order." ;
  param blanks "The two blank digits used to encrypt. Default 26." ;
  param keynum "The numeric key used to encrypt (subtracted first); empty for none." ;
  inverse encrypt ;
  see-also fractionating:polybius-decrypt ;
  link "https://en.wikipedia.org/wiki/Straddling_checkerboard" "Straddling checkerboard on Wikipedia" ;
;
