\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ lfsr: linear feedback shift registers over GF(2), the building block of many stream ciphers, and their cryptanalysis.
\ A register of L stages whose next bit is the XOR of earlier bits at fixed lags makes the sequence
\ s[n] = XOR of s[n-i] over the exponents i >= 1 of its feedback polynomial (the connection polynomial, 1 + c1 x + ... + cL x^L,
\ written here as text such as `x^4 + x + 1`, the term x^i standing for the lag i). Given 2L bits of such a sequence, the
\ Berlekamp-Massey algorithm finds the shortest register that makes it (its linear complexity L) and so predicts the rest.
\ Bit conventions, for the whole vocabulary: a state is a text of L bits whose first character is the next bit out. In the
\ Fibonacci form the state is s[0] ... s[L-1], the first L bits of the sequence. In the Galois form the first character is the stage that is
\ output; each step shifts the state one place towards the output and, when the bit that left was 1, flips the stage j - 1
\ for every term x^j of the polynomial (as in the Galois LFSR of Wikipedia, whose output obeys the same recurrence).
\ Written in FL on the core words only.
IN: lfsr

\ ---- bits in and out ----

\ The bits of the data as a list of 0 and 1. As text (format text) the characters 0 and 1 with white space ignored, and anything
\ else is E_RANGE; as bytes, eight bits for each byte, the most significant first (msb) or the least significant first (lsb).
: _bits ( data:bytes format:str -- list )
  format "text" = [
    data [ space? not ] filter bytes>list :> chars
    chars [ dup 48 = swap 49 = or ] all? not [ "the text may hold only the characters 0 and 1 and white space" fail-range ] when
    chars [ 48 - ] map
  ] [
    [ data [ :> b 0 8 range [ :> k format "msb" = [ 7 k - ] [ k ] if :> sh b sh shr 1 band emit ] each ] each ] collect
  ] if ;

: _bits>str ( bits:list -- str )
  bits [ 48 + ] map list>bytes bytes>latin1 ;

\ The polynomial as text, the highest term first: x^4 + x + 1.
: _poly-str ( exps:list -- str )
  exps sort rev [ :> e { [ e 0 = ] [ "1" ] [ e 1 = ] [ "x" ] [ "x^" e int>str cat ] } cond ] map " + " join ;

\ The exponents of a polynomial written as text: terms 1, x and x^k, joined by +, case and white space ignored. The constant
\ term 1 must be there and no term may be repeated.
: _parse-poly ( text:str -- list )
  text lower strip-space "+" split :> terms
  terms [
    :> t
    {
      [ t "1" = ] [ 0 ]
      [ t "x" = ] [ 1 ]
      [ t "x^" starts-with? t len 2 > and t 2 t len slice str>bytes [ dec-digit? ] all? and ] [ t 2 t len slice str>int ]
      [ "a polynomial term must be 1, x or x^k" fail-range 0 ]
    } cond
  ] map :> exps
  exps [ 0 = ] any? not [ "the polynomial needs the constant term 1" fail-range ] when
  exps [ :> e exps [ e = ] filter len 1 > ] any? [ "a term of the polynomial is repeated" fail-range ] when
  exps ;

\ ---- Berlekamp-Massey ----

\ The coefficient lists c and b added, b moved up by m places.
: _add-shift ( c:list b:list m:int -- list )
  0 c len range [ :> j j m >= [ c j nth b j m - nth bxor ] [ c j nth ] if ] map ;

\ The connection polynomial of the shortest register that makes the bits: a record with length and coefficients (c0 = 1 first,
\ L + 1 of them).
: _bm ( s:list -- record )
  s len :> n
  0 n 1 + range [ 0 = [ 1 ] [ 0 ] if ] map :> unit
  0 n range { unit unit 0 1 } [
    :> i :> st
    st 0 nth :> c
    st 1 nth :> b
    st 2 nth :> l
    st 3 nth :> m
    1 l 1 + range [ :> j c j nth s i j - nth band ] map s i nth [ bxor ] reduce :> d
    {
      [ d 0 = ] [ { c b l m 1 + } ]
      [ l 2 * i <= ] [ { c b m _add-shift c i 1 + l - 1 } ]
      [ { c b m _add-shift b l m 1 + } ]
    } cond
  ] reduce :> r
  { { "length" r 2 nth } { "coefficients" r 0 nth 0 r 2 nth 1 + slice } } >record ;

: _terms ( coefficients:list -- list )
  0 coefficients len range [ :> j coefficients j nth 1 = ] filter ;

: berlekamp-massey ( bits:bytes format:choice{text|msb|lsb}="text" -- record )
  "The shortest linear feedback shift register that makes a bit sequence, by the Berlekamp-Massey algorithm. The bits are the characters 0 and 1 of the text with white space ignored (format text), or the bits of the bytes, the most significant bit of each byte first (msb) or the least significant first (lsb). A record with length (the linear complexity L, the length of the register), polynomial (the connection polynomial as text such as x^5 + x^3 + 1, the term x^i standing for s[n] = s[n-i] XOR ..., in the form that lfsr:keystream takes) and coefficients (the list 1, c1, ... cL, lowest power first). The register is certain only when the sequence has at least 2L bits; recover tells whether it is. No bits, or anything else in the text than 0, 1 and white space, is E_RANGE. At most 4096 bits." doc
  "Analysis" category
  bits format _bits :> s
  s len 0 = [ "no bits" fail-range ] when
  s len 4096 > [ "at most 4096 bits" fail-range ] when
  s _bm :> r
  r "coefficients" get :> co
  { { "length" r "length" get } { "polynomial" co _terms _poly-str } { "coefficients" co } } >record ;

META: berlekamp-massey
  use-when "You have the output bits of a linear feedback shift register, or a stream with such a part, and want its length and feedback polynomial (the linear complexity)." ;
  param format "How the data is read: text of the characters 0 and 1, or bytes with the most significant bit first (msb) or the least significant first (lsb)." ;
  see-also lfsr:recover lfsr:keystream ;
  link "https://en.wikipedia.org/wiki/Berlekamp%E2%80%93Massey_algorithm" "Berlekamp-Massey algorithm on Wikipedia" ;
  link "https://en.wikipedia.org/wiki/Linear-feedback_shift_register" "Linear-feedback shift register on Wikipedia" ;
;

\ ---- generating ----

\ n bits of the Fibonacci register with the feedback lags lags (each from 1 to the length) from the state (a list of the first
\ L bits), the first bit out being the first of the state.
: _fibonacci ( lags:list state:list n:int -- list )
  state len :> l
  lags [ l swap - ] map :> idx
  [
    0 n range state [
      drop
      :> w
      w 0 nth emit
      idx [ w swap nth ] map 0 [ bxor ] reduce :> nb
      w 1 l slice { nb } cat
    ] reduce drop
  ] collect ;

\ The same for the Galois register: the stage 0 is out, and when it was 1 the stage j - 1 is flipped for each lag j.
: _galois ( lags:list state:list n:int -- list )
  state len :> l
  0 l range [ :> j lags [ j 1 + = ] any? [ 1 ] [ 0 ] if ] map :> mask
  [
    0 n range state [
      drop
      :> w
      w 0 nth :> o
      o emit
      w 1 l slice { 0 } cat :> sh
      0 l range [ :> j sh j nth mask j nth o band bxor ] map
    ] reduce drop
  ] collect ;

: keystream ( poly:str state:str n:int[1..65536]=64 form:choice{fibonacci|galois}="fibonacci" -- str )
  "n output bits of a linear feedback shift register, as a text of 0 and 1. The feedback polynomial is text such as x^4 + x + 1 (terms 1, x and x^k joined by +; the constant term 1 is needed, and the degree L is the length of the register). The state is a text of L bits (0 and 1, white space ignored), whose first character is the next bit out. In the Fibonacci form (the default) the state is the first L bits of the sequence and each later bit is the XOR of the bits at the lags i for the terms x^i: x^4 + x + 1 gives s[n] = s[n-1] XOR s[n-4]. In the Galois form the first character of the state is the stage that is output; each step shifts the state one place towards the output and, if the bit that left was 1, flips the stage j - 1 for every term x^j of the polynomial; the output obeys the same recurrence as the Fibonacci form of the same polynomial, from another state. A polynomial of degree 0 or one that does not parse, a state that is not L bits, are E_RANGE." doc
  "Analysis" category
  poly _parse-poly :> exps
  exps 0 [ max ] reduce :> l
  l 1 < [ "the polynomial needs degree at least 1" fail-range ] when
  state str>bytes "text" _bits :> st
  st len l = not [ "the state needs one bit for each stage of the register" fail-range ] when
  exps [ 1 >= ] filter :> lags
  form "galois" = [ lags st n _galois ] [ lags st n _fibonacci ] if _bits>str ;

META: keystream
  use-when "You know or guess the feedback polynomial and state of a linear feedback shift register and want the bits it produces." ;
  param state "The initial state: L bits, the first of them the next bit out. White space is ignored." ;
  param n "How many bits to produce." ;
  param form "Fibonacci (the feedback is the XOR of earlier output bits) or Galois (the output flips stages of the register)." ;
  see-also lfsr:recover lfsr:berlekamp-massey ;
  link "https://en.wikipedia.org/wiki/Linear-feedback_shift_register" "Linear-feedback shift register on Wikipedia" ;
;

\ ---- recovering ----

: recover ( bits:bytes format:choice{text|msb|lsb}="text" -- record )
  "The shortest linear feedback shift register that reproduces the bits, and the state that starts it. It is found by the Berlekamp-Massey algorithm and checked by running the Fibonacci register from that state, which must give the bits again. A record with length (L), polynomial (text, as lfsr:keystream takes it), coefficients, state (the first L bits as text), bits (how many were given), unique (true when there are at least 2L bits, so that no other register of the same length makes them) and verified (true when the regenerated bits equal the given ones, which they always do unless there is a fault). Read the bits as in berlekamp-massey. Predict the next bits with lfsr:keystream and a larger n. No bits, or more than 4096, is E_RANGE." doc
  "Analysis" category
  bits format _bits :> s
  s len 0 = [ "no bits" fail-range ] when
  s len 4096 > [ "at most 4096 bits" fail-range ] when
  s _bm :> r
  r "length" get :> l
  r "coefficients" get :> co
  co _terms :> exps
  s 0 l slice :> st
  l 0 = [ s [ 0 = ] all? ] [ exps [ 1 >= ] filter st s len _fibonacci s = ] if :> ok
  {
    { "length" l }
    { "polynomial" exps _poly-str }
    { "coefficients" co }
    { "state" st _bits>str }
    { "bits" s len }
    { "unique" s len 2 l * >= }
    { "verified" ok }
  } >record ;

META: recover
  use-when "You have output bits of a linear feedback shift register and want the polynomial and the state that reproduce them and continue them." ;
  param format "How the data is read: text of the characters 0 and 1, or bytes with the most significant bit first (msb) or the least significant first (lsb)." ;
  see-also lfsr:berlekamp-massey lfsr:keystream ;
  link "https://en.wikipedia.org/wiki/Berlekamp%E2%80%93Massey_algorithm" "Berlekamp-Massey algorithm on Wikipedia" ;
;
