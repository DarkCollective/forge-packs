\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ myszkowski: the Myszkowski transposition, a columnar transposition whose key may repeat letters. The columns that
\ carry the same letter are read together, row by row, from left to right. With no repeated letter it is the plain
\ columnar transposition (transposition:columnar-encrypt). Every byte takes part; nothing is dropped or changed.
\ The idea is Emile Victor Theodore Myszkowski's (1902), as described in classical cryptography texts and in the
\ public encyclopaedias.
\
\ How it is computed: the order in which the bytes are read is a permutation of the positions 0 to n-1. It is made by a
\ stable sort of the positions by the rank of the key letter above their column (rank = how many key letters are
\ strictly smaller, so equal letters tie and the stable sort keeps them in row-major order). Encrypting gathers the
\ bytes in that order; decrypting gathers by the inverse permutation. A short last row has no cell in the columns
\ it does not reach, and those cells are simply skipped.
IN: myszkowski

\ util-candidate: gather ( data:bytes perm:list -- bytes ): the bytes of data at the positions of perm, in order.
: _gather ( data:bytes perm:list -- bytes )
  perm [ data swap nth ] map list>bytes ;

\ util-candidate: perm-invert-list ( perm:list -- list ): the inverse of a permutation of 0 to len-1 held as a list
\ of any length (util:perm-invert takes bytes, so it stops at 256).
: _invert ( perm:list -- list )
  0 perm len range [ perm swap nth ] sort-by ;

\ data filled to a whole number of rows of width w with the pad letter; empty pad leaves it as it is.
: _padded ( data:bytes w:int pad:str -- bytes )
  data len w mod :> short
  pad len 0 = short 0 = or
  [ data ]
  [ data pad w short - repeat-str str>bytes cat ] if ;

\ How many key letters (codes) are strictly smaller than c.
: _below ( codes:list c:int -- int )
  codes [ c < ] filter len ;

\ The positions 0 to n-1 in reading order for a grid of the width of the key.
: _order ( n:int key:str -- list )
  key upper str>codes :> codes
  codes len :> w
  codes [ codes swap _below ] map :> ranks
  0 n range [ w mod ranks swap nth ] sort-by ;

: encrypt ( data:bytes key:str[1..256,/[A-Za-z]+/] pad:str[0..1,/[A-Za-z]?/]="" -- bytes )
  "Myszkowski transposition: the bytes are written in rows under the key, one column per key letter, and read out by the alphabetical order of the key letters. Columns with the same letter are read together, row by row, left to right (with all letters different this is the ordinary columnar transposition). With pad empty the last row may be short and is not padded; with a pad letter the last row is filled with it first, and decryption does not remove it. Every byte takes part; nothing is dropped." doc
  "Classical ciphers" category
  data key len pad _padded :> text
  text text len key _order _gather ;

META: encrypt
  use-when "You have a message and a keyword with repeated letters, such as TOMATO, and want the Myszkowski transposition, for a puzzle or a lesson." ;
  param key "Keyword of letters (either case); its letters give the column order, and equal letters are read together." ;
  param pad "A pad letter to fill the last row, or empty for none." ;
  inverse decrypt ;
  see-also transposition:columnar-encrypt ;
  link "https://en.wikipedia.org/wiki/Transposition_cipher" "Transposition cipher on Wikipedia" ;
;

: decrypt ( data:bytes key:str[1..256,/[A-Za-z]+/] -- bytes )
  "Undo the Myszkowski transposition with the same key. No pad is removed: a padded cipher text decrypts to the padded text." doc
  "Classical ciphers" category
  data data len key _order _invert _gather ;

META: decrypt
  use-when "You have Myszkowski transposition ciphertext and its keyword, and want the letters back in their original order." ;
  param key "Keyword used to encrypt (either case)." ;
  inverse encrypt ;
  see-also transposition:columnar-decrypt ;
  link "https://en.wikipedia.org/wiki/Transposition_cipher" "Transposition cipher on Wikipedia" ;
;
