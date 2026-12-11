\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ homophonic: homophonic substitution. Each letter has a set of symbols (its homophones), and each time the letter occurs
\ the next symbol of its set is used, going round the set, so frequent letters are spread over several symbols and the
\ letter frequencies of the ciphertext are flattened. The choice of symbol is deterministic (it cycles), so the same input
\ always gives the same output: there is no random choice, and the ops carry no +random effect.
\
\ THE TABLE is text: entries separated by spaces, each a letter, a colon and its symbols separated by commas, like
\ `A:11,48,85 B:07`. A symbol is any text without white space, comma or colon, and not the output separator. A symbol may
\ belong to one letter only (or the decryption would be ambiguous). A letter may have no entry; then it cannot be enciphered
\ (E_RANGE). The default table gives each letter a number of two-digit symbols about in proportion to its English frequency,
\ 100 symbols in all (the numbers 00 to 99 shuffled by a fixed rule; it is an example, not a historical table).
\ The data is read as letters A to Z in either case; every other byte is dropped. The symbols of the ciphertext are joined by
\ the separator, which decrypting splits on. Decrypted text is upper case.
IN: homophonic

#[ ] VARIABLE _hp-N

\ ---- the table ----

\ util-candidate: split-white ( s:str -- list ): the pieces of s between ASCII white space, empty ones dropped (the same word as
\ book-cipher:_bc-tokens).
: _hp-tokens ( s:str -- list )
  s str>codes [ dup 9 = over 10 = or over 13 = or [ drop 32 ] when ] map codes>str " " split [ len 0 > ] filter ;

\ One entry as { letter-number symbols }, the letter number 0 to 25.
: _hp-entry ( e:str sep:str -- list )
  e ":" split :> parts
  parts len 2 <> [ "table: write each entry as a letter, a colon and symbols separated by commas, like A:11,48" fail-range ] when
  parts 0 nth :> l
  l util:letters? l len 1 = and not [ "table: each entry must start with one letter A to Z" fail-range ] when
  parts 1 nth "," split [ len 0 > ] filter :> syms
  syms len 0 = syms len 255 > or [ "table: a letter needs 1 to 255 symbols" fail-range ] when
  syms [ sep split len 1 <> ] any? [ "table: a symbol may not contain the separator" fail-range ] when
  { l str>bytes 0 nth 31 band 1 - syms } ;

\ The symbols of letter li among the entries; a letter with two entries is E_RANGE.
: _hp-symbols ( es:list li:int -- list )
  es [ 0 nth li = ] filter :> m
  m len 1 > [ "table: a letter has two entries" fail-range ] when
  m len 0 = [ { } ] [ m 0 nth 1 nth ] if ;

\ The pairs { symbol letter } of one letter.
: _hp-pairs-of ( syms:list li:int -- )
  li 65 + 1 int>be-bytes bytes>str :> letter
  syms [ :> s { s letter } emit ] each ;

\ A record from symbol to its letter; a symbol of two letters is E_RANGE.
: _hp-reverse ( tbl:list -- record )
  [ 0 26 range [ :> li tbl li nth li _hp-pairs-of ] each ] collect :> pairs
  pairs >record :> r
  r keys len pairs len <> [ "table: a symbol belongs to two letters" fail-range ] when
  r ;

\ The 26 symbol lists, one per letter A to Z (an empty list for a letter without an entry).
: _hp-table ( s:str sep:str -- list )
  s _hp-tokens [ sep _hp-entry ] map :> es
  0 26 range [ es swap _hp-symbols ] map :> tbl
  tbl _hp-reverse drop
  tbl ;

\ ---- encrypting ----

\ The next symbol of letter li, going round its set.
: _hp-pick ( li:int tbl:list -- str )
  tbl li nth :> syms
  syms len 0 = [ "table: no symbol for the letter " li 65 + 1 int>be-bytes bytes>str cat fail-range ] when
  _hp-N li nth :> k
  _hp-N li k 1 + syms len mod set-nth _hp-N!
  syms k nth ;

: _hp-encrypt ( data:bytes tbl:list sep:str -- bytes )
  0 26 range [ drop 0 ] map list>bytes _hp-N!
  data [ util:letter? ] filter bytes>list [ 31 band 1 - tbl _hp-pick ] map
  sep join str>bytes ;

: encrypt ( data:bytes table:str[1..8192]="A:11,48,85,22,59,96,33,70 B:07 C:44,81,18 D:55,92,29,66 E:03,40,77,14,51,88,25,62,99,36,73 F:10,47 G:84,21 H:58,95,32,69,06,43 I:80,17,54,91,28,65,02 J:39 K:76 L:13,50,87,24 M:61,98 N:35,72,09,46,83,20,57 O:94,31,68,05,42,79,16,53 P:90,27 Q:64 R:01,38,75,12,49,86 S:23,60,97,34,71,08 T:45,82,19,56,93,30,67,04 U:41,78,15 V:52 W:89,26 X:63 Y:00,37 Z:74" separator:choice<util:delimiter>="space" -- bytes )
  "Homophonic substitution: each letter A to Z of the data (either case; other bytes are dropped) is replaced by one of its symbols in the table, going round the letter's set of symbols in order each time the letter occurs (so the choice is deterministic). The symbols are joined by the separator. A letter without an entry in the table, or a bad table, is E_RANGE." doc
  "Classical ciphers" category
  data table separator util:delimiter _hp-table separator util:delimiter _hp-encrypt ;

META: encrypt
  use-when "You have a message and a table of symbols for each letter and want a homophonic substitution, which flattens letter frequencies, for a puzzle or a lesson." ;
  param table "Entries separated by spaces: a letter, a colon and its symbols separated by commas, like A:11,48,85 B:07. The default is an example with 100 two-digit symbols." ;
  param separator "What joins the symbols of the output (and splits them again when decrypting)." ;
  inverse decrypt ;
  see-also classical:substitute ;
  link "https://en.wikipedia.org/wiki/Substitution_cipher#Homophonic_substitution" "Homophonic substitution on Wikipedia" ;
;

\ ---- decrypting ----

: _hp-decrypt ( data:bytes tbl:list sep:str -- bytes )
  tbl _hp-reverse :> r
  data bytes>str [ space? ] trim-start [ space? ] trim-end sep split [ len 0 > ] filter
  [ :> t r t has-key? not [ "the symbol " t cat " is not in the table" cat fail-coerce ] when r t get ] map
  "" join str>bytes ;

: decrypt ( data:bytes table:str[1..8192]="A:11,48,85,22,59,96,33,70 B:07 C:44,81,18 D:55,92,29,66 E:03,40,77,14,51,88,25,62,99,36,73 F:10,47 G:84,21 H:58,95,32,69,06,43 I:80,17,54,91,28,65,02 J:39 K:76 L:13,50,87,24 M:61,98 N:35,72,09,46,83,20,57 O:94,31,68,05,42,79,16,53 P:90,27 Q:64 R:01,38,75,12,49,86 S:23,60,97,34,71,08 T:45,82,19,56,93,30,67,04 U:41,78,15 V:52 W:89,26 X:63 Y:00,37 Z:74" separator:choice<util:delimiter>="space" -- bytes )
  "Undo the homophonic substitution with the same table and separator: the symbols (split at the separator) are replaced by their letters, in upper case. A symbol that is not in the table is E_COERCE; a bad table is E_RANGE." doc
  "Classical ciphers" category
  data table separator util:delimiter _hp-table separator util:delimiter _hp-decrypt ;

META: decrypt
  use-when "You have homophonic ciphertext, its table and separator, and want the letters back." ;
  expects "homophonic ciphertext" ;
  param table "The table used to encrypt: entries like A:11,48,85 B:07, separated by spaces." ;
  param separator "The separator between the symbols of the ciphertext." ;
  inverse encrypt ;
  see-also classical:substitute ;
  link "https://en.wikipedia.org/wiki/Substitution_cipher#Homophonic_substitution" "Homophonic substitution on Wikipedia" ;
;
