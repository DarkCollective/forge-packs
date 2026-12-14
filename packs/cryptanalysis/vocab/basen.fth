\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ basen: recover the alphabet of Base-N text whose alphabet is unknown or shuffled. The text is a substitution of the
\ standard Base64, Base32, Base58 or Base85 text, so the symbols stand for values 0 to N - 1 in an unknown order. A crib
\ (a known start of the plaintext, such as the header of a file type) fixes the value of every symbol whose bits it fully
\ determines, and some of the bits of the symbols at its edges. The rest is filled in by consistency (a value belongs to one
\ symbol) and, for text, by what keeps the decoded bytes printable. Written in FL on the core words.
IN: basen

\ ---- the families ----

\ The bits of a symbol of a family, 7 for the families that are not bit aligned (Base58 and Base85): the width of the mask
\ that says which bits of a symbol are known.
: _bits ( fam:str -- int )
  fam { "base64" [ 6 ] "base32" [ 5 ] [ 7 ] } case ;

: _radix ( fam:str -- int )
  fam { "base64" [ 64 ] "base32" [ 32 ] "base58" [ 58 ] [ 85 ] } case ;

\ The built-in cribs: the first bytes of some formats, as hex.
MEMO: _prefixes ( -- record )
  {
    { "json" "7b22" } { "gzip" "1f8b08" } { "mz" "4d5a" } { "elf" "7f454c46" }
    { "png" "89504e470d0a1a0a" } { "pdf" "255044462d" } { "zip" "504b0304" }
  } >record ;

: _prefix-bytes ( nm:str -- bytes )
  _prefixes nm has-key? [ _prefixes nm get hex>bytes ] [ 0 zero-bytes ] if ;

\ Whether a byte is not a byte of ASCII text: 1 for it, 0 for a printable character, tab, line feed and carriage return.
MEMO: _bad ( -- list )
  0 256 range [ :> x x 32 126 between? x 9 = or x 10 = or x 13 = or [ 0 ] [ 1 ] if ] map ;

MEMO: _bad-bytes ( -- bytes )
  _bad list>bytes ;

\ A table for util:symbols>bytes that keeps the digits below 58.
MEMO: _identity ( -- bytes )
  0 256 range [ :> x x 58 < [ x ] [ 255 ] if ] map list>bytes ;

\ ---- the text ----

\ The symbols: without white space and, for the bit aligned families, without the = padding.
: _clean ( data:bytes fam:str -- bytes )
  data [ space? not ] filter bytes>latin1 :> t
  fam "base58" = fam "base85" = or [ t ] [ t [ 61 = ] trim-end ] if latin1>bytes ;

\ How often each of the 256 byte values is in the data.
: _freq ( d:bytes -- list )
  d bytes>latin1 :> t
  0 256 range [ :> c t c cp>str split len 1 - ] map ;

\ ---- what a crib says ----

\ The pins of a crib in the bit aligned families: a list of { symbol-index mask value } for every symbol that the bits of
\ the crib touch. The mask says which bits of the symbol the crib knows and the value holds them.
: _bit-pins ( cb:bytes o:int n:int b:int -- list )
  cb len :> m
  o 8 * :> lo-bit
  lo-bit m 8 * + :> hi-bit
  cb 0 m be-bytes>int :> x
  lo-bit b div hi-bit 1 - b div 1 + n min range [
    :> i
    i b * :> s
    s lo-bit max :> lo
    s b + hi-bit min :> hi
    1 hi lo - shl 1 - :> ones
    s b + hi - :> sh
    { i ones sh shl x hi-bit hi - shr ones band sh shl }
  ] map ;

\ The digits that the two ends of an interval of integers (the end included) have in common, written in nd digits of a radix.
: _digits-of ( v:int radix:int nd:int -- list )
  0 nd range [ :> i v radix nd 1 - i - pow div radix mod ] map ;

: _common ( lo:int hi:int radix:int nd:int -- list )
  lo radix nd _digits-of :> a
  hi radix nd _digits-of :> z
  0 nd range [ :> i a i nth z i nth <> ] find :> k
  k 0 < [ a ] [ a 0 k slice ] if ;

\ Base58: the data is one integer, so only a crib at its start tells the leading digits. The length in bytes is not known: the
\ interval of the integer is taken wide enough for every length that n digits allow.
: _b58-pins ( cb:bytes o:int n:int -- list )
  o 0 <> [ "a Base58 crib must start at offset 0" fail-range ] when
  58 n 1 - pow :> lo-n
  58 n pow 1 - :> hi-n
  lo-n 16 int>str-radix len 1 + 2 div :> l1
  hi-n 16 int>str-radix len 1 + 2 div :> l2
  cb len l1 min :> m
  cb 0 m be-bytes>int :> x
  x 256 l1 m - pow * lo-n max :> lo
  x 1 + 256 l2 m - pow * 1 - hi-n min :> hi
  lo hi > [ "the crib does not fit a Base58 text of this length" fail-range ] when
  lo hi 58 n _common [ :> t :> dg { t 127 dg } ] mapi ;

\ Base85: each group of 5 digits is a 32-bit integer of 4 bytes. The bytes of the crib that start a group give an interval of
\ that integer, and so the leading digits.
: _a85-pins ( cb:bytes o:int n:int -- list )
  cb len :> m
  [
    0 n 5 div range [
      :> g
      g 4 * :> p
      p o >= p o m + < and [
        o m + p - 4 min :> k
        cb p o - k be-bytes>int :> x
        x 256 4 k - pow * :> lo
        x 1 + 256 4 k - pow * 1 - :> hi
        lo hi 85 5 _common [ :> t :> dg { g 5 * t + 127 dg } ] mapi emit-all
      ] when
    ] each
  ] collect ;

\ The state of the pins is a list { masks values clash }: the known bits of each byte value as a symbol, and whether two
\ places gave different bits to one symbol.
: _apply-pins ( st:list d:bytes pins:list -- list )
  pins st [
    :> p :> a
    d p 0 nth nth :> c
    a 0 nth c nth :> m0
    a 1 nth c nth :> v0
    p 1 nth :> mk
    p 2 nth :> vl
    { a 0 nth c m0 mk bor set-nth a 1 nth c v0 vl bor set-nth a 2 nth v0 vl bxor m0 band mk band 0 <> or }
  ] reduce ;

\ ---- deciding the rest ----

\ The values that the symbol c may still have: they agree with its known bits, avoid the bits that text rules out and are
\ not the value of another symbol. The context ctx is { masks values text-masks radix }.
: _cands ( c:int res:list ctx:list -- list )
  0 ctx 3 nth range [
    :> v
    v ctx 0 nth c nth band ctx 1 nth c nth =
    v ctx 2 nth c nth band 0 = and
    res v index-of 0 < and
  ] filter ;

\ The result state rs is { value-of-each-symbol source-of-each-symbol }: the value (-1 while it is not known) and 0 for
\ unknown, 1 for fixed by a crib, 2 for inferred. One pass gives each symbol that has a single candidate left that value.
: _pass ( rs:list ctx:list present:list -- list )
  present rs [
    :> c :> a
    a 0 nth c nth 0 < [
      c a 0 nth ctx _cands :> k
      k len 0 = [ "no value is left for a symbol: the cribs contradict each other" fail-range ] when
      k len 1 = [ { a 0 nth c k 0 nth set-nth a 1 nth c 2 set-nth } ] [ a ] if
    ] [ a ] if
  ] reduce ;

: _propagate ( rs:list ctx:list present:list -- list )
  rs ctx present _pass :> nx
  nx rs = [ rs ] [ nx ctx present recurse ] if ;

\ How many of the bytes that the symbol at position i overlaps are not ASCII text when it has the value v. Only the bytes whose
\ other symbols are all known count.
: _pos-bad ( i:int v:int sv:list b:int -- int )
  sv len b * 8 div :> nb
  i b * :> s
  s 8 div s b + 1 - 8 div 1 + nb min range [
    :> j
    j 8 * b div :> a
    j 8 * 7 + b div :> z
    a z 1 + range [ :> k k i = [ v ] [ sv k nth ] if ] map :> ws
    ws [ 0 < ] any?
    [ 0 ]
    [ ws 0 [ swap 1 b shl * + ] reduce ws len b * j 8 * a b * - - 8 - shr 255 band _bad swap nth ] if
  ] map sum ;

\ Gives the symbol c its value when only one of its candidates keeps every byte it touches printable.
: _assign ( a:list ctx:list d:bytes b:int c:int -- list )
  c a 0 nth ctx _cands :> ks
  d bytes>list [ a 0 nth swap nth ] map :> sv
  0 d len range [ d swap nth c = ] filter :> pos
  ks [ :> v pos [ :> i i v sv b _pos-bad ] map sum 0 = ] filter :> good
  good len 1 = [ { a 0 nth c good 0 nth set-nth a 1 nth c 2 set-nth } ] [ a ] if ;

\ Sweeps over the unknown symbols, the most frequent first, until a sweep changes nothing or k sweeps are done.
: _score ( rs:list ctx:list d:bytes b:int present:list fr:list k:int -- list )
  k 0 = [ rs ] [
    present [ :> c fr c nth neg ] sort-by :> order
    order rs [ :> c :> a a 0 nth c nth 0 < [ a ctx d b c _assign ] [ a ] if ] reduce :> r1
    r1 ctx present _propagate :> r2
    r2 rs = [ rs ] [ r2 ctx d b present fr k 1 - recurse ] if
  ] if ;

\ ---- decoding ----

: _bits-decode ( dg:bytes b:int -- bytes )
  dg len b * :> t
  t 8 div :> nb
  nb 0 = [ 0 zero-bytes ] [ dg 1 b shl digits>int t nb 8 * - shr nb int>be-bytes ] if ;

: _a85-decode ( dg:bytes -- bytes )
  dg len 5 div :> g
  dg len 5 mod :> r
  [
    0 g range [ :> k dg k 5 * k 5 * 5 + slice 85 digits>int 4294967295 band 4 int>be-bytes emit-all ] each
    r 1 > [
      dg g 5 * dg len slice { 84 84 84 84 } list>bytes 0 5 r - slice cat 85 digits>int 4294967295 band 4 int>be-bytes
      0 r 1 - slice emit-all
    ] when
  ] collect-bytes ;

\ The bytes of the symbol values sv (-1, a symbol that is not known, counts as 0).
: _decode ( sv:list fam:str -- bytes )
  sv [ 0 max ] map list>bytes :> dg
  fam {
    "base64" [ dg 6 _bits-decode ]
    "base32" [ dg 5 _bits-decode ]
    "base58" [ dg _identity 58 util:symbols>bytes ]
    [ dg _a85-decode ]
  } case ;

\ The bytes that the symbol at position i affects, as { from to }.
: _affect ( i:int fam:str out:int -- list )
  fam {
    "base64" [ i 6 * 8 div i 6 * 5 + 8 div 1 + out min ]
    "base32" [ i 5 * 8 div i 5 * 4 + 8 div 1 + out min ]
    "base58" [ 0 out ]
    [ i 5 div 4 * dup 4 + out min ]
  } case :> to :> from
  { from to } ;

: _merge ( rs:list -- list )
  rs { } [
    :> r :> a
    a len 0 > [ a last 1 nth r 0 nth >= ] [ false ] if
    [ a 0 a len 1 - slice { a last 0 nth a last 1 nth r 1 nth max } append ]
    [ a r append ] if
  ] reduce ;

\ The symbols of the value list res that have the source s, as text.
: _chars ( cod:list src:list s:int -- str )
  cod [ :> c c 0 >= [ src c nth s = ] [ false ] if ] filter codes>str ;

: _report ( rs:list d:bytes fam:str present:list -- record )
  rs 0 nth :> res
  rs 1 nth :> src
  fam _radix :> r
  d len :> n
  d bytes>list [ res swap nth ] map :> sv
  sv fam _decode :> dec
  0 r range [ res swap index-of ] map :> cod
  cod [ dup 0 < [ drop 63 ] when ] map codes>str :> alpha
  0 r range [ cod swap nth 0 >= ] filter [
    :> v
    cod v nth :> c
    { { "symbol" c cp>str } { "value" v } { "by" src c nth 1 = [ "crib" ] [ "inferred" ] if } } >record
  ] map :> mapping
  0 n range [ sv swap nth 0 < ] filter [ fam dec len _affect ] map _merge :> affected
  sv [ 0 >= ] filter len :> conf
  {
    { "alphabet" alpha }
    { "mapping" mapping }
    { "crib" cod src 1 _chars }
    { "inferred" cod src 2 _chars }
    { "unresolved" present [ res swap nth 0 < ] filter codes>str }
    { "decoded" dec }
    { "affected" affected }
    { "confidence" conf }
    { "printable" dec len dec _bad-bytes translate bytes>list sum - }
    { "symbols" n }
  } >record ;

\ ---- the whole recovery ----

: _solve ( d:bytes fam:str cribs:list text:bool -- record )
  d len :> n
  fam _radix :> r
  fam _bits :> b
  1 b shl 1 - :> full
  d _freq :> fr
  0 256 range [ fr swap nth 0 > ] filter :> present
  present len r > [ "the text has more distinct symbols than the family has" fail-range ] when
  text fam "base64" = fam "base32" = or and :> ascii
  0 256 range [ drop 0 ] map :> zeros
  ascii [
    0 n range zeros [
      :> i :> a
      i b * :> s
      s 7 + 8 div 8 * :> q
      d i nth :> c
      q s b + < [ a c a c nth 1 b 1 - q s - - shl bor set-nth ] [ a ] if
    ] reduce
  ] [ zeros ] if :> tm
  cribs { zeros zeros false } [
    :> cr :> a
    cr 0 nth :> cb
    cr 1 nth :> o
    fam {
      "base64" [ cb o n 6 _bit-pins ]
      "base32" [ cb o n 5 _bit-pins ]
      "base58" [ cb o n _b58-pins ]
      [ cb o n _a85-pins ]
    } case :> pins
    a d pins _apply-pins
  ] reduce :> pst
  pst 2 nth [ "the cribs contradict each other" fail-range ] when
  pst 0 nth :> cm
  pst 1 nth :> cv
  0 256 range [ :> c cv c nth tm c nth band 0 <> ] any?
  [ "the crib is not ASCII text, which the text option expects" fail-range ] when
  { cm cv tm r } :> ctx
  0 256 range [ :> c cm c nth full = [ cv c nth ] [ -1 ] if ] map :> res0
  0 256 range [ :> c cm c nth full = [ 1 ] [ 0 ] if ] map :> src0
  res0 [ -1 > ] filter sort :> sd
  1 sd len range [ :> k sd k nth sd k 1 - nth = ] any?
  [ "two symbols are fixed to one value: the cribs contradict each other" fail-range ] when
  { res0 src0 } ctx present _propagate :> rs1
  ascii [ rs1 ctx d b present fr 3 _score ] [ rs1 ] if :> rs
  rs d fam present _report ;

: _trial ( d:bytes fam:str nm:str crib:bytes o:int text:bool -- record )
  nm _prefix-bytes :> pb
  { } :> c0
  pb len 0 > [ c0 { pb 0 } append ] [ c0 ] if :> c1
  crib len 0 > [ c1 { crib o } append ] [ c1 ] if :> cribs
  d fam cribs text _solve "prefix" nm put ;

: infer ( data:bytes family:choice{base64|base32|base58|base85}=base64 prefix:choice{auto|json|gzip|mz|elf|png|pdf|zip|none}=auto crib:toggle[0..4096]="" offset:int[0..]=0 text:bool=false -- record )
  "Recover the alphabet of Base-N text whose alphabet is unknown or shuffled (a substitution of the standard alphabet). The values of the symbols are pinned by cribs, the known start of the plaintext: a built-in prefix of a file type (json, gzip, mz, elf, png, pdf, zip; auto tries each and keeps the one with the most printable decoded bytes beyond its own crib when text is on, else the one that fixes most symbols, listing every one that fits in candidates; none uses no prefix) at offset 0, and a crib of your own (text or hex) at an offset. Base64 and Base32 symbols are pinned bit by bit, so a symbol at the edge of the crib gets only some of its bits; Base85 uses the groups of 4 bytes that the crib starts and Base58 a crib at offset 0 (the leading digits of the integer). The rest follows by consistency: a symbol that has one value left takes it, and with text on (the plaintext is ASCII text, Base64 and Base32 only) the values that would make a byte non-ASCII are ruled out and the symbols left are given the value that makes the decoded bytes most printable, when one value is clearly the best. A record with alphabet (the symbol of each value, ? for a value that is not known; a ? that is itself a symbol cannot be written), mapping (symbol, value and by: crib or inferred), crib, inferred and unresolved (the symbols of each kind, as text), decoded (the bytes, an unresolved symbol counts as zero bits), affected (the byte ranges from, to that an unresolved symbol touches; for Base58 all of them), confidence (how many symbols of the text have a known value), printable (how many decoded bytes are printable ASCII, tab or line end), symbols (how many symbols the text has), prefix and candidates. More distinct symbols than the family has, a crib that is not at the start for Base58, or cribs that contradict each other, is E_RANGE." doc
  "Analysis" category
  data family _clean :> d
  d len 0 = [ "the text has no symbols" fail-range ] when
  prefix "auto" = [
    _prefixes keys [
      :> nm
      [ d family nm crib offset text _trial ] [ drop false ] try
    ] map [ false <> ] filter :> found
    found len 0 = [ "no built-in prefix fits the text and the crib" fail-range ] when
    found [ :> x x text [ "printable" get x "prefix" get _prefix-bytes len - ] [ "confidence" get ] if neg ] sort-by 0 nth
    "candidates" found [ "prefix" get ] map put
  ] [
    d family prefix crib offset text _trial "candidates" { prefix } put
  ] if ;

META: infer
  use-when "You have Base64, Base32, Base58 or Base85 text with a shuffled alphabet and know how the data starts (a header, a word), and want the alphabet and the data." ;
  param family "The family of the text: base64, base32, base58 or base85." ;
  param prefix "A built-in crib: the start of a file type at offset 0 (auto tries each, none uses only your own crib)." ;
  param crib "A known piece of the plaintext, as text or as bytes; empty for none." ;
  param offset "Where your crib starts in the decoded data, counted in bytes from 0." ;
  param text "The plaintext is ASCII text (Base64 and Base32 only): this rules out values that make a byte non-ASCII and lets printable bytes decide the rest." ;
  see-also basen:apply crib:xor-key base64:decode base32:decode base58:decode base85:decode ;
  link "https://en.wikipedia.org/wiki/Known-plaintext_attack" "Known-plaintext attack on Wikipedia" ;
;

: apply ( data:bytes alphabet:str family:choice{base64|base32|base58|base85}=base64 -- bytes )
  "Decode Base-N text with an alphabet that you give, which may be partial: the character at position v is the symbol of value v and ? marks a value that is not known. A symbol that is not in the alphabet counts as zero bits. White space (and the = padding of Base64 and Base32) is ignored. The alphabet must have as many characters as the family has symbols, 64, 32, 58 or 85, and no character twice (apart from ?), or it is E_RANGE." doc
  "Analysis" category
  family _radix :> r
  alphabet len r <> [ "the alphabet must have as many characters as the family has symbols" fail-range ] when
  alphabet str>codes :> ac
  ac [ 63 <> ] filter sort :> sd
  1 sd len range [ :> k sd k nth sd k 1 - nth = ] any?
  [ "the alphabet has a character twice" fail-range ] when
  0 256 range [ ac swap index-of ] map 63 -1 set-nth :> res
  data family _clean bytes>list [ res swap nth ] map family _decode ;

META: apply
  use-when "You have Base-N text and a guess at its alphabet, full or with ? for the values you do not know, and want the bytes it decodes to." ;
  param alphabet "The symbols in the order of their values 0, 1, 2 and so on; ? where the symbol is not known." ;
  param family "The family of the text: base64, base32, base58 or base85." ;
  see-also basen:infer base64:decode base32:decode base58:decode base85:decode ;
  link "https://en.wikipedia.org/wiki/Substitution_cipher" "Substitution cipher on Wikipedia" ;
;
