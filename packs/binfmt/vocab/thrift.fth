\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ thrift: Apache Thrift data without an IDL, decoded to JSON. The Binary protocol (strict and old non-strict messages)
\ and the Compact protocol (including the uuid type) are read from the wire types alone, so a struct comes out keyed by
\ field id, with the type of every value named, in the layout of the TJSONProtocol of Apache Thrift (a struct is
\ {"1":{"i32":5}}, a list {"lst":["i32",2,1,2]}, a map {"map":["str","i32",1,{"a":1}]}, a message
\ [1,"name",1,0,{...}]): the wire does not say a field name, an enum or a string from a binary. Decoding only. All FL:
\ one recursive word (_value) reads a value of any type, and the containers are collected, so the cost is linear. Every
\ length and count is compared with the bytes that remain and is never used to allocate. Nesting deeper than 64 levels,
\ an unknown type, a length that does not fit, bytes after the value and the like are E_COERCE with the offset.
IN: thrift

USING: json base64 ;

\ ---- errors and bounds ----

: _fail ( why:str at:int -- )
  "invalid Thrift data: " why cat " at offset " cat at int>str cat fail-coerce ;

: _max-depth ( -- int )
  64 ;

\ E_COERCE unless the n bytes from p fit before lim; what names the field.
: _need ( p:int n:int lim:int what:str -- )
  p n + lim > [
    what " is cut short: it needs " cat n int>str cat " bytes and " cat lim p - 0 max int>str cat " are left" cat
    p _fail ] when ;

: _deeper ( depth:int p:int -- )
  depth _max-depth > [ "nesting is deeper than " _max-depth int>str cat " levels" cat p _fail ] when ;

\ ---- type tables ----

\ The TJSONProtocol name of a wire type of the Binary protocol, by number (an empty name: not a value type).
MEMO: _names ( -- list )
  { "" "" "tf" "i8" "dbl" "" "i16" "" "i32" "" "i64" "str" "rec" "map" "set" "lst" "uid" } ;

\ The Binary protocol type number of a Compact protocol type code (0 is the stop field, 1 and 2 both are bool).
MEMO: _ctypes ( -- list )
  { 0 2 2 3 6 8 10 4 11 15 14 13 12 16 } ;

\ True when t is the number of a value type of the Binary protocol.
: _type? ( t:int -- bool )
  t 2 >= t 16 <= and [ _names t nth len 0 > ] [ false ] if ;

\ ---- reading numbers ----

\ An unsigned big-endian integer of n bytes at p.
: _ube ( d:bytes p:int n:int lim:int -- int )
  p n lim "an integer" _need
  d p n be-bytes>int ;

\ A signed big-endian integer of n bytes at p.
: _sbe ( d:bytes p:int n:int lim:int -- int )
  d p n lim _ube :> v
  1 n 8 * 1 - shl :> half
  v half >= [ v half 2 * - ] [ v ] if ;

\ A varint (LEB128) at p, of at most 10 bytes: the unsigned value and the offset after it.
: _varint ( d:bytes p:int lim:int -- int int )
  p lim >= [ "a varint is cut short" p _fail ] when
  d p p 10 + lim min slice :> w
  w [ 128 < ] find :> i
  i 0 < [
    w len 10 >= [ "a varint is longer than 10 bytes" p _fail ] [ "a varint is cut short" p _fail ] if
  ] when
  w 0 i 1 + slice bytes>list [ swap 127 band swap 7 * shl ] mapi 0 [ + ] reduce p i + 1 + ;

\ A signed integer of width bytes (2, 4 or 8) at p: ZigZag varint in the Compact protocol, big-endian in the Binary one.
\ The value and the offset after it.
: _int ( d:bytes p:int lim:int comp:bool width:int -- int int )
  comp [
    d p lim _varint :> nq :> u
    u 1 shr u 1 band neg bxor :> v
    1 width 8 * 1 - shl :> half
    v half neg < v half >= or [ "an integer of " width 8 * int>str cat " bits is out of range" cat p _fail ] when
    v nq
  ] [ d p width lim _sbe p width + ] if ;

\ A signed byte at p.
: _i8 ( d:bytes p:int lim:int -- int int )
  p 1 lim "a byte" _need
  d p nth :> b
  b 128 >= [ b 256 - ] [ b ] if p 1 + ;

\ A bool as the 1 or 0 of TJSONProtocol. In a field of the Compact protocol it is in the field header instead. In the
\ Binary protocol the byte is 0 or 1; as an element of a Compact list, set or map it is 1 or 2.
: _bool ( d:bytes p:int lim:int comp:bool -- int int )
  p 1 lim "a bool" _need
  d p nth :> b
  comp [ b 1 <> b 2 <> and ] [ b 1 > ] if [
    "a bool byte is " b int>str cat ", not " cat comp [ "1 or 2" ] [ "0 or 1" ] if cat p _fail ] when
  b 1 = [ 1 ] [ 0 ] if p 1 + ;

\ A double: big-endian in the Binary protocol, little-endian in the Compact one. NaN and the infinities are the text
\ NaN, Infinity and -Infinity, as TJSONProtocol writes them.
: _double ( d:bytes p:int lim:int comp:bool -- any int )
  p 8 lim "a double" _need
  d p p 8 + slice comp float-bytes-class :> cls
  {
    [ cls "nan" = ] [ "NaN" ]
    [ cls "inf" = ] [ "Infinity" ]
    [ cls "-inf" = ] [ "-Infinity" ]
    [ d p p 8 + slice comp float-bytes>num ]
  } cond p 8 + ;

\ ---- strings and uuids ----

\ The bytes as text; E_COERCE when they are not UTF-8.
: _text ( b:bytes at:int -- str )
  [ b bytes>str ] [ drop "text that is not valid UTF-8 (the strings option base64 shows binary data)" at _fail ] try ;

\ A string or binary value (a length, then the bytes): the Binary protocol has an int32 length, the Compact one a
\ varint. strs says how the bytes are written: text (UTF-8, else E_COERCE), base64, or auto (text when the bytes are
\ UTF-8, else base64).
: _string ( d:bytes p:int lim:int comp:bool strs:str -- any int )
  comp [ d p lim _varint ] [ d p 4 lim _sbe p 4 + ] if :> q :> n
  n 0 < [ "a string length of " n int>str cat " is negative" cat p _fail ] when
  q n lim "a string" _need
  d q q n + slice :> raw
  {
    [ strs "text" = ] [ raw q _text ]
    [ strs "base64" = ] [ raw "standard" true base64:encode ]
    [ [ raw bytes>str ] [ drop raw "standard" true base64:encode ] try ]
  } cond q n + ;

\ A uuid: 16 bytes as the text 8-4-4-4-12.
: _uuid ( d:bytes p:int lim:int -- any int )
  p 16 lim "a uuid" _need
  d p p 16 + slice bytes>hex :> h
  h 0 8 slice "-" cat h 8 12 slice cat "-" cat h 12 16 slice cat "-" cat h 16 20 slice cat "-" cat h 20 32 slice cat
  p 16 + ;

: _wrap ( key:str v:any -- record )
  { { key v } } >record ;

\ The value of a scalar type t (a Binary protocol type number) at p, and the offset after it.
: _scalar ( d:bytes p:int t:int lim:int comp:bool strs:str -- any int )
  t {
    2 [ d p lim comp _bool ]
    3 [ d p lim _i8 ]
    4 [ d p lim comp _double ]
    6 [ d p lim comp 2 _int ]
    8 [ d p lim comp 4 _int ]
    10 [ d p lim comp 8 _int ]
    11 [ d p lim comp strs _string ]
    16 [ d p lim _uuid ]
    [ "the type " t int>str cat " is not a value type" cat p _fail ]
  } case ;

\ ---- headers ----

\ The header of a field at q, which is not the stop byte: the field id, the Binary protocol type number of the value,
\ the offset after the header, and (Compact protocol bool fields only, which carry the value in the header) 1 or 0 for
\ the value, else -1.
: _header ( d:bytes q:int last:int lim:int comp:bool -- int int int int )
  d q nth :> b
  comp [
    b 15 band :> ct
    ct 1 < ct 13 > or [ "the field type " ct int>str cat " is unknown" cat q _fail ] when
    b 4 shr :> delta
    delta 0 = [ d q 1 + lim _varint :> nx :> u u 1 shr u 1 band neg bxor nx ] [ last delta + q 1 + ] if :> nq :> id
    id -32768 < id 32767 > or [ "a field id is out of range" q _fail ] when
    id _ctypes ct nth nq ct { 1 [ 1 ] 2 [ 0 ] [ -1 ] } case
  ] [
    b _type? not [ "the field type " b int>str cat " is unknown" cat q _fail ] when
    q 3 lim "a field header" _need
    d q 1 + 2 lim _sbe b q 3 + -1
  ] if ;

\ The header of a list or set at p: the element type, the number of elements and the offset of the first element.
: _list-header ( d:bytes p:int lim:int comp:bool -- int int int )
  comp [
    p 1 lim "a list header" _need
    d p nth :> h
    h 15 band :> ct
    ct 1 < ct 13 > or [ "the element type " ct int>str cat " is unknown" cat p _fail ] when
    h 4 shr :> s
    _ctypes ct nth
    s 15 = [ d p 1 + lim _varint ] [ s p 1 + ] if
  ] [
    p 5 lim "a list header" _need
    d p nth :> et
    et _type? not [ "the element type " et int>str cat " is unknown" cat p _fail ] when
    d p 1 + 4 lim _sbe :> n
    n 0 < [ "a list size of " n int>str cat " is negative" cat p _fail ] when
    et n p 5 +
  ] if ;

\ The header of a map at p: the key type, the value type, the number of entries and the offset of the first one. An empty
\ Compact map has no types on the wire: they are -1.
: _map-header ( d:bytes p:int lim:int comp:bool -- int int int int )
  comp [
    d p lim _varint :> q :> n
    n 0 = [ -1 -1 0 q ] [
      q 1 lim "a map header" _need
      d q nth :> kv
      kv 4 shr :> kc
      kv 15 band :> vc
      kc 1 < kc 13 > or vc 1 < or vc 13 > or [ "a map key or value type is unknown" q _fail ] when
      _ctypes kc nth _ctypes vc nth n q 1 +
    ] if
  ] [
    p 6 lim "a map header" _need
    d p nth :> kt
    d p 1 + nth :> vt
    kt _type? not vt _type? not or [ "a map key or value type is unknown" p _fail ] when
    d p 2 + 4 lim _sbe :> n
    n 0 < [ "a map size of " n int>str cat " is negative" cat p _fail ] when
    kt vt n p 6 +
  ] if ;

\ The key of a map entry as the text of a JSON object key; E_COERCE for a container, which has no such text.
: _key ( k:any kt:int at:int -- str )
  kt 12 >= kt 15 <= and [
    "a map key of the type " _names kt nth cat " cannot be written as a JSON key" cat at _fail ] when
  k type "str" = [ k ] [ k type "int" = [ k int>str ] [ k 0 json:stringify ] if ] if ;

\ ---- one value of any type ----

\ The value of type t at p (the Binary protocol type number): the JSON value without its type tag, and the offset after
\ it. lim is the end of the data, depth the nesting so far (the first struct is 1), comp the protocol (true for Compact)
\ and strs the string option. A struct is a record keyed by field id, each value tagged with its type name; a list
\ and a set are [type, size, elements...]; a map is [key type, value type, size, {key: value}].
: _value ( d:bytes p:int t:int lim:int depth:int comp:bool strs:str -- any int )
  t 12 = [
    depth p _deeper
    [ p 0 [
        :> lid :> q
        q lim >= [ "a struct is cut short: it has no STOP field" q _fail ] when
        d q nth 0 = [ q 1 + lid false ] [
          d q lid lim comp _header :> bv :> nq :> ty :> id
          bv 0 >= [ bv nq ] [ d nq ty lim depth 1 + comp strs recurse ] if :> nxt :> val
          { id int>str _names ty nth val _wrap } emit
          nxt id true
        ] if
      ] loop :> endl :> endq
      endq emit ] collect :> items
    items len 1 - :> n
    items 0 n slice >record :> rec
    rec keys len n <> [ "a field id is repeated in a struct" p _fail ] when
    rec items n nth exit
  ] when
  t 14 = t 15 = or [
    depth p _deeper
    d p lim comp _list-header :> start :> size :> et
    size lim start - > [
      "a list claims " size int>str cat " elements but only " cat lim start - int>str cat " bytes are left" cat p _fail
    ] when
    [ start size [
        :> q
        d q et lim depth 1 + comp strs recurse :> nq :> v
        v emit
        nq
      ] times :> endq endq emit ] collect :> items
    { _names et nth size } items 0 size slice cat items size nth exit
  ] when
  t 13 = [
    depth p _deeper
    d p lim comp _map-header :> start :> size :> vt :> kt
    size 2 * lim start - > [
      "a map claims " size int>str cat " entries but only " cat lim start - int>str cat " bytes are left" cat p _fail
    ] when
    [ start size [
        :> q
        d q kt lim depth 1 + comp strs recurse :> q2 :> k
        d q2 vt lim depth 1 + comp strs recurse :> nq :> v
        { k kt q _key v } emit
        nq
      ] times :> endq endq emit ] collect :> items
    items 0 size slice >record :> rec
    rec keys len size <> [ "a map key is repeated" p _fail ] when
    kt 0 < [ json:null json:null ] [ _names kt nth _names vt nth ] if :> vn :> kn
    { kn vn size rec } items size nth exit
  ] when
  d p t lim comp strs _scalar ;

\ ---- messages ----

\ The name of a message, as text: a length (int32 for the Binary protocol, varint for the Compact one), then the bytes.
: _message-name ( d:bytes p:int lim:int comp:bool -- str int )
  comp [ d p lim _varint ] [ d p 4 lim _sbe p 4 + ] if :> q :> n
  n 0 < [ "a message name length of " n int>str cat " is negative" cat p _fail ] when
  q n lim "a message name" _need
  d q q n + slice q _text q n + ;

\ The header of a message at the start of the data: the name, the type (1 call, 2 reply, 3 exception, 4 oneway), the
\ sequence id and the offset after the header.
: _message-header ( d:bytes lim:int comp:bool -- str int int int )
  comp [
    0 2 lim "a message header" _need
    d 0 nth 130 <> [
      "the first byte of a Compact message is " d 0 nth int>str cat ", not the protocol id 130 (0x82)" cat 0 _fail ] when
    d 1 nth :> vb
    vb 31 band 1 <> [ "the version of a Compact message is " vb 31 band int>str cat ", not 1" cat 1 _fail ] when
    d 2 lim _varint :> q :> sraw
    sraw 4294967296 >= [ "the sequence id is out of range" 2 _fail ] when
    d q lim true _message-name :> q2 :> name
    name vb 5 shr sraw 2147483648 >= [ sraw 4294967296 - ] [ sraw ] if q2
  ] [
    0 4 lim "a message header" _need
    d 0 4 lim _sbe :> w
    w 0 < [
      w 4294967295 band 4294901760 band 2147549184 <> [
        "the version word of a Binary message is 0x" w 4294967295 band 16 int>str-radix cat
        ", not 0x8001 followed by the type" cat 0 _fail ] when
      d 4 lim false _message-name :> q :> name
      d q 4 lim _sbe :> seq
      name w 255 band seq q 4 +
    ] [
      d 0 lim false _message-name :> q :> name
      q 5 lim "a message header" _need
      d q nth :> mt
      d q 1 + 4 lim _sbe :> seq
      name mt seq q 5 +
    ] if
  ] if ;

\ A message at the start of the data: [1, name, type, seqid, struct], the shape of TJSONProtocol, and the offset after it.
: _message ( d:bytes lim:int comp:bool strs:str -- any int )
  d lim comp _message-header :> q :> seq :> mt :> name
  mt 1 < mt 4 > or [ "the message type " mt int>str cat " is not 1 to 4" cat 0 _fail ] when
  d q 12 lim 1 comp strs _value :> endq :> body
  { 1 name mt seq body } endq ;

\ ---- the word ----

: decode ( data:bytes protocol:choice{binary|compact}=binary kind:choice{struct|message}=struct strings:choice{auto|text|base64}=auto indent:int=4 -- str )
  "Read Apache Thrift data without an IDL and write it as JSON text in the layout of the TJSONProtocol. protocol is binary (TBinaryProtocol, strict or old non-strict messages) or compact (TCompactProtocol); kind is struct (the data is one struct) or message (the data is a message header followed by its struct: for a Compact message the protocol id 0x82). A struct is an object keyed by field id, every value tagged with its type: {\"1\":{\"i32\":5},\"2\":{\"str\":\"hi\"}}. The tags are tf (bool, written 1 or 0), i8, i16, i32, i64 (a number in all its digits), dbl (a number; NaN, Infinity and -Infinity are text), str (string or binary), uid (a uuid as 8-4-4-4-12 text), rec (a struct), lst and set ({\"lst\":[\"i32\",3,1,2,3]}: the element type, the size, the elements, which have no tags) and map ({\"map\":[\"str\",\"i32\",2,{\"a\":1,\"b\":2}]}: the key type, the value type, the size, an object whose keys are the keys as text; an empty Compact map has no types and writes null for both). A message is [1,name,type,seqid,struct]. The wire cannot tell a string from binary data: strings auto (the default) writes a value as text when its bytes are UTF-8 and as base64 otherwise, text raises E_COERCE for bytes that are not UTF-8, base64 writes every value as base64. A map key that is a struct, list, set or map, a repeated field id or map key, an unknown type, a length that does not fit the data, nesting deeper than 64 levels, empty input and bytes after the value are E_COERCE with the offset. indent is the spaces per level (default 4; 0 gives compact text)." doc
  "Data format" category
  protocol "compact" = :> comp
  kind "message" = [ data data len comp strings _message ] [ data 0 12 data len 1 comp strings _value ] if :> endq :> value
  endq data len <> [ "unexpected data after the value (" data len endq - int>str cat " bytes)" cat endq _fail ] when
  value indent json:stringify ;

META: decode
  use-when "You have Thrift data from a capture, a log or a file but no IDL, and want its fields and values as JSON." ;
  param protocol "binary is TBinaryProtocol, compact is TCompactProtocol." ;
  param kind "struct reads the data as one struct; message reads a message header (name, type, sequence id) and then its struct." ;
  param strings "auto writes UTF-8 strings as text and other bytes as base64; text refuses bytes that are not UTF-8; base64 writes every string and binary value as base64." ;
  param indent "Spaces per level; 0 writes compact JSON." ;
  link "https://github.com/apache/thrift/blob/master/doc/specs/thrift-binary-protocol.md" "Thrift Binary protocol" ;
  link "https://github.com/apache/thrift/blob/master/doc/specs/thrift-compact-protocol.md" "Thrift Compact protocol" ;
  checks input binary ;
  expects "Thrift data" ;
;
