\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ cautil: shared FL helpers of the cryptanalysis vocabularies. This vocabulary is internal (the manifest marks it
\ `internal`), so its words are callable from the other vocabularies of the pack (cautil:name) but are never listed in the
\ catalogue and have no category. Private (_) words cannot be called across vocabularies, so a helper that two
\ vocabularies need belongs here. It has no see-also: a link between vocabularies is a dependency.
IN: cautil

\ ---- the ciphertext ----

\ Whether a byte is an ASCII letter.
: letter? ( b:int -- bool )
  b 65 90 between? b 97 122 between? or ;

: prepare ( data:bytes letters-only:bool -- bytes )
  "The bytes to analyse. With letters-only, only the ASCII letters of the data, in upper case; without it, the data itself." doc
  letters-only [ data [ letter? ] filter [ dup 97 >= [ 32 - ] when ] map ] [ data ] if ;

: column ( data:bytes k:int j:int -- bytes )
  "The bytes at the positions j, j + k, j + 2k and so on: the column j of the data written in rows of k. Empty when j is past the end." doc
  data len j - k + 1 - k div :> m
  m 0 > [ 0 m range [ k * j + data swap nth ] map list>bytes ] [ 0 zero-bytes ] if ;

: coincidences ( a:bytes b:bytes -- int )
  "The number of positions at which two byte strings of the same length hold the same byte." doc
  a len 0 = [ 0 ] [ a b bxor bytes>latin1 "\0" split len 1 - ] if ;

: ratio-ppm ( num:int den:int -- int )
  "The ratio of two integers in parts per million, rounded to the nearest; 0 when the denominator is 0." doc
  den 0 = [ 0 ] [ num 1000000 * den / round ] if ;
