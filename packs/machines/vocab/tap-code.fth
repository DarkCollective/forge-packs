\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ tap-code: the prisoners' tap code. The letters sit in a 5 by 5 square with K written as C, and each
\ letter is its row and its column, 1 to 5 each. It is written as taps (a row of dots, a space and a
\ column of dots) or as two digits. Decoding reads both forms. Written for Forge from the public
\ description of the code (Wikipedia, "Tap code"); the square is the one given there:
\
\        1 2 3 4 5
\      1 A B C D E
\      2 F G H I J
\      3 L M N O P
\      4 Q R S T U
\      5 V W X Y Z
\
\ Only ASCII letters take part in encoding: other bytes are dropped, and letters are upper case with K
\ written as C. Decoding never gives K. Decoding is strict: a text that is not a row of taps or a row of
\ digit pairs is E_COERCE.
IN: tap-code

\ The 25 letters of the square in reading order, without K.
MEMO: _tc-grid ( -- bytes )
  "ABCDEFGHIJLMNOPQRSTUVWXYZ" str>bytes ;

\ A letter code in upper case, with K written as C.
: _tc-upper ( c:int -- int )
  c 223 band dup 75 = [ drop 67 ] when ;

\ The text of a run of n dots (1 to 5).
: _tc-dots ( n:int -- str )
  { "." ".." "..." "...." "....." } n 1 - nth ;

\ The taps of the position p (0 to 24): its row dots, a space, its column dots.
: _tc-dots-pair ( p:int -- str )
  p 5 div 1 + _tc-dots " " cat p 5 mod 1 + _tc-dots cat ;

\ The digits of the position p (0 to 24): its row and column, 1 to 5 each.
: _tc-digits-pair ( p:int -- str )
  p 5 div 1 + int>str p 5 mod 1 + int>str cat ;

: _tc-taps ( p:int style:str -- str )
  style "dots" = [ p _tc-dots-pair ] [ p _tc-digits-pair ] if ;

\ The text written between two letters.
: _tc-sep ( choice:str -- str )
  choice { "comma" [ ", " ] "newline" [ "\n" ] "space" [ " " ] [ "" ] } case ;

\ ---- decoding ----

\ The position 0 to 24 of a row of dots such as ". ....." (row 1, column 5, which is E).
: _tc-dots-index ( s:str -- int )
  s " " split :> parts
  parts 0 nth len 1 - 5 * parts 1 nth len 1 - + ;

\ The position 0 to 24 of a pair of digits such as "15".
: _tc-digit-index ( s:str -- int )
  s str>bytes :> b
  b 0 nth 48 - 5 * b 1 nth 48 - + 6 - ;

: _tc-dots-positions ( text:str -- list )
  text "^\\s*\\.{1,5} \\.{1,5}(\\s*[,\\n]\\s*\\.{1,5} \\.{1,5})*\\s*$" "" regex:test not
  [ "tap-code: not taps of the code (a row of 1 to 5 dots, a space, a column of 1 to 5 dots, letters separated by a comma or a line feed)" fail-coerce ] when
  text "\\.{1,5} \\.{1,5}" "" util:match-texts [ _tc-dots-index ] map ;

: _tc-digit-positions ( text:str -- list )
  text "[\\s,]+" "" "" regex:replace :> d
  d "^([1-5]{2})*$" "" regex:test not
  [ "tap-code: not digit pairs of 1 to 5 (a row and a column each)" fail-coerce ] when
  d "[1-5]{2}" "" util:match-texts [ _tc-digit-index ] map ;

: _tc-positions ( text:str -- list )
  text "\\." "" regex:test [ text _tc-dots-positions ] [ text _tc-digit-positions ] if ;

\ ---------------------------------------------------------------------------------------------
\ The ops
\ ---------------------------------------------------------------------------------------------

: encode ( data:bytes style:choice{dots|digits}=dots separator:choice{comma|newline|space|none}=comma -- bytes )
  "Tap code (the prisoners' tap code): each letter A to Z, with K written as C, becomes its row and its column, 1 to 5 each. The dots style writes a row of dots, a space and a column of dots, as . ..... for E; the digits style writes the two digits, as 15 for E. Letters are separated by the separator: comma (a comma and a space, the default), newline, space or none. Dots need a comma or a newline between letters, so space and none are E_RANGE with the dots style. Other bytes are dropped; letters are written in upper case." doc
  "Classical ciphers" category
  style "dots" = [ separator "space" = separator "none" = or [ "tap-code: dots need a comma or a newline between letters" fail-range ] when ] when
  data [ util:letter? ] filter [ _tc-upper ] map _tc-grid util:square-positions translate bytes>list
  [ style _tc-taps ] map
  separator _tc-sep join str>bytes ;

META: encode
  use-when "You have a message and want it written in the prisoners' tap code, as taps for knocking on a wall or as digit pairs, for a puzzle or a lesson." ;
  param style "dots: a row of dots, a space and a column of dots per letter. digits: the row and the column as two digits 1 to 5." ;
  param separator "The text between letters: comma (a comma and a space, the default), newline, space (digits only) or none (digits only)." ;
  inverse decode ;
  see-also fractionating:polybius-encrypt ;
  link "https://en.wikipedia.org/wiki/Tap_code" "Tap code on Wikipedia" ;
;

: decode ( data:bytes -- bytes )
  "Undo the tap code: each letter is read from its row and its column, given either as taps (a row of dots, a space and a column of dots, letters separated by a comma or a line feed) or as two digits from 1 to 5 (separators such as spaces and commas are optional). Both forms are accepted, but not mixed in one text. Letters are written in upper case; K is never written, as the square has C in its place. A text that is neither is E_COERCE." doc
  "Classical ciphers" category
  data bytes>str _tc-positions [ _tc-grid swap nth ] map list>bytes ;

META: decode
  use-when "You have knocks or digit pairs from a tap code, with its square as the prisoners used it, and want the letters back, for a puzzle or a lesson." ;
  inverse encode ;
  see-also fractionating:polybius-decrypt ;
  link "https://en.wikipedia.org/wiki/Tap_code" "Tap code on Wikipedia" ;
;
