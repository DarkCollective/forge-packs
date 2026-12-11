\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ solitaire: the Solitaire cipher (Pontifex), Bruce Schneier's hand-operated stream cipher for a deck of cards, published as
\ the cipher of the novel "Cryptonomicon" (1999) (Schneier, "The Solitaire Encryption Algorithm", 1999, schneier.com/academic/solitaire).
\ The deck holds 54 cards: 1 to 52 for the suits in bridge order (clubs, diamonds, hearts, spades; ace to king) and the
\ two jokers, A = 53 and B = 54. The keystream steps are those of the description:
\  1. Move joker A down one card (from the bottom it goes to just under the top card).
\  2. Move joker B down two cards (wrapping the same way).
\  3. Triple cut: swap the cards above the first joker with the cards below the second.
\  4. Count cut: take the value of the bottom card (either joker counts 53), move that many cards from the top to just above
\     the bottom card.
\  5. Output: count down from the top by the value of the top card (a joker is 53) and take the next card. A joker gives
\     no output, and the steps start again. A card gives a letter, its value modulo 26 (A = 1, Z = 26 and 0).
\ KEYING. The deck starts in order 1 to 54 (the unkeyed deck), or in the order given in the `deck` parameter. A passphrase
\ keys it as Schneier describes: for each of its letters, steps 1 to 4 and then a second count cut by the letter's value (A = 1).
\ The message is the letters A to Z in either case, all others dropped; the encryption adds the keystream letters (A = 1)
\ modulo 26 and the decryption subtracts them. The ciphertext is written in upper case, padded with X and in groups.
IN: solitaire

#[ ] VARIABLE _so-D
0 VARIABLE _so-out

\ ---- the deck ----

\ Move card c down n places; at the bottom it goes round to just under the top card.
: _so-move ( c:int n:int -- )
  _so-D :> d
  d c index-of :> i
  d 0 i slice d i 1 + 54 slice cat :> rest
  i n + :> j0
  j0 53 > [ j0 53 - ] [ j0 ] if :> j
  rest 0 j slice c 1 int>be-bytes cat rest j 53 slice cat _so-D! ;

\ Swap the cards above the first joker with the cards below the second.
: _so-triple ( -- )
  _so-D :> d
  d 53 index-of :> x
  d 54 index-of :> y
  x y min :> a
  x y max :> b
  d b 1 + 54 slice d a b 1 + slice cat d 0 a slice cat _so-D! ;

\ Move v cards from the top to just above the bottom card.
: _so-count ( v:int -- )
  _so-D :> d
  d v 53 slice d 0 v slice cat d 53 54 slice cat _so-D! ;

\ Steps 1 to 4.
: _so-advance ( -- )
  53 1 _so-move
  54 2 _so-move
  _so-triple
  _so-D 53 nth 53 min _so-count ;

\ The next keystream letter as a number 0 to 25 (the card value modulo 26, so A = 1 and Z = 0): steps 1 to 4 and the output card, again after a joker.
: _so-key ( -- int )
  [ _so-advance _so-D _so-D 0 nth 53 min nth dup _so-out! 52 > ] loop
  _so-out 26 mod ;

\ ---- the setting ----

\ A deck written as 54 different numbers 1 to 54.
: _so-parse-deck ( t:list -- bytes )
  t [ util:digits? ] all? not [ "deck: write the 54 cards as numbers 1 to 54, like 1 2 3 ... 54" fail-range ] when
  t [ str>int ] map :> v
  v [ 1 54 between? ] all? v len 54 = and not
  [ "deck: it needs the 54 numbers 1 to 54 (52 cards and the jokers 53 and 54), each once" fail-range ] when
  v [ 1 - ] map 54 machutil:perm? not
  [ "deck: a card is used twice" fail-range ] when
  v list>bytes ;

\ The starting deck: in order when the text is empty.
: _so-deck ( s:str -- bytes )
  s util:number-tokens :> t
  t len 0 = [ 1 55 range list>bytes ] [ t _so-parse-deck ] if ;

: _so-setup ( passphrase:str deck:str -- )
  deck _so-deck _so-D!
  passphrase str>bytes [ util:letter? ] filter [ _so-advance 31 band _so-count ] each ;

\ ---- the cipher ----

\ The letters of the data as numbers 0 to 25.
: _so-letters ( data:bytes -- bytes )
  data [ util:letter? ] filter [ 31 band 1 - ] map ;

\ Each letter number plus (sign 1) or minus (sign -1) the next keystream letter, as an upper-case letter.
: _so-crypt ( idx:bytes sign:int -- bytes )
  idx [ _so-key sign * + 26 mod 65 + ] map ;

\ The letters idx with X added to make a multiple of n (n 0 adds nothing).
: _so-pad ( idx:bytes n:int -- bytes )
  n 0 = [ idx ] [
    idx len n mod :> r
    r 0 = [ idx ] [ idx 0 n r - range [ drop 23 ] map list>bytes cat ] if
  ] if ;

: _so-emit ( ct:bytes i:int n:int -- )
  i 0 > i n mod 0 = and [ 32 emit ] when
  ct i nth emit ;

: _so-group ( ct:bytes n:int -- bytes )
  n 0 = [ ct ] [ [ 0 ct len range [ ct swap n _so-emit ] each ] collect-bytes ] if ;

: encrypt ( data:bytes passphrase:str[0..256]="" deck:str[0..512]="" group:int[0..64]=5 -- bytes )
  "Solitaire (Pontifex), Schneier's card cipher: the deck is keyed by the passphrase (or given in order in deck), and each letter of the data (A to Z in either case; everything else is dropped) has the next keystream letter added, A = 1, modulo 26. The output is upper case, padded with X to a multiple of group letters and written in groups of group separated by spaces (group 0: no padding, no spaces). A bad deck is E_RANGE." doc
  "Classical ciphers" category
  passphrase deck _so-setup
  data _so-letters group _so-pad 1 _so-crypt group _so-group ;

META: encrypt
  use-when "You have a message and want it enciphered with Schneier's Solitaire (Pontifex) cipher, the card-deck stream cipher of Cryptonomicon, for a puzzle or a lesson." ;
  param passphrase "The key phrase: each letter (either case) shuffles the deck; other characters are ignored. Empty for the unkeyed deck, or when deck gives the order." ;
  param deck "The starting deck as 54 numbers 1 to 54 (jokers 53 and 54), separated by spaces or commas. Empty for the deck in order 1 to 54." ;
  param group "Letters per group of the output (the message is padded with X to fill the last group). 0 for no padding and no spaces." ;
  inverse decrypt ;
  link "https://www.schneier.com/academic/solitaire/" "The Solitaire Encryption Algorithm, by Bruce Schneier" ;
  link "https://en.wikipedia.org/wiki/Solitaire_(cipher)" "Solitaire (cipher) on Wikipedia" ;
;

: decrypt ( data:bytes passphrase:str[0..256]="" deck:str[0..512]="" -- bytes )
  "Undo the Solitaire cipher with the same passphrase and deck: the letters of the data (A to Z in either case; spaces and everything else dropped) have the keystream subtracted. The output is upper case with no spaces; the padding X letters are left in. A bad deck is E_RANGE." doc
  "Classical ciphers" category
  passphrase deck _so-setup
  data _so-letters -1 _so-crypt ;

META: decrypt
  use-when "You have Solitaire (Pontifex) ciphertext and the passphrase or deck it was keyed with, and want the plaintext back." ;
  expects "Solitaire ciphertext" ;
  param passphrase "The key phrase used to encrypt. Empty for the unkeyed deck, or when deck gives the order." ;
  param deck "The starting deck used to encrypt, as 54 numbers 1 to 54, or empty for the deck in order." ;
  inverse encrypt ;
  link "https://www.schneier.com/academic/solitaire/" "The Solitaire Encryption Algorithm, by Bruce Schneier" ;
;
