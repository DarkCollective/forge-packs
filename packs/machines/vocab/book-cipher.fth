\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ book-cipher: a book cipher, in which the key is a text (a page of a book, say) known to both sides and each unit of the
\ message is replaced by the position of the same unit in that text. The key text is a parameter, so any edition can be used.
\
\ UNITS. The unit is a word or a letter.
\  - Words: the text is split at white space. Each piece is reduced to its ASCII letters and digits, in upper case, so
\    punctuation and case do not matter ("Hello," is HELLO); a piece with nothing left is not a word and is not counted.
\  - Letters: the ASCII letters of the text, in upper case; everything else is ignored.
\ POSITIONS. Two formats:
\  - numbers: the number of the unit counted from 1 through the whole text ("17" is the 17th word).
\  - lines: line.item, both counted from 1: the line of the text (lines end at a line feed) and the unit's place on that line,
\    like page-less line and word references ("3.5" is the 5th word of the 3rd line).
\ WHEN A UNIT OCCURS MORE THAN ONCE in the text, occurrence picks one: first always takes the first occurrence, cycle takes
\ the occurrences in turn, a round robin that starts again after the last. Both are deterministic: the same input always gives
\ the same output, and there is no random choice. Encrypted text is the list of positions joined by the separator. A unit that
\ is not in the text is E_RANGE. Decrypting gives the units in upper case: the words joined by a space, or the letters joined.
IN: book-cipher

\ ---- the text ----

\ util-candidate: split-white ( s:str -- list ): the pieces of s between ASCII white space, empty ones dropped.
: _bc-tokens ( s:str -- list )
  s str>codes [ dup space? [ drop 32 ] when ] map codes>str " " split [ len 0 > ] filter ;

\ A word as upper-case ASCII letters and digits.
: _bc-norm ( t:str -- str )
  t str>bytes [ dup util:letter? swap dec-digit? or ] filter [ dup 96 > [ 223 band ] when ] map bytes>str ;

\ Words of s, normalised; letters of s, each as a one-character string in upper case.
: _bc-units-of ( s:str unit:str -- list )
  unit "letters" =
  [ s str>bytes [ util:letter? ] filter bytes>list [ 223 band 1 int>be-bytes bytes>str ] map ]
  [ s _bc-tokens [ _bc-norm ] map [ len 0 > ] filter ] if ;

\ The units of each line of the key text, as a list of lists.
: _bc-book ( text:str unit:str -- list )
  text str>codes [ dup 13 = [ drop 32 ] when ] map codes>str "\n" split [ unit _bc-units-of ] map ;

\ The index of the first unit of each line, given the number of units on each.
: _bc-starts ( counts:list -- list )
  [ counts 0 [ over emit + ] reduce drop ] collect ;

\ ---- encrypting ----

\ The key units are sorted once (stably, so the positions of equal units stay in order): sorted holds the positions 0 up in
\ that order and sks the units themselves. The positions of a unit are then a run of sorted, found by two binary searches.
0 VARIABLE _bc-lo
0 VARIABLE _bc-hi

\ The first place in the sorted units sks whose unit is above u (strict) or not below it (not strict).
: _bc-bound ( sks:list u:str strict:bool -- int )
  0 _bc-lo!
  sks len _bc-hi!
  [ _bc-lo _bc-hi < ] [
    _bc-lo _bc-hi + 2 div :> mid
    sks mid nth :> k
    strict [ k u <= ] [ k u < ] if [ mid 1 + _bc-lo! ] [ mid _bc-hi! ] if
  ] while
  _bc-lo ;

\ The positions in the key units (0 up) of the unit u.
: _bc-where ( sorted:list sks:list u:str -- list )
  sorted sks u false _bc-bound sks u true _bc-bound slice ;

\ The position of the next occurrence of u, emitted. acc holds, for each unit seen, { how many times so far, its positions }.
: _bc-step ( acc:record u:str sorted:list sks:list cyc:bool -- record )
  acc u has-key? [ acc u get ] [ { 0 sorted sks u _bc-where } ] if :> st
  st 1 nth :> where
  st 0 nth :> c
  where len 0 = [ "'" u cat "' is not in the key text" cat fail-range ] when
  cyc [ c where len mod ] [ 0 ] if where swap nth emit
  acc u { c 1 + where } put ;

: _bc-positions ( units:list keys:list cyc:bool -- list )
  0 keys len range [ keys swap nth ] sort-by :> sorted
  sorted [ keys swap nth ] map :> sks
  [ units { } >record [ :> u :> acc acc u sorted sks cyc _bc-step ] reduce drop ] collect ;

\ The text of the position idx (0 up): its number, or line.item.
: _bc-format ( idx:int starts:list lines:bool -- str )
  lines [
    starts [ idx > ] find :> f
    f 0 < [ starts len 1 - ] [ f 1 - ] if :> li
    li 1 + int>str "." cat idx starts li nth - 1 + int>str cat
  ] [ idx 1 + int>str ] if ;

: encrypt ( data:bytes text:str[1..65536] unit:choice{words|letters}="words" format:choice{numbers|lines}="numbers" occurrence:choice{cycle|first}="cycle" separator:choice<util:delimiter>="space" -- bytes )
  "Book cipher: each word (or letter) of the data is replaced by its position in the key text. A word is reduced to its ASCII letters and digits in upper case, so case and punctuation do not matter. The position is a number counted from 1 through the text (numbers) or line.item (lines). When a unit occurs several times in the text, occurrence picks the first one always (first) or goes round them in turn (cycle). The positions are joined by the separator. A unit that is not in the text is E_RANGE." doc
  "Classical ciphers" category
  text unit _bc-book :> book
  book util:list-flatten :> keys
  book [ len ] map _bc-starts :> starts
  data bytes>str unit _bc-units-of keys occurrence "cycle" = _bc-positions
  [ starts format "lines" = _bc-format ] map
  separator util:delimiter join str>bytes ;

META: encrypt
  use-when "You have a message and a shared key text, such as a page of a book, and want it as positions in that text, for a puzzle, a CTF challenge or a lesson." ;
  param text "The key text, such as a page of a book, with lines ending in a line feed when you use the lines format. Both sides must have exactly the same text." ;
  param unit "words: each word of the message becomes the position of a word. letters: each letter becomes the position of a letter." ;
  param format "numbers: the unit's number counted from 1 through the whole text. lines: line.item, both from 1, the item counted within its line." ;
  param occurrence "cycle: use the occurrences of a repeated unit in turn. first: always use the first one." ;
  param separator "What joins the positions of the output (and splits them when decrypting)." ;
  inverse decrypt ;
  see-also running-key:encrypt homophonic:encrypt ;
  link "https://en.wikipedia.org/wiki/Book_cipher" "Book cipher on Wikipedia" ;
;

\ ---- decrypting ----

\ The position idx (0 up) named by a token in the numbers format.
: _bc-number ( t:str total:int -- int )
  t util:digits? not [ "'" t cat "' is not a position: write a number like 17" cat fail-coerce ] when
  t str>int 1 - :> idx
  idx 0 < idx total >= or [ "position " t cat " is outside the key text, which has " cat total int>str cat " units" cat fail-range ] when
  idx ;

\ The position idx named by a token in the lines format, line.item.
: _bc-line ( t:str starts:list counts:list -- int )
  t "." split :> p
  p len 2 = [ p [ util:digits? ] all? ] [ false ] if
  not [ "'" t cat "' is not a position: write line.item like 3.5" cat fail-coerce ] when
  p 0 nth str>int 1 - :> li
  p 1 nth str>int 1 - :> it
  li 0 < li counts len >= or [ "line " t cat " is outside the key text" cat fail-range ] when
  it 0 < it counts li nth >= or [ "position " t cat " is not in the key text: that line has fewer units" cat fail-range ] when
  starts li nth it + ;

: decrypt ( data:bytes text:str[1..65536] unit:choice{words|letters}="words" format:choice{numbers|lines}="numbers" separator:choice<util:delimiter>="space" -- bytes )
  "Undo the book cipher with the same key text, unit, format and separator: each position (split at the separator) is replaced by the word or letter there. The output is upper case: the words joined by a space, or the letters joined. A token that is not a position is E_COERCE; a position that is not in the text is E_RANGE." doc
  "Classical ciphers" category
  text unit _bc-book :> book
  book util:list-flatten :> keys
  book [ len ] map :> counts
  counts _bc-starts :> starts
  data bytes>str [ space? ] trim-start [ space? ] trim-end separator util:delimiter split [ len 0 > ] filter
  [ format "lines" = [ starts counts _bc-line ] [ keys len _bc-number ] if keys swap nth ] map
  unit "letters" = [ "" ] [ " " ] if join str>bytes ;

META: decrypt
  use-when "You have positions in a key text, with the text, unit and format they were made with, and want the words or letters back." ;
  expects "book cipher positions" ;
  param text "The key text used to encrypt, exactly as it was." ;
  param unit "words or letters, as used to encrypt." ;
  param format "numbers or lines, as used to encrypt." ;
  param separator "What separates the positions of the ciphertext." ;
  inverse encrypt ;
  link "https://en.wikipedia.org/wiki/Book_cipher" "Book cipher on Wikipedia" ;
;
