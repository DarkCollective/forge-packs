\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ reedsolomon: Reed-Solomon codes over GF(2^m), m from 2 to 8, with the symbols as bytes. The codeword is the data followed
\ by nsym parity symbols and has the roots beta^(fcr + i) for i below nsym, where beta is the generator of the field (a
\ primitive element). Encoding is the remainder of the data times x^nsym on division by the generator polynomial, decoding
\ is the syndromes, the Berlekamp-Massey locator started from the erasure locator (gf:locator), a Chien search and
\ Forney's formula. Written in FL on the core words and the internal field vocabulary gf.
IN: reedsolomon

\ ---- the code ----

\ The code of a preset or of the given parameters: a record with f (the field of gf), fcr (the first root) and gl (the
\ logarithm to base alpha of the generator beta, which must be coprime with q - 1 for beta to be primitive).
: _code ( preset:str poly:str fcr:int generator:int -- record )
  {
    [ preset "qr" = ] [ { 285 0 1 } ]
    [ preset "ccsds" = ] [ { 391 112 11 } ]
    [ { poly 16 str>int-radix fcr -1 } ]
  } cond :> sp
  sp 0 nth gf:field :> f
  sp 2 nth :> gl0
  gl0 0 < [ generator 0 = [ "the generator must not be 0" fail-range ] when f "log" get generator nth ] [ gl0 ] if :> gl
  gl f "q" get 1 - gcd 1 = not [ "the generator is not a primitive element of the field" fail-range ] when
  { { "f" f } { "fcr" sp 1 nth } { "gl" gl } } >record ;

\ alpha to the power gl * e: the root beta^e.
: _beta ( e:int c:record -- int )
  c "gl" get e * c "f" get gf:alpha-pow ;

\ The data as a list of symbols, checked against the size of the field; n is the length of the codeword.
: _symbols ( data:bytes n:int c:record -- list )
  c "f" get "q" get :> q
  n q 1 - > [ "the codeword is longer than 2^m - 1 symbols" fail-range ] when
  data bytes>list :> d
  d [ q >= ] any? [ "a symbol is beyond the field (the byte is not below 2^m)" fail-range ] when
  d ;

\ A received codeword as a list of symbols; it must be at least as long as the parity.
: _received ( data:bytes nsym:int c:record -- list )
  data len nsym < [ "the data is shorter than the parity" fail-range ] when
  data data len c _symbols ;

\ The generator polynomial: the product of x - beta^(fcr + i), the highest power first.
: _generator ( nsym:int c:record -- list )
  c "f" get :> f
  c "fcr" get :> fcr
  0 nsym range { 1 } [ :> i :> g g { 1 i fcr + c _beta } f gf:poly-mul ] reduce ;

\ The syndromes, one for each root.
: _syn ( cw:list nsym:int c:record -- list )
  c "f" get :> f
  c "fcr" get :> fcr
  0 nsym range [ fcr + c _beta :> x cw x f gf:poly-eval ] map ;

: encode ( data:bytes nsym:int[1..254] preset:choice{custom|qr|ccsds}=custom poly:str="11d" fcr:int[0..255]=0 generator:int[1..255]=2 -- bytes )
  "Reed-Solomon encode, systematic: the data followed by nsym parity symbols (the remainder of the data times x^nsym on division by the generator polynomial, the product of x - beta^(fcr + i) for i below nsym). The symbols are bytes of a field GF(2^m), m from 2 to 8, so each byte must be below 2^m, and the codeword is at most 2^m - 1 long. The field is the primitive polynomial poly (as hex, with the x^m term: 11d is x^8 + x^4 + x^3 + x^2 + 1) with alpha = 2; beta is the generator (a primitive element, alpha itself by default). The preset qr is QR codes and Data Matrix style (poly 11d, fcr 0, generator 2); ccsds is the CCSDS 131.0-B code in the conventional basis (poly 187, fcr 112, beta = alpha^11, which the standard gives with 32 parity symbols and a 255-symbol codeword); it is NOT put into the dual (Berlekamp) basis that the standard sends, so convert the symbols with the standard's table before comparing with a frame on the air. The preset overrides poly, fcr and generator." doc
  "Error correction" category
  preset poly fcr generator _code :> c
  data data len nsym + c _symbols :> d
  d 0 nsym range [ drop 0 ] map cat :> padded
  padded nsym c _generator c "f" get gf:poly-divmod nip :> parity
  data parity list>bytes cat ;

META: encode
  use-when "You want the Reed-Solomon parity symbols for a message (QR code or CCSDS style), or to build a codeword to test a decoder on." ;
  param nsym "The number of parity symbols; the code corrects up to nsym / 2 symbol errors." ;
  param preset "custom takes poly, fcr and generator; qr and ccsds set them." ;
  param poly "The primitive polynomial of the field as hex, the x^m term included (11d for GF(256) of QR codes)." ;
  param fcr "The exponent of the first root of the generator polynomial." ;
  param generator "The primitive element whose powers are the roots; 2 is alpha." ;
  see-also reedsolomon:decode reedsolomon:syndromes bch:encode ;
  link "https://en.wikipedia.org/wiki/Reed%E2%80%93Solomon_error_correction" "Reed-Solomon error correction on Wikipedia" ;
;

: syndromes ( data:bytes nsym:int[1..254] preset:choice{custom|qr|ccsds}=custom poly:str="11d" fcr:int[0..255]=0 generator:int[1..255]=2 -- list )
  "The syndromes of a received codeword (the data and its nsym parity symbols), one for each root of the generator polynomial: the codeword as a polynomial evaluated at beta^(fcr + i). All zero when the codeword is a codeword. The parameters are those of reedsolomon:encode." doc
  "Error correction" category
  preset poly fcr generator _code :> c
  data nsym c _received nsym c _syn ;

META: syndromes
  use-when "You want to know whether a Reed-Solomon codeword is intact, or the syndromes that a decoder works from." ;
  param nsym "The number of parity symbols at the end of the data." ;
  param preset "custom takes poly, fcr and generator; qr and ccsds set them." ;
  param poly "The primitive polynomial of the field as hex." ;
  param fcr "The exponent of the first root of the generator polynomial." ;
  param generator "The primitive element whose powers are the roots." ;
  see-also reedsolomon:decode reedsolomon:encode ;
;

\ ---- decoding ----

\ The erasure locator (lowest power first) times (1 + e x), where e is the locator beta^(n - 1 - p) of one more erasure.
: _grow ( g:list e:int f:record -- list )
  0 g len 1 + range [ :> i i g len < [ g i nth ] [ 0 ] if i 0 > [ g i 1 - nth e f gf:mul ] [ 0 ] if bxor ] map ;

\ The positions p where the locator (lowest power first) is zero at the inverse of beta^(n - 1 - p).
: _roots ( lam:list n:int c:record -- list )
  lam rev :> ld
  c "f" get :> f
  0 n range [ :> p n 1 - p - neg c _beta :> xi ld xi f gf:poly-eval 0 = ] filter ;

\ The formal derivative, lowest power first (in characteristic 2 only the odd powers stay).
: _deriv ( p:list -- list )
  1 p len range [ :> i i 2 mod 1 = [ p i nth ] [ 0 ] if ] map ;

: decode ( data:bytes nsym:int[1..254] preset:choice{custom|qr|ccsds}=custom poly:str="11d" fcr:int[0..255]=0 generator:int[1..255]=2 erasures:str="" -- record )
  "Reed-Solomon decode a received codeword (the data and its nsym parity symbols), correcting up to nsym / 2 wrong symbols, or e errors and f erasures (symbols known to be bad, given as positions counted from 0 at the first byte, separated by white space or commas) as long as 2 e + f is at most nsym. The parameters are those of reedsolomon:encode. A record with message (the corrected data without the parity, bytes), codeword (the corrected codeword, bytes), positions (the positions that were changed, a list, in order) and count (how many). The result is checked by recomputing the syndromes, so it is a codeword; a received word with more errors than that, which the decoder can detect, is E_RANGE (too many errors). Beyond the limit a decoder can also land on another codeword, which no check can tell: a received word with more than nsym / 2 errors may be corrected to the wrong message." doc
  "Error correction" category
  preset poly fcr generator _code :> c
  c "f" get :> f
  data nsym c _received :> cw
  cw len :> n
  erasures util:number-tokens [ str>int ] map :> er
  er [ 0 < ] any? er [ n >= ] any? or [ "an erasure position is outside the codeword" fail-range ] when
  er sort :> ers
  1 ers len range [ :> i ers i nth ers i 1 - nth = ] any? [ "an erasure position is given twice" fail-range ] when
  er len nsym > [ "too many errors: more erasures than parity symbols" fail-range ] when
  cw nsym c _syn :> s
  s [ 0 = ] all? [
    { { "message" data 0 n nsym - slice } { "codeword" data } { "positions" { } } { "count" 0 } } >record
  ] [
    er { 1 } [ :> p :> g g n 1 - p - c _beta f _grow ] reduce :> gam
    s nsym gam f gf:locator :> lam
    lam len 1 - :> deg
    2 deg * er len - nsym > [ "too many errors: the locator is longer than the parity allows" fail-range ] when
    lam n c _roots :> pos
    pos len deg = not [ "too many errors: the locator does not have as many roots as its degree" fail-range ] when
    s lam f gf:poly-mul :> full
    full 0 full len nsym min slice rev :> od
    lam _deriv rev :> dl
    pos [
      :> p
      n 1 - p - :> e
      e neg c _beta :> xi
      od xi f gf:poly-eval :> num
      dl xi f gf:poly-eval :> den
      den 0 = [ "too many errors: the error evaluator is degenerate" fail-range ] when
      num den f gf:div e 1 c "fcr" get - * c _beta f gf:mul
    ] map :> vals
    pos vals zip cw [ :> pr :> acc acc pr 0 nth acc pr 0 nth nth pr 1 nth bxor set-nth ] reduce :> fixed
    fixed nsym c _syn [ 0 = ] all? not [ "too many errors: the corrected word is not a codeword" fail-range ] when
    pos vals zip [ 1 nth 0 <> ] filter [ 0 nth ] map :> changed
    fixed list>bytes :> out
    { { "message" out 0 n nsym - slice } { "codeword" out } { "positions" changed } { "count" changed len } } >record
  ] if ;

META: decode
  use-when "You have a Reed-Solomon codeword (QR, CCSDS style) that may be damaged and want the corrected message, with erasure positions if you know them." ;
  param nsym "The number of parity symbols at the end of the data." ;
  param preset "custom takes poly, fcr and generator; qr and ccsds set them." ;
  param poly "The primitive polynomial of the field as hex." ;
  param fcr "The exponent of the first root of the generator polynomial." ;
  param generator "The primitive element whose powers are the roots." ;
  param erasures "Positions of symbols known to be wrong, counted from 0 at the first byte, separated by spaces or commas." ;
  see-also reedsolomon:encode reedsolomon:syndromes ;
  link "https://en.wikiversity.org/wiki/Reed%E2%80%93Solomon_codes_for_coders" "Reed-Solomon codes for coders on Wikiversity" ;
;
