\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ running-key: the running key cipher, a Vigenere cipher whose key is a long passage of text (a page of a book, say) that is
\ as long as the message and never repeats. The same rules as the core polyalphabetic words apply to the data: only ASCII
\ letters are enciphered, the case of each letter is kept, and every other byte passes through and uses up no key letter.
\ The key passage may hold any text: only its ASCII letters count, in either case. The cipher is the same arithmetic as
\ classical:vigenere-encrypt (A = 0, each plaintext letter is moved forward by its key letter); what differs is that a key
\ shorter than the message is an error and not repeated, and that the key starts at a given letter (offset).
IN: running-key

0 VARIABLE _rk-pos

\ The index 0 to 25 of an ASCII letter.
: _rk-index ( c:int -- int )
  c 31 band 1 - ;

\ The key letters of a passage as numbers 0 to 25, with the first offset of them skipped. Too few for the data is E_RANGE.
: _rk-keys ( key:str offset:int need:int -- bytes )
  key str>bytes [ util:letter? ] filter [ _rk-index ] map :> all
  all len offset need + < [
    "the key passage has " all len int>str cat " letters, but the message needs " cat need offset + int>str cat
    " (with the offset): use a longer passage" cat fail-range
  ] when
  all offset all len slice ;

\ Each letter of data moved by sign times the next key letter; the other bytes are kept.
: _rk-crypt ( data:bytes ks:bytes sign:int -- bytes )
  0 _rk-pos!
  data [
    dup util:letter? [
      dup _rk-index ks _rk-pos nth sign * + 26 mod
      swap 96 > [ 97 ] [ 65 ] if +
      _rk-pos 1 + _rk-pos!
    ] when
  ] map ;

: _rk-run ( data:bytes key:str offset:int sign:int -- bytes )
  data [ util:letter? ] filter len :> need
  data key offset need _rk-keys sign _rk-crypt ;

: encrypt ( data:bytes key:str[1..65536] offset:int[0..65535]=0 -- bytes )
  "Running key cipher: each ASCII letter of the data is moved forward by the next letter of the key passage (A = 0, as in the Vigenere cipher), case kept. Only the ASCII letters of the passage count, in either case; the first offset of them are skipped. Other bytes of the data pass through and use up no key letter. A passage with fewer letters than the data needs (after the offset) is E_RANGE: a running key is not repeated." doc
  "Classical ciphers" category
  data key offset 1 _rk-run ;

META: encrypt
  use-when "You have a message and a long passage of text as the key, as in a book-based puzzle, and want a Vigenere-style running key cipher that never repeats its key." ;
  param key "The key passage: any text, such as a page of a book. Only its ASCII letters are used, in either case, and there must be as many as the message has letters (plus the offset)." ;
  param offset "How many letters of the passage to skip before the first key letter (the place in the book where the key starts)." ;
  inverse decrypt ;
  see-also classical:vigenere-encrypt polyalphabetic:beaufort ;
  link "https://en.wikipedia.org/wiki/Running_key_cipher" "Running key cipher on Wikipedia" ;
;

: decrypt ( data:bytes key:str[1..65536] offset:int[0..65535]=0 -- bytes )
  "Undo the running key cipher with the same passage and offset: each ASCII letter is moved back by its key letter, case kept; other bytes pass through. A passage with too few letters is E_RANGE." doc
  "Classical ciphers" category
  data key offset -1 _rk-run ;

META: decrypt
  use-when "You have running key ciphertext and the passage it was made with, and want the plaintext back, as in a book-based puzzle." ;
  expects "running key ciphertext" ;
  param key "The key passage used to encrypt: any text, only its ASCII letters count." ;
  param offset "How many letters of the passage were skipped before the first key letter." ;
  inverse encrypt ;
  see-also classical:vigenere-decrypt polyalphabetic:beaufort ;
  link "https://en.wikipedia.org/wiki/Running_key_cipher" "Running key cipher on Wikipedia" ;
;
