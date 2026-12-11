\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ scytale: the scytale of the Spartans, a strip of leather wound round a rod. The text is written along the rod, one
\ line to each face of the rod, and the strip carries the letters that lie under it as it winds round, so that
\ it reads face 1, face 2, and so on to the last face, and then round again at the next letter of each line. Every byte
\ takes part; nothing is dropped or changed.
\
\ With the number of faces f (the letters round the rod's circumference) and L the length of a line, the text is the
\ grid of f lines of L letters, written line by line, and the strip reads it column by column: it is the columnar
\ transposition with the key in natural order and the grid turned on its side. L is the length of the text divided by
\ f, rounded up. When the length is not a multiple of f the last line is short and the cells it lacks are skipped,
\ which is also what the columnar words do without a pad.
IN: scytale

\ util-candidate: gather ( data:bytes perm:list -- bytes ): the bytes of data at the positions of perm, in order.
: _pick ( data:bytes perm:list -- bytes )
  perm [ data swap nth ] map list>bytes ;

\ util-candidate: perm-invert-list ( perm:list -- list ): the inverse of a permutation of 0 to len-1 held as a list
\ of any length (util:perm-invert takes bytes, so it stops at 256).
: _undo ( perm:list -- list )
  0 perm len range [ perm swap nth ] sort-by ;

\ data filled to a multiple of f with the pad letter; empty pad leaves it as it is.
: _fill-up ( data:bytes f:int pad:str -- bytes )
  data len f mod :> short
  pad len 0 = short 0 = or
  [ data ]
  [ data pad f short - repeat-str str>bytes cat ] if ;

\ The positions 0 to n-1 in the order the strip carries them: by column of the grid of f lines, then by line.
: _strip ( n:int f:int -- list )
  n f + 1 - f div :> l
  0 n range [ dup l mod f * swap l div + ] sort-by ;

: encrypt ( data:bytes faces:int[1..65535] pad:str[0..1,/[A-Za-z]?/]="" -- bytes )
  "Scytale: the text is written along a rod with the given number of faces (the letters round its circumference), one line to each face, and the strip wound round the rod carries them off one turn after another: it takes the first letter of every line, then the second of every line, and so on. With pad empty the last line may be short; with a pad letter the text is filled to a multiple of the number of faces first, and decryption does not remove it. Every byte takes part; nothing is dropped." doc
  "Classical ciphers" category
  data faces pad _fill-up :> text
  text text len faces _strip _pick ;

META: encrypt
  use-when "You have a message and a rod size (the number of faces, or letters round the rod) and want the scytale transposition, for a puzzle or a lesson." ;
  param faces "How many faces the rod has: the letters round its circumference, which is how many letters the strip carries per turn." ;
  param pad "A pad letter to fill the text to a multiple of the number of faces, or empty for none." ;
  inverse decrypt ;
  see-also transposition:columnar-encrypt ;
  link "https://en.wikipedia.org/wiki/Scytale" "Scytale on Wikipedia" ;
;

: decrypt ( data:bytes faces:int[1..65535] -- bytes )
  "Undo the scytale with the same number of faces: the strip is wound round a rod of that many faces and the lines are read off one after another. A cipher text made with a pad letter decrypts to the padded text; the pad is not removed." doc
  "Classical ciphers" category
  data data len faces _strip _undo _pick ;

META: decrypt
  use-when "You have scytale ciphertext and the rod size (the number of faces), and want the message read off the rod." ;
  param faces "How many faces the rod had." ;
  inverse encrypt ;
  see-also transposition:columnar-decrypt ;
  link "https://en.wikipedia.org/wiki/Scytale" "Scytale on Wikipedia" ;
;
