\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ chaocipher: John F. Byrne's Chaocipher, an autokey-like cipher of two mixed alphabets that change after every letter. Byrne
\ invented it in 1918 and kept it secret; the algorithm was published in 2010 by Moshe Rubin ("Chaocipher Revealed: The
\ Algorithm", on the Chaocipher pages at mountainvistasoft.com/chaocipher). The permutations below are those of that
\ description, with the positions counted from 0 and the nadir (the position opposite the zenith) at 13:
\  - Encrypting a letter: find the plaintext letter in the right alphabet; the letter above it in the left alphabet is the
\    ciphertext letter. (Decrypting reads the same two alphabets the other way.)
\  - Left alphabet: turn it round until the ciphertext letter is at the zenith (position 0). Take out the letter at position
\    1 and put it back at the nadir, position 13; the letters between slide up one place.
\  - Right alphabet: turn it round until the plaintext letter is at the zenith, then one place more (so the plaintext letter
\    is last). Take out the letter at position 2 and put it back at the nadir, position 13.
\ The two alphabets are parameters; the defaults are those of the published example: the plaintext
\ WELLDONEISBETTERTHANWELLSAID gives OAHQHCNYNXTSZJRRHJBYHQKSOUJY.
\ Only ASCII letters take part, in either case; the case is kept. Other bytes pass through and change nothing.
IN: chaocipher

#[ ] VARIABLE _ch-L
#[ ] VARIABLE _ch-R

\ An alphabet as upper-case bytes: 26 different letters.
: _ch-alpha ( s:str what:str -- bytes )
  s util:letters? s len 26 = and not
  [ what ": give the 26 letters of the alphabet, each once" cat fail-range ] when
  s upper str>bytes :> b
  0 26 range [ b swap nth b swap machutil:count-of 1 > ] any?
  [ what ": a letter is used twice" cat fail-range ] when
  b ;

\ The Chaocipher permutations after a letter that was at position i of both alphabets.
: _ch-permute ( i:int -- )
  _ch-L :> l
  _ch-R :> r
  l i 26 slice l 0 i slice cat :> lz
  lz 0 1 slice lz 2 14 slice cat lz 1 2 slice cat lz 14 26 slice cat _ch-L!
  r i 1 + 26 slice r 0 i 1 + slice cat :> rz
  rz 0 2 slice rz 3 14 slice cat rz 2 3 slice cat rz 14 26 slice cat _ch-R! ;

\ One letter byte through the alphabets, in the case it came in.
: _ch-letter ( b:int enc:bool -- int )
  b 223 band :> u
  enc [ _ch-R u index-of ] [ _ch-L u index-of ] if :> i
  enc [ _ch-L i nth ] [ _ch-R i nth ] if :> out
  i _ch-permute
  out b 32 band bor ;

: _ch-crypt ( data:bytes left:str right:str enc:bool -- bytes )
  left "left" _ch-alpha _ch-L!
  right "right" _ch-alpha _ch-R!
  data [ dup util:letter? [ enc _ch-letter ] when ] map ;

: encrypt ( data:bytes left:str[26,/[A-Za-z]+/]="HXUCZVAMDSLKPEFJRIGTWOBNYQ" right:str[26,/[A-Za-z]+/]="PTLNBQDEOYSFAVZKGJRIHWXUMC" -- bytes )
  "Chaocipher (Byrne, published by Rubin in 2010): each ASCII letter is found in the right alphabet and written as the letter in the same place of the left alphabet; then both alphabets are permuted (left: the ciphertext letter to the zenith, the letter after it moved to the nadir; right: the plaintext letter to the zenith and one place on, the letter at position 2 moved to the nadir). Case is kept; other bytes pass through. Either alphabet that is not 26 different letters is E_RANGE." doc
  "Classical ciphers" category
  data left right true _ch-crypt ;

META: encrypt
  use-when "You have a message and a pair of Chaocipher alphabets and want it enciphered with Byrne's Chaocipher, for a puzzle or a lesson on classical ciphers." ;
  param left "The left (ciphertext) alphabet: the 26 letters in some order. The default is the alphabet of the published example." ;
  param right "The right (plaintext) alphabet: the 26 letters in some order. The default is the alphabet of the published example." ;
  inverse decrypt ;
  see-also solitaire:encrypt polyalphabetic:vigenere-autokey-encrypt ;
  link "https://en.wikipedia.org/wiki/Chaocipher" "Chaocipher on Wikipedia" ;
  link "https://www.mountainvistasoft.com/chaocipher/" "The Chaocipher pages of Moshe Rubin, with the published algorithm" ;
;

: decrypt ( data:bytes left:str[26,/[A-Za-z]+/]="HXUCZVAMDSLKPEFJRIGTWOBNYQ" right:str[26,/[A-Za-z]+/]="PTLNBQDEOYSFAVZKGJRIHWXUMC" -- bytes )
  "Undo the Chaocipher with the same two alphabets: each ASCII letter is found in the left alphabet and written as the letter in the same place of the right alphabet, then both alphabets are permuted as when encrypting. Case is kept; other bytes pass through." doc
  "Classical ciphers" category
  data left right false _ch-crypt ;

META: decrypt
  use-when "You have Chaocipher ciphertext and the two alphabets it started from, and want the plaintext back." ;
  expects "Chaocipher ciphertext" ;
  param left "The left (ciphertext) alphabet the message started from." ;
  param right "The right (plaintext) alphabet the message started from." ;
  inverse encrypt ;
  see-also solitaire:decrypt ;
  link "https://en.wikipedia.org/wiki/Chaocipher" "Chaocipher on Wikipedia" ;
;
