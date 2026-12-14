\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ crib: recover the key of a simple cipher from a known plaintext (a crib) or from the language of the plaintext. A repeating
\ XOR key from a crib and where it stands; a repeating XOR key by the byte frequencies of English (the key length from
\ keylength:estimate, then each column as a single-byte XOR); the map c = a x + b mod 256 from known pairs of bytes; and
\ the multiplier, increment and modulus of a linear congruential generator from consecutive outputs. Written in FL on the
\ core words, arith:mod-inverse and util:number-tokens; the shared helpers are in the internal vocabulary cautil.
IN: crib

\ ---- repeating XOR from a crib ----

\ The smallest period of the bytes: the least p from 1 up to the length with the byte at i equal to the byte at i + p
\ wherever both exist. Only periods up to half the length are tried, the length itself is the last resort.
: _period ( ks:bytes -- int )
  ks len :> m
  1 m 2 div 1 + range [ :> p ks 0 m p - slice ks p m slice = ] find :> i
  i 0 < [ m ] [ i 1 + ] if ;

: xor-key ( data:bytes crib:toggle[1..4096] offset:int[0..]=0 -- record )
  "The repeating XOR key, from a known piece of the plaintext. The crib is XOR-ed with the data at the offset, which gives the key stream of that stretch; the smallest period of the stream is the key length, and the key is the stream put in the order that starts at the first byte of the data. A record with key (bytes), period, keystream (the stretch, as bytes) and confirmed (true when the crib is at least twice as long as the period, so that the period is seen to repeat; otherwise the key may be longer than the crib and only the period of the stretch is known). A crib that does not fit in the data at the offset is E_RANGE." doc
  "Analysis" category
  crib len :> m
  offset m + data len > [ "the crib does not fit in the data at that offset" fail-range ] when
  data offset offset m + slice crib bxor :> ks
  ks _period :> p
  0 p range [ offset - p mod ks swap nth ] map list>bytes :> key
  { { "key" key } { "period" p } { "keystream" ks } { "confirmed" m p 2 * >= } } >record ;

META: xor-key
  use-when "You know a piece of the plaintext of a repeating-key XOR (a file header, a word) and where it stands, and want the key and its length." ;
  param crib "The known plaintext, as text or as bytes." ;
  param offset "Where the crib starts in the data, counted in bytes from 0." ;
  see-also crib:repeating-xor-solve bits:xor bits:xor-brute ;
  link "https://en.wikipedia.org/wiki/Known-plaintext_attack" "Known-plaintext attack on Wikipedia" ;
;

\ ---- repeating XOR by English frequencies ----

\ The score of every byte value as a byte of English text, from 0 to 255: the frequency of a letter (the table of
\ analysis, upper and lower case together, scaled so that e is 127), 200 for the space, a little for the common
\ punctuation, the digits and the line end, 2 for the other printable characters and 0 for everything else. The scores
\ are non-negative so that a list of them is a byte string.
MEMO: _scores ( -- bytes )
  { 82 15 28 43 127 22 20 61 70 2 8 40 24 67 75 19 1 60 63 91 28 10 24 2 20 1 } :> letters
  0 256 range [
    :> b
    {
      [ b 97 122 between? ] [ letters b 97 - nth ]
      [ b 65 90 between? ] [ letters b 65 - nth ]
      [ b 32 = ] [ 200 ]
      [ { 46 44 39 34 45 33 63 58 59 40 41 } b index-of 0 >= ] [ 10 ]
      [ b 10 = b 9 = or b 13 = or ] [ 5 ]
      [ b 48 57 between? ] [ 8 ]
      [ b 33 126 between? ] [ 2 ]
      [ 0 ]
    } cond
  ] map list>bytes ;

\ For each of the 8 bits, the table that turns a byte into 1 when it has that bit and 0 when it has not.
MEMO: _planes ( -- list )
  0 8 range [ :> bit 0 256 range [ bit shr 1 band ] map list>bytes ] map ;

\ The sum of the bytes, got as the sum over the 8 bits of 2^bit times the number of bytes that have the bit, which is
\ 8 counts of a character in a string rather than a step for each byte.
: _total ( b:bytes -- int )
  _planes :> planes
  0 8 range [ :> bit b planes bit nth translate bytes>latin1 "\x01" split len 1 - bit shl ] map sum ;

\ The single byte that, XOR-ed with each byte of the column, gives the most English text; the least such byte when
\ several score the same.
: _best-byte ( col:bytes -- int )
  _scores :> table
  0 256 range [ :> c col c 1 int>be-bytes bxor table translate _total ] map :> totals
  totals 0 [ max ] reduce :> best
  totals best index-of ;

: repeating-xor-solve ( data:bytes max-length:int[2..256]=40 key-length:int[0..256]=0 -- record )
  "Solve a repeating-key XOR on the language of the plaintext, taken to be English. The key length is key-length, or, when that is 0, the best length from 2 to max-length that keylength:estimate gives. Each column of the data (every key-length-th byte) is a single-byte XOR; its key byte is the one whose result scores best against the byte frequencies of English (letters, the space and the common punctuation). A record with key-length, key (bytes) and plaintext (bytes). It needs enough text: some 20 bytes of plaintext for each byte of the key. For a key of 1 or 2 bytes with a word to look for, bits:xor-brute lists every candidate. A key length that is longer than the data is E_RANGE." doc
  "Analysis" category
  key-length 0 = [ data max-length 1 false keylength:estimate 0 nth "length" get ] [ key-length ] if :> k
  k data len > [ "the key is longer than the data" fail-range ] when
  0 k range [ :> j data k j cautil:column _best-byte ] map list>bytes :> key
  { { "key-length" k } { "key" key } { "plaintext" data key bxor } } >record ;

META: repeating-xor-solve
  use-when "You have a long ciphertext that is English text XOR-ed with a repeating key of unknown length and want the key and the plaintext, with no crib." ;
  param max-length "The longest key length to look for when key-length is 0." ;
  param key-length "The key length, when it is known; 0 to find it." ;
  see-also bits:xor-brute crib:xor-key keylength:estimate ;
  link "https://cryptopals.com/sets/1/challenges/6" "Cryptopals set 1 challenge 6" ;
  link "https://en.wikipedia.org/wiki/XOR_cipher" "XOR cipher on Wikipedia" ;
;

\ ---- the affine map of a byte ----

\ The value x modulo 256 as an int from 0 to 255.
: _m256 ( x:int -- int )
  x 256 mod ;

\ Whether c = a x + b mod 256 holds for every pair of the two lists.
: _fits? ( xs:list ys:list a:int b:int -- bool )
  xs ys zip [ :> p p 0 nth a * b + 256 mod p 1 nth = ] all? ;

: affine-byte ( data:bytes plain:toggle[2..] cipher:toggle[2..] -- record )
  "Solve the map c = a x + b mod 256 of a byte x, from known pairs of plain and cipher bytes (the two parameters, the same length, at least two bytes), and undo it on the data. a must be odd, or the map would not be one to one. The multiplier is found from the pair that differs by an odd amount, with the modular inverse of arith:mod-inverse. A record with multiplier, increment, inverse (the multiplier of the way back, x = inverse (c - b)) and plaintext (the data taken as cipher bytes and mapped back, as bytes). When no solution fits the pairs, or when the pairs leave more than one (all the plain bytes differ by even amounts, so a is known only up to 128), it is E_RANGE." doc
  "Analysis" category
  plain len cipher len <> [ "plain and cipher must be the same length" fail-range ] when
  plain bytes>list :> xs
  cipher bytes>list :> ys
  xs 0 nth :> x0
  ys 0 nth :> y0
  xs [ x0 - 2 mod 1 = ] find :> i
  i 0 < [
    1 256 range [ 2 mod 1 = ] filter [ :> a xs ys a y0 a x0 * - _m256 _fits? ] filter len :> count
    count 0 = [ "no map c = a x + b mod 256 fits the pairs" fail-range ] [
      "the pairs fit more than one map: all the plain bytes differ by even amounts, give a pair that differs by an odd amount" fail-range
    ] if
  ] when
  xs i nth x0 - _m256 :> dx
  ys i nth y0 - _m256 :> dc
  dc dx int>str "256" arith:mod-inverse str>int * _m256 :> a
  a 2 mod 0 = [ "the multiplier is even, so the map is not one to one" fail-range ] when
  y0 a x0 * - _m256 :> b
  xs ys a b _fits? not [ "no map c = a x + b mod 256 fits the pairs" fail-range ] when
  a int>str "256" arith:mod-inverse str>int :> inv
  { { "multiplier" a } { "increment" b } { "inverse" inv } { "plaintext" data [ b - inv * _m256 ] map } } >record ;

META: affine-byte
  use-when "You know some bytes of plaintext and their ciphertext under a byte map c = a x + b mod 256 and want a, b and the plaintext of the rest." ;
  param plain "The known plain bytes, as text or as bytes." ;
  param cipher "The cipher bytes of the same positions, as bytes or as text." ;
  see-also arith:mod-inverse arith:ext-gcd crib:xor-key ;
  link "https://en.wikipedia.org/wiki/Affine_cipher" "Affine cipher on Wikipedia" ;
;

\ ---- a linear congruential generator ----

\ The integers of a text, separated by white space or commas.
: _ints ( text:str -- list )
  text util:number-tokens [ str>int ] map ;

\ The differences of consecutive items of a list of integers.
: _diffs ( s:list -- list )
  s 0 s len 1 - slice s 1 s len slice zip [ :> p p 1 nth p 0 nth - ] map ;

\ The inverse of x modulo m, for x and m with no common factor.
: _inverse ( x:int m:int -- int )
  x m mod int>str m int>str arith:mod-inverse str>int ;

\ The generator that a list of outputs and a known modulus give: the multiplier from two consecutive differences, one of
\ which has no common factor with the modulus (t1 = a t0 mod m), the increment from the first two outputs, and a check
\ of the whole list against them.
: _lcg-known ( s:list m:int -- record )
  s len 3 < [ "at least three outputs are needed" fail-range ] when
  m 2 < [ "the modulus must be at least 2" fail-range ] when
  s [ :> v v 0 < v m >= or ] any? [ "an output is outside 0 to the modulus minus 1" fail-range ] when
  s _diffs :> t
  0 t len 1 - range [ t swap nth m gcd 1 = ] find :> i
  i 0 < [ "no difference of two outputs is free of a common factor with the modulus, so the multiplier is not fixed: give more outputs" fail-range ] when
  t i 1 + nth t i nth m _inverse * m mod :> a
  s 1 nth s 0 nth a * - m mod :> c
  s 0 s len 1 - slice s 1 s len slice zip [ :> p p 0 nth a * c + m mod p 1 nth = ] all?
  [ ] [ "the outputs are not those of a linear congruential generator with this modulus (with an unknown modulus: or there are too few of them)" fail-range ] if
  { { "modulus" m } { "multiplier" a } { "increment" c } { "next" s last a * c + m mod } } >record ;

: lcg ( data:str modulus:str="" -- record )
  "The multiplier, increment and modulus of a linear congruential generator, x(n+1) = a x(n) + c mod m, from consecutive outputs written as decimal integers separated by white space or commas (the first output is x(0)). With a modulus given, it is the multiplier from two differences that are free of a common factor with the modulus, and the increment from the first outputs. With the modulus empty it is found first: the differences t of consecutive outputs satisfy t(n+2) t(n) - t(n+1)^2 = 0 mod m, so m divides every such determinant and is their greatest common divisor, given enough outputs (about 6 or more; with too few it is a multiple of m or nothing). The result is checked against every output. A record with modulus, multiplier, increment and next (the output that follows the last one). Outputs that fit no generator, too few outputs, or an output outside 0 to m - 1 are E_RANGE." doc
  "Analysis" category
  data _ints :> s
  modulus len 0 = [
    s len 4 < [ "at least four outputs are needed to find the modulus" fail-range ] when
    s _diffs :> t
    0 t len 2 - range [ :> i t i 2 + nth t i nth * t i 1 + nth dup * - ] map 0 [ gcd ] reduce :> g
    g s 0 [ max ] reduce <= [ "the outputs do not give a modulus above them: give more outputs" fail-range ] when
    s g _lcg-known
  ] [ s modulus str>int _lcg-known ] if ;

META: lcg
  use-when "You have consecutive outputs of a linear congruential random number generator and want its multiplier, increment and modulus, to predict the next outputs." ;
  param modulus "The modulus, as a decimal number, when it is known; empty to find it from the outputs." ;
  see-also arith:mod-inverse arith:ext-gcd crib:affine-byte ;
  link "https://en.wikipedia.org/wiki/Linear_congruential_generator" "Linear congruential generator on Wikipedia" ;
;
