\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ ion: Amazon Ion 1.0 binary (version marker E0 01 00 EA) decoded to JSON, in the spirit of Ion's own down-conversion
\ to JSON. Decoding only. All FL: one recursive word (_value) reads a value of any type; the containers are collected,
\ so the cost is linear. Every length is compared with the bytes that remain and is never used to allocate. The symbol
\ tables are handled as the Ion specification says, as far as no catalog is available: the system symbol table, the local
\ symbol tables of the stream (symbols, and imports of the previous table), a version marker in the middle of the stream
\ (which resets the table), and imports of shared tables, which cannot be resolved: an import with a max_id gives that
\ many symbols of unknown text ($N), one without a max_id is E_COERCE. Nesting deeper than 64 levels, a malformed value,
\ a symbol id outside its table, a repeated field name in a struct and the like are E_COERCE with the offset.
IN: ion

USING: json base64 ;

\ ---- errors and bounds ----

: _fail ( why:str at:int -- )
  "invalid Ion data: " why cat " at offset " cat at int>str cat fail-coerce ;

: _max-depth ( -- int )
  64 ;

: _max-symbols ( -- int )
  100000 ;

: _deeper ( depth:int p:int -- )
  depth _max-depth > [ "nesting is deeper than " _max-depth int>str cat " levels" cat p _fail ] when ;

\ The system symbol table of Ion 1.0: symbol ids 1 to 9. Unknown text is false.
MEMO: _system ( -- list )
  { "$ion" "$ion_1_0" "$ion_symbol_table" "name" "version" "imports" "symbols" "max_id" "$ion_shared_symbol_table" } ;

\ The text of symbol id sid in the table: "$0" for the symbol zero, "$N" for a symbol whose text is unknown, E_COERCE for
\ an id beyond the table.
: _sym-text ( tab:list sid:int at:int -- str )
  sid 0 = [ "$0" exit ] when
  sid tab len > [
    "the symbol id " sid int>str cat " is not in the symbol table, which has " cat tab len int>str cat " symbols" cat
    at _fail ] when
  tab sid 1 - nth :> t
  t type "str" = [ t ] [ "$" sid int>str cat ] if ;

\ ---- the basic fields ----

\ A VarUInt at p: seven bits a byte, big-endian, the last byte has its top bit set. The value and the offset after it.
: _varuint ( d:bytes p:int lim:int -- int int )
  p lim >= [ "a VarUInt is cut short" p _fail ] when
  d p p 10 + lim min slice :> w
  w [ 127 > ] find :> i
  i 0 < [
    w len 10 >= [ "a VarUInt is longer than 10 bytes" p _fail ] [ "a VarUInt is cut short" p _fail ] if
  ] when
  w 0 i 1 + slice 0 [ swap 7 shl swap 127 band + ] reduce p i + 1 + ;

\ A VarInt at p (a sign bit and six bits in the first byte, then seven bits a byte): the magnitude, whether the sign is
\ set (so that -0 can be told from 0), and the offset after it.
: _varint ( d:bytes p:int lim:int -- int bool int )
  p lim >= [ "a VarInt is cut short" p _fail ] when
  d p p 10 + lim min slice :> w
  w [ 127 > ] find :> i
  i 0 < [
    w len 10 >= [ "a VarInt is longer than 10 bytes" p _fail ] [ "a VarInt is cut short" p _fail ] if
  ] when
  w 1 i 1 + slice w 0 nth 63 band [ swap 7 shl swap 127 band + ] reduce
  w 0 nth 64 band 0 <> p i + 1 + ;

\ A sign and magnitude Int in the bytes from p to q: the magnitude and whether the sign is set. No bytes is 0.
: _sm-int ( d:bytes p:int q:int -- int bool )
  q p <= [ 0 false exit ] when
  d p nth 128 band 0 <> :> neg?
  d p q p - be-bytes>int 1 q p - 8 * 1 - shl 1 - band neg? ;

\ The bytes as text; E_COERCE when they are not UTF-8.
: _text ( b:bytes at:int -- str )
  [ b bytes>str ] [ drop "text that is not valid UTF-8" at _fail ] try ;

\ ---- the head of a value ----

\ The head of the value at p: the type code T, the length nibble L, the offset of the representation and the offset
\ after the value. Every illegal type descriptor of the specification is refused here.
: _head ( d:bytes p:int lim:int -- int int int int )
  p lim >= [ "a value is expected but the data ends" p _fail ] when
  d p nth :> b
  b 4 shr :> t
  b 15 band :> l
  {
    [ t 15 = ] [ "the type code 15 is reserved" p _fail ]
    [ t 1 = ] [ l 1 > l 15 <> and [ "a bool has the length nibble " l int>str cat ", not 0, 1 or 15" cat p _fail ] when 0 p 1 + ]
    [ t 3 = l 0 = and ] [ "an int of type 3 (negative) with no magnitude" p _fail ]
    [ t 4 = ] [
      l 0 = l 4 = or l 8 = or l 15 = or not [ "a float has the length nibble " l int>str cat ", not 0, 4, 8 or 15" cat p _fail ] when
      l 15 = [ 0 ] [ l ] if p 1 + ]
    [ t 6 = l 2 < and l 15 <> and ] [ "a timestamp needs at least an offset and a year" p _fail ]
    [ t 14 = ] [
      l 3 < l 15 = or [ "an annotation wrapper has the length nibble " l int>str cat p _fail ] when
      l 14 = [ d p 1 + lim _varuint ] [ l p 1 + ] if ]
    [ t 13 = l 1 = and ] [ d p 1 + lim _varuint ]
    [ l 15 = ] [ 0 p 1 + ]
    [ l 14 = ] [ d p 1 + lim _varuint ]
    [ l p 1 + ]
  } cond :> body :> n
  t 13 = l 1 = and n 0 = and [ "a struct with the length nibble 1 (sorted fields) has no fields" p _fail ] when
  body n + :> end
  end lim > [ "a value of " n int>str cat " bytes runs past the end of the data or of its container" cat p _fail ] when
  t l body end ;

\ ---- the scalar types ----

: _int-val ( d:bytes t:int body:int end:int -- int )
  d body end body - be-bytes>int :> m
  t 3 = m 0 = and [ "negative zero is not an int" body _fail ] when
  t 3 = [ m neg ] [ m ] if ;

\ A float: 0e0 for a length nibble of 0. NaN and the infinities are the text NaN, Infinity and -Infinity.
: _float-val ( d:bytes l:int body:int end:int -- any )
  l 0 = [ 0.0 exit ] when
  d body end slice false float-bytes-class :> cls
  {
    [ cls "nan" = ] [ "NaN" ]
    [ cls "inf" = ] [ "Infinity" ]
    [ cls "-inf" = ] [ "-Infinity" ]
    [ d body end slice false float-bytes>num ]
  } cond ;

\ The text of the decimal of a sign, a coefficient and an exponent in the notation of the General Decimal Arithmetic
\ specification (the to-scientific-string): positional when the exponent is 0 or below and the adjusted exponent is -6 or
\ more, else d.dddE+n.
: _decimal-text ( minus:bool coef:int e:int -- str )
  coef int>str :> c
  c len :> n
  e n + 1 - :> adj
  n e + :> pos
  e 0 < adj -6 >= and :> plain
  {
    [ e 0 = ] [ c ]
    [ plain pos 0 > and ] [ c 0 pos slice "." cat c pos n slice cat ]
    [ plain pos 0 = and ] [ "0." c cat ]
    [ plain ] [ "0." 0 pos neg zero-pad cat c cat ]
    [ c 0 1 slice n 1 > [ "." cat c 1 n slice cat ] when "E" cat adj 0 >= [ "+" ] [ "-" ] if cat adj abs int>str cat ]
  } cond :> body
  minus [ "-" body cat ] [ body ] if ;

\ A decimal: the coefficient times ten to the exponent. dtext writes it as text (exact); otherwise it is a number: an
\ int when the exponent is 0 or more, else the nearest double (digits beyond a double's 17 are lost, and so are trailing
\ zeros).
: _decimal-val ( d:bytes body:int end:int dtext:bool -- any )
  end body = [ dtext [ "0" ] [ 0 ] if exit ] when
  d body end _varint :> vnext :> eneg :> emag
  eneg [ emag neg ] [ emag ] if :> e
  d vnext end _sm-int :> cneg :> cmag
  dtext [ cneg cmag e _decimal-text ] [
    e 0 >= [
      e 5000 > [ "the decimal exponent " e int>str cat " is too large for a JSON number (use the decimals option text)" cat body _fail ] when
      cmag 10 e pow * :> v
      cneg [ v neg ] [ v ] if
    ] [
      cneg [ "-" ] [ "" ] if cmag int>str cat "e" cat e int>str cat str>num
    ] if
  ] if ;

\ ---- timestamps ----

: _leap? ( y:int -- bool )
  y 4 mod 0 = y 100 mod 0 <> and y 400 mod 0 = or ;

: _days-in ( y:int m:int -- int )
  m 2 = y _leap? and [ 29 ] [ { 31 28 31 30 31 30 31 31 30 31 30 31 } m 1 - nth ] if ;

\ The offset as Ion text writes it: -00:00 when unknown, Z for zero, else +hh:mm or -hh:mm.
: _offset-text ( off:int unknown:bool -- str )
  {
    [ unknown ] [ "-00:00" ]
    [ off 0 = ] [ "Z" ]
    [ off 0 < [ "-" ] [ "+" ] if off abs 60 div 2 zero-pad cat ":" cat off abs 60 mod 2 zero-pad cat ]
  } cond ;

\ A timestamp as the text of the Ion text format: 2007T, 2007-02T, 2007-02-23, 2007-02-23T12:14Z,
\ 2007-02-23T12:14:33.079-08:00. The binary form holds UTC; the text shows the local time of the offset.
: _timestamp-val ( d:bytes body:int end:int -- str )
  d body end _varint :> p1 :> oneg :> omag
  oneg omag 0 = and :> unknown
  oneg [ omag neg ] [ omag ] if :> off
  off -1440 <= off 1440 >= or [ "the timestamp offset of " off int>str cat " minutes is out of range" cat body _fail ] when
  d p1 end _varuint :> p2 :> year
  [ p2 5 [
      :> q
      q end < [ d q end _varuint :> nq :> v v emit nq ] [ -1 emit q ] if
    ] times :> pe pe emit ] collect :> comps
  comps 0 5 slice [ 0 >= ] filter len :> cn
  comps 5 nth :> p3
  cn 3 = [ "a timestamp has an hour but no minute" body _fail ] when
  year 1 < year 9999 > or [ "the timestamp year " year int>str cat " is not 1 to 9999" cat body _fail ] when
  comps 0 nth :> m0
  comps 1 nth :> d0
  m0 0 >= [ m0 ] [ 1 ] if :> mon
  d0 0 >= [ d0 ] [ 1 ] if :> day
  comps 2 nth 0 max :> hour
  comps 3 nth 0 max :> minute
  comps 4 nth 0 max :> sec
  mon 1 < mon 12 > or [ "the timestamp month " mon int>str cat " is not 1 to 12" cat body _fail ] when
  day 1 < day year mon _days-in > or [ "the timestamp day " day int>str cat " is not valid for the month" cat body _fail ] when
  hour 23 > minute 59 > or sec 59 > or [ "a timestamp time of day is out of range" body _fail ] when
  \ the fraction of a second
  p3 end < [
    cn 5 < [ "a timestamp has a fraction but no seconds" body _fail ] when
    d p3 end _varint :> fp :> fneg :> fmag
    fneg [ fmag neg ] [ fmag ] if :> fexp
    d fp end _sm-int :> cneg :> cmag
    cneg cmag 0 <> and [ "a timestamp fraction is negative" fp _fail ] when
    fexp neg 4000 > [ "a timestamp fraction has too many digits" fp _fail ] when
    cmag 0 <> [
      fexp 0 >= [ "a timestamp fraction is one second or more" fp _fail ] when
      cmag 10 fexp neg pow >= [ "a timestamp fraction is one second or more" fp _fail ] when
    ] when
    fexp 0 < [ "." cmag fexp neg zero-pad cat ] [ "" ] if
  ] [ "" ] if :> fraction
  \ the local date and time
  cn 4 >= [
    hour 60 * minute + off + :> tot
    year mon day util:days-from-civil tot 1440 div + util:civil-from-days :> ld :> lm :> ly
    ly 1 < ly 9999 > or [ "the timestamp is outside the years 1 to 9999 in its local time" body _fail ] when
    tot 1440 mod :> mday
    ly 4 zero-pad "-" cat lm 2 zero-pad cat "-" cat ld 2 zero-pad cat "T" cat
    mday 60 div 2 zero-pad cat ":" cat mday 60 mod 2 zero-pad cat
    cn 5 = [ ":" cat sec 2 zero-pad cat fraction cat ] when
    off unknown _offset-text cat
  ] [
    year 4 zero-pad
    cn 0 = [ "T" cat ] [ "-" cat mon 2 zero-pad cat cn 1 = [ "T" cat ] [ "-" cat day 2 zero-pad cat ] if ] if
  ] if ;

\ ---- symbols, strings and the other scalars ----

: _symbol-val ( d:bytes body:int end:int tab:list at:int -- str )
  end body - :> n
  n 8 > [ "a symbol id of " n int>str cat " bytes" cat at _fail ] when
  tab d body end body - be-bytes>int at _sym-text ;

\ The value of a scalar of type t (not null, not a container) as JSON; p is where the value starts, for errors.
: _scalar ( d:bytes t:int l:int body:int end:int tab:list dtext:bool p:int -- any )
  l 15 = [ json:null exit ] when
  t {
    1 [ l 1 = ]
    2 [ d t body end _int-val ]
    3 [ d t body end _int-val ]
    4 [ d l body end _float-val ]
    5 [ d body end dtext _decimal-val ]
    6 [ d body end _timestamp-val ]
    7 [ d body end tab p _symbol-val ]
    8 [ d body end slice body _text ]
    9 [ d body end slice "standard" true base64:encode ]
    10 [ d body end slice "standard" true base64:encode ]
    [ "NOP padding where a value is required" p _fail ]
  } case ;

\ The annotations of the wrapper whose body starts at body: the list of the symbol ids, and the offset of the value
\ they wrap.
: _annots ( d:bytes body:int end:int -- list int )
  d body end _varuint :> ap :> alen
  alen 1 < [ "an annotation wrapper has no annotations" body _fail ] when
  ap alen + :> vs
  vs end >= [ "an annotation wrapper holds no value" body _fail ] when
  [ ap [ dup vs < ] [ d swap vs _varuint :> nx :> sid sid emit nx ] while drop ] collect
  vs ;

\ ---- one value of any type ----

\ The value at p as JSON, and the offset after it. lim is where the enclosing container ends, depth the nesting so far
\ (the top level is 1), tab the symbol table, wrap whether an annotated value is written as
\ {"annotations":[...],"value":...} (else the annotations are dropped) and dtext whether decimals are text.
: _value ( d:bytes p:int lim:int depth:int tab:list wrap:bool dtext:bool -- any int )
  d p lim _head :> end :> body :> l :> t
  t 14 = [
    d body end _annots :> vs :> sids
    d vs nth :> vb
    vb 4 shr 14 = [ "an annotation wraps another annotation" vs _fail ] when
    vb 4 shr 0 = vb 15 band 15 <> and [ "an annotation wraps NOP padding" vs _fail ] when
    d vs end depth tab wrap dtext recurse :> nx :> v
    nx end <> [ "an annotation wrapper must hold exactly one value" vs _fail ] when
    wrap [ { { "annotations" sids [ tab swap vs _sym-text ] map } { "value" v } } >record ] [ v ] if
    end exit
  ] when
  t 11 = t 12 = or [
    l 15 = [ json:null end exit ] when
    depth p _deeper
    [ body [ dup end < ] [
        :> q
        d q nth :> b
        b 4 shr 0 = b 15 band 15 <> and
        [ d q end _head :> ne :> nb :> nl :> nt ne ]
        [ d q end depth 1 + tab wrap dtext recurse :> nxt :> v v emit nxt ] if
      ] while drop ] collect end exit
  ] when
  t 13 = [
    l 15 = [ json:null end exit ] when
    depth p _deeper
    [ body [ dup end < ] [
        :> q
        d q end _varuint :> vp :> sid
        vp end >= [ "a struct field has no value" q _fail ] when
        d vp nth :> b
        b 4 shr 0 = b 15 band 15 <> and
        [ d vp end _head :> ne :> nb :> nl :> nt ne ]
        [ d vp end depth 1 + tab wrap dtext recurse :> nxt :> v { tab sid q _sym-text v } emit nxt ] if
      ] while drop ] collect :> pairs
    pairs >record :> rec
    rec keys len pairs len <> [ "a struct has a repeated field name" p _fail ] when
    rec end exit
  ] when
  d t l body end tab dtext p _scalar end ;

\ ---- symbol tables and the stream ----

\ The number of symbols that one entry of an imports list allocates: its max_id; 0 for an entry that is ignored (no
\ name, an empty name, the system table $ion, a max_id of zero). Without a catalog an entry with a name and no max_id
\ cannot be resolved: E_COERCE.
: _import-count ( s:record at:int -- int )
  s "name" has-key? [ s "name" get ] [ false ] if :> nm
  nm type "str" = [ nm len 0 > nm "$ion" <> and ] [ false ] if :> real
  s "max_id" has-key? [ s "max_id" get ] [ false ] if :> mx
  mx type "int" = [ mx 0 >= ] [ false ] if :> hasmax
  real not [ 0 exit ] when
  hasmax not [ "an import of the shared symbol table " nm cat " has no max_id and there is no catalog" cat at _fail ] when
  mx ;

\ The system symbols and then one unknown symbol for each id the entries of an imports list allocate.
: _import-table ( imp:list at:int -- list )
  imp [ dup type "record" = [ dup json:null? [ drop 0 ] [ at _import-count ] if ] [ drop 0 ] if ] map 0 [ + ] reduce :> n
  n _max-symbols > [ "the imports declare more than " _max-symbols int>str cat " symbols" cat at _fail ] when
  _system 0 n range [ drop false ] map cat ;

\ The symbol table that the local symbol table at vs (a struct, which ends at end) defines, after the table tab: the
\ system symbols (or tab itself when imports is the symbol $ion_symbol_table), then the symbols of each import (unknown
\ text, as many as its max_id), then the strings of the symbols list (any other element has unknown text). The table
\ is read as an ordinary struct, so a symbol in the symbols list counts as its text.
: _lst ( d:bytes vs:int end:int tab:list -- list )
  d vs end 1 tab false false _value :> nx :> rec
  nx end <> [ "a symbol table is not the whole of its annotation wrapper" vs _fail ] when
  rec json:null? [ _system exit ] when
  rec "imports" has-key? [ rec "imports" get ] [ false ] if :> imp
  {
    [ imp type "str" = imp "$ion_symbol_table" = and ] [ tab ]
    [ imp type "list" = ] [ imp vs _import-table ]
    [ _system ]
  } cond :> tab1
  rec "symbols" has-key? [ rec "symbols" get ] [ false ] if :> sy
  sy type "list" = [ sy [ dup type "str" = [ ] [ drop false ] if ] map ] [ { } ] if :> syms
  tab1 len syms len + _max-symbols > [ "the symbol table has more than " _max-symbols int>str cat " symbols" cat vs _fail ] when
  tab1 syms cat ;

\ One step of the stream at p: a version marker (resets the table), NOP padding, a local symbol table, or a user value
\ (emitted). The offset after it and the table now in force.
: _step ( d:bytes p:int tab:list wrap:bool dtext:bool -- int list )
  d p nth :> b
  b 224 = [
    p 4 + d len > [ "the version marker is cut short" p _fail ] when
    d p p 4 + slice #[ e0 01 00 ea ] = not [
      "this is not the Ion 1.0 version marker E0 01 00 EA (Ion 1.0 is the only version supported)" p _fail ] when
    p 4 + _system exit
  ] when
  b 4 shr 0 = b 15 band 15 <> and [ d p d len _head :> ne :> nb :> nl :> nt ne tab exit ] when
  b 4 shr 14 = [
    d p d len _head :> end :> body :> l :> t
    d body end _annots :> vs :> sids
    d vs nth :> vb
    sids 0 nth :> fa
    fa 3 = [ true ] [ fa tab len <= fa 0 > and [ tab fa 1 - nth "$ion_symbol_table" = ] [ false ] if ] if
    vb 4 shr 13 = and [
      vb 15 band 15 = [ end _system exit ] when
      end d vs end tab _lst exit
    ] when
  ] when
  d p d len 1 tab wrap dtext _value :> nx :> v
  v emit nx tab ;

: decode ( data:bytes annotations:choice{drop|wrap}=drop decimals:choice{number|text}=number indent:int=4 -- str )
  "Read an Amazon Ion 1.0 binary stream (it starts with the version marker E0 01 00 EA) and write its values as a JSON array, one element per top-level value, in the spirit of Ion's own down-conversion to JSON. A null of any type is null; a bool, an int (exact, any size) and a string are the same in JSON; a float is a number (a 32-bit float is widened to a double; NaN, +inf and -inf are the text NaN, Infinity and -Infinity); a decimal is, with decimals number, an int when its exponent is 0 or more and else the nearest double (digits past a double's 17 and trailing zeros are lost), and, with decimals text, the exact text of the General Decimal Arithmetic notation (1.10, 1.5E+7); a timestamp is the text of the Ion text format in its local time and offset (2007T, 2007-02T, 2007-02-23, 2007-02-23T12:14Z, 2007-02-23T12:14:33.079-08:00, -00:00 for an unknown offset); a symbol is its text ($0 and symbols whose text is unknown are $N); a blob and a clob are base64; a list and an s-expression are arrays; a struct is an object. Annotations are dropped, or with annotations wrap an annotated value is {\"annotations\":[...],\"value\":...}. The system symbol table, local symbol tables (which are not output) and version markers are handled as the specification says; an import of a shared table has no catalog: its max_id symbols are unknown ($N), and an import without a max_id is E_COERCE. NOP padding is skipped. A repeated field name in a struct, a symbol id outside its table, a value that is cut short or whose length does not fit, an illegal type descriptor, text that is not UTF-8, a timestamp that is not a date, nesting deeper than 64 levels and data that does not start with the version marker are E_COERCE with the offset. indent is the spaces per level (default 4; 0 gives compact text)." doc
  "Data format" category
  data len 4 < [ "the data is shorter than the 4-byte version marker" 0 _fail ] when
  data 0 nth 224 <> [ "the data does not start with the version marker E0 01 00 EA" 0 _fail ] when
  annotations "wrap" = :> wrap
  decimals "text" = :> dtext
  [ 0 _system [ over data len < ] [ :> tab :> p data p tab wrap dtext _step ] while drop2 ] collect indent json:stringify ;

META: decode
  use-when "You have Amazon Ion binary data, from a DynamoDB export, QLDB or a file, and want its values as JSON." ;
  param annotations "drop leaves out annotations; wrap writes an annotated value as {\"annotations\":[...],\"value\":...}." ;
  param decimals "number writes a decimal as a JSON number; text writes its exact digits as text." ;
  param indent "Spaces per level; 0 writes compact JSON." ;
  link "https://amazon-ion.github.io/ion-docs/docs/binary.html" "Ion binary encoding" ;
  link "https://amazon-ion.github.io/ion-docs/docs/symbols.html" "Ion symbols" ;
  checks input binary ;
  expects "Ion binary data" ;
;
