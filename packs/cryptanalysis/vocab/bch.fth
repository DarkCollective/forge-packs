\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ bch: binary BCH codes of length up to 255 (primitive, narrow sense). The message of k bits, written most significant bit
\ first and padded with zeros at the end to whole bytes, is encoded to a systematic codeword of n bits: the message followed by
\ the n - k check bits, the remainder of the message times x^(n-k) on division by the generator polynomial g(x). The
\ generator is the product of the minimal polynomials of alpha^1 to alpha^2t in GF(2^m), or one given; decoding takes the
\ syndromes, the Berlekamp-Massey locator of the internal vocabulary gf, and a Chien search. Written in FL on the core words
\ and gf.
IN: bch

\ ---- the code ----

\ The polynomial g as a list of coefficients, the highest power first, from the bits of the integer.
: _bits>poly ( g:int -- list )
  g 2 int>str-radix str>codes [ 48 - ] map ;

\ The generator polynomial of the code that corrects t errors, as an integer: the product of x + alpha^e over the
\ exponents e of the cyclotomic cosets of 1 to 2t.
: _design ( t:int f:record -- int )
  f "q" get 1 - :> full
  f "m" get :> m
  1 2 t * 1 + range { } [
    :> i :> es
    0 m range es [ :> s :> acc i 1 s shl * full mod :> e acc e contains? [ acc ] [ acc e append ] if ] reduce
  ] reduce :> roots
  roots { 1 } [ :> e :> g g { 1 e f gf:alpha-pow } f gf:poly-mul ] reduce
  0 [ swap 2 * + ] reduce ;

\ The code: a record with f (the field), t, n (the length), g (the generator as an integer) and k (the message length).
: _code ( preset:str t:int poly:str generator:str length:int -- record )
  {
    [ preset "15-7" = ] [ { 19 2 15 } ]
    [ preset "15-5" = ] [ { 19 3 15 } ]
    [ preset "31-21" = ] [ { 37 2 31 } ]
    [ preset "63-51" = ] [ { 67 2 63 } ]
    [ preset "255-239" = ] [ { 285 2 255 } ]
    [ { poly 16 str>int-radix t length } ]
  } cond :> sp
  sp 0 nth gf:field :> f
  sp 1 nth :> tt
  f "q" get 1 - :> full
  sp 2 nth :> n0
  n0 0 = [ full ] [ n0 ] if :> n
  n full > [ "the length is more than 2^m - 1" fail-range ] when
  generator len 0 = [ tt f _design ] [ generator 16 str>int-radix ] if :> g
  g _bits>poly :> gp
  gp len 1 - :> deg
  deg n >= g 2 mod 0 = or [
    "the generator polynomial must have degree below the length and the constant term 1" fail-range
  ] when
  1 2 tt * 1 + range [ f gf:alpha-pow gp swap f gf:poly-eval 0 = ] all?
  [ ] [ "the generator polynomial does not have alpha^1 to alpha^2t as roots" fail-range ] if
  { { "f" f } { "t" tt } { "n" n } { "g" g } { "k" n deg - } } >record ;

\ The remainder of v on division by g, as polynomials over GF(2) held in integers.
: _mod ( v:int g:int -- int )
  g 2 int>str-radix len 1 - :> dg
  v 2 int>str-radix len :> bits
  dg bits range rev v [ :> i :> acc acc i shr 1 band 1 = [ acc g i dg - shl bxor ] [ acc ] if ] reduce ;

\ The first n bits of the data as an integer; the data must be the n bits padded with zero bits to whole bytes.
: _unpack ( data:bytes n:int -- int )
  data len :> nb
  n 7 + 8 div nb = not [
    "the data must be the bits padded with zeros to whole bytes: " n 7 + 8 div int>str cat " bytes for this code" cat
    fail-range
  ] when
  data 0 nb be-bytes>int :> v
  nb 8 * n - :> pad
  v 1 pad shl 1 - band 0 <> [ "the unused bits at the end of the last byte must be 0" fail-range ] when
  v pad shr ;

\ The n bits of v, padded with zero bits at the end to whole bytes.
: _pack ( v:int n:int -- bytes )
  n 7 + 8 div :> nb
  v nb 8 * n - shl nb int>be-bytes ;

: encode ( data:bytes preset:choice{custom|15-7|15-5|31-21|63-51|255-239}="15-7" t:int[1..60]=2 poly:str="13" generator:str="" length:int[0..255]=0 -- bytes )
  "Binary BCH encode, systematic. The data is the k message bits, most significant first, padded with zero bits at the end to whole bytes (k = 7 for the (15,7) code is one byte, the bits in the high end of it). The result is the n codeword bits in the same way: the message followed by the n - k check bits, the remainder of the message times x^(n-k) on division by the generator polynomial. The presets 15-7, 15-5, 31-21, 63-51 and 255-239 are (n,k) of primitive narrow-sense codes of correcting capacity t = 2, 3, 2, 2 and 2. custom builds the code of the field poly (hex, the primitive polynomial with its x^m term, 13 is x^4 + x + 1) and t, with the generator polynomial the product of the minimal polynomials of alpha^1 to alpha^2t, or the one given as hex bits (g(x) = x^8 + x^7 + x^6 + x^4 + 1 is 1d1) when it has those roots; a length below 2^m - 1 (0 for the full length) is a shortened code. The preset overrides the other parameters." doc
  "Error correction" category
  preset t poly generator length _code :> c
  c "k" get :> k
  c "n" get :> n
  data k _unpack :> msg
  msg n k - shl :> shifted
  shifted shifted c "g" get _mod bor n _pack ;

META: encode
  use-when "You want the check bits of a binary BCH code (15,7), (31,21) and the like, or a codeword to test a decoder on." ;
  param preset "A standard (n,k) code, or custom to give the field, t and perhaps the generator." ;
  param t "The number of bit errors the custom code corrects." ;
  param poly "The primitive polynomial of the field GF(2^m) as hex, for custom." ;
  param generator "The generator polynomial as hex bits, for custom; empty to build it from t." ;
  param length "The code length n for custom; 0 for 2^m - 1, a smaller one for a shortened code." ;
  see-also bch:decode ;
  link "https://en.wikipedia.org/wiki/BCH_code" "BCH code on Wikipedia" ;
;

: decode ( data:bytes preset:choice{custom|15-7|15-5|31-21|63-51|255-239}="15-7" t:int[1..60]=2 poly:str="13" generator:str="" length:int[0..255]=0 -- record )
  "Binary BCH decode a received word of n bits (as bytes, padded with zero bits at the end), correcting up to t bit errors. The parameters are those of bch:encode. A record with message (the corrected k message bits, padded in the same way, bytes), codeword (the corrected n bits, bytes), positions (the bit positions that were flipped, counted from 0 at the first bit, a list in order) and count. It does the Berlekamp-Massey algorithm on the 2t syndromes and a Chien search; more than t errors that it can detect (a locator of too high degree, or without as many roots in the codeword as its degree, or a result that is no codeword) is E_RANGE. More than t errors can also be corrected to a different codeword, which no decoder can tell from t errors." doc
  "Error correction" category
  preset t poly generator length _code :> c
  c "f" get :> f
  c "t" get :> tt
  c "n" get :> n
  c "k" get :> k
  c "g" get :> g
  data n _unpack :> r
  0 n range [ r swap shr 1 band 1 = ] filter :> ds
  1 2 tt * 1 + range [ :> j ds [ j * f gf:alpha-pow ] map 0 [ bxor ] reduce ] map :> s
  s [ 0 = ] all? [
    { { "message" data n _unpack n k - shr k _pack } { "codeword" data } { "positions" { } } { "count" 0 } } >record
  ] [
    s 2 tt * { 1 } f gf:locator :> lam
    lam len 1 - :> deg
    deg tt > [ "too many errors: the error locator has a degree above t" fail-range ] when
    lam rev :> ld
    0 n range [ :> d d neg f gf:alpha-pow :> xi ld xi f gf:poly-eval 0 = ] filter :> flips
    flips len deg = not [
      "too many errors: the error locator does not have as many roots as its degree" fail-range
    ] when
    flips r [ 1 swap shl bxor ] reduce :> fixed
    fixed g _mod 0 = not [ "too many errors: the corrected word is not a codeword" fail-range ] when
    flips [ n 1 - swap - ] map sort :> where
    {
      { "message" fixed n k - shr k _pack } { "codeword" fixed n _pack }
      { "positions" where } { "count" where len }
    } >record
  ] if ;

META: decode
  use-when "You have a binary BCH codeword that may have bit errors and want the corrected message and the error positions." ;
  param preset "A standard (n,k) code, or custom to give the field, t and perhaps the generator." ;
  param t "The number of bit errors the custom code corrects." ;
  param poly "The primitive polynomial of the field GF(2^m) as hex, for custom." ;
  param generator "The generator polynomial as hex bits, for custom; empty to build it from t." ;
  param length "The code length n for custom; 0 for 2^m - 1, a smaller one for a shortened code." ;
  see-also bch:encode ;
  link "https://en.wikipedia.org/wiki/BCH_code" "BCH code on Wikipedia" ;
;
