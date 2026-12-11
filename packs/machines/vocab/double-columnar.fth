\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ double-columnar: the double columnar transposition, two columnar transpositions in a row, each with its own key (the
\ "double transposition" of the American Cryptogram Association and of classical cryptography texts). It is built on the
\ core words transposition:columnar-encrypt and transposition:columnar-decrypt, and is no more than their composition.
\ Every byte takes part; nothing is dropped or changed.
\
\ Padding: a pad letter fills the last row of the FIRST grid only. The second grid is then written as it comes and its
\ last row may be short, exactly as with the core columnar words without a pad. (Padding the second grid too would add
\ bytes after the first transposition, and the decryption could not tell how many belong to the first grid.)
IN: double-columnar

: encrypt ( data:bytes key1:str[1..256,/[A-Za-z]+/] key2:str[1..256,/[A-Za-z]+/] pad:str[0..1,/[A-Za-z]?/]="" -- bytes )
  "Double columnar transposition: the bytes are put through a columnar transposition with key1, and the result through a second one with key2 (see transposition:columnar-encrypt for one). With pad empty the last row of each grid may be short. With a pad letter the last row of the first grid is filled with it first, so the first grid is full; the second grid is not padded, and decryption does not remove the pad. Every byte takes part; nothing is dropped." doc
  "Classical ciphers" category
  data key1 pad transposition:columnar-encrypt key2 "" transposition:columnar-encrypt ;

META: encrypt
  use-when "You have a message and two keywords and want the double columnar (double transposition) cipher, a harder classical cipher, for a puzzle or a lesson." ;
  param key1 "Keyword of the first transposition (letters, either case)." ;
  param key2 "Keyword of the second transposition (letters, either case)." ;
  param pad "A pad letter to fill the last row of the first grid, or empty for none." ;
  inverse decrypt ;
  see-also transposition:columnar-encrypt ;
  link "https://en.wikipedia.org/wiki/Transposition_cipher#Double_transposition" "Double transposition on Wikipedia" ;
;

: decrypt ( data:bytes key1:str[1..256,/[A-Za-z]+/] key2:str[1..256,/[A-Za-z]+/] -- bytes )
  "Undo the double columnar transposition with the same two keys: the second transposition is undone first, then the first. No pad is removed: a padded cipher text decrypts to the padded text." doc
  "Classical ciphers" category
  data key2 transposition:columnar-decrypt key1 transposition:columnar-decrypt ;

META: decrypt
  use-when "You have double columnar ciphertext and its two keywords, and want the letters back in their original order." ;
  param key1 "Keyword of the first transposition, the one applied first when encrypting (letters, either case)." ;
  param key2 "Keyword of the second transposition (letters, either case)." ;
  inverse encrypt ;
  see-also transposition:columnar-decrypt ;
  link "https://en.wikipedia.org/wiki/Transposition_cipher#Double_transposition" "Double transposition on Wikipedia" ;
;
