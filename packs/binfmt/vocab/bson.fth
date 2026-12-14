\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ bson: BSON (bsonspec.org, version 1.1) decoding to JSON, in the shapes of MongoDB Extended JSON v2 (the "relaxed" and
\ the "canonical" format of the Extended JSON specification of the MongoDB specifications repository). Decoding only:
\ no encoder. All FL. A document is read by one recursive word (_node), which walks the elements with a collector, so
\ the cost is linear; every length and offset read from the data is compared with the bytes that exist and is never
\ used to allocate anything. Nesting deeper than 64 levels, a length that does not fit, an unknown element type, a
\ boolean that is not 0 or 1, text that is not UTF-8, a repeated key and bytes after the document are E_COERCE with the
\ offset.
IN: bson

USING: json base64 ;

\ ---- errors and bounds ----

: _fail ( why:str at:int -- )
  "invalid BSON: " why cat " at offset " cat at int>str cat fail-coerce ;

: _max-depth ( -- int )
  64 ;

\ E_COERCE unless the n bytes from p fit before lim; what names the field.
: _need ( p:int n:int lim:int what:str -- )
  p n + lim > [
    what " is cut short: it needs " cat n int>str cat " bytes and " cat lim p - 0 max int>str cat " are left" cat
    p _fail ] when ;

\ ---- reading ----

\ A signed little-endian integer of 4 bytes at p.
: _i32 ( d:bytes p:int lim:int -- int )
  p 4 lim "an int32" _need
  d p 4 le-bytes>int :> v
  v 2147483648 >= [ v 4294967296 - ] [ v ] if ;

\ A signed little-endian integer of 8 bytes at p.
: _i64 ( d:bytes p:int lim:int -- int )
  p 8 lim "an int64" _need
  d p 8 le-bytes>int :> v
  v 9223372036854775808 >= [ v 18446744073709551616 - ] [ v ] if ;

\ The bytes as text; E_COERCE when they are not UTF-8.
: _text ( b:bytes at:int -- str )
  [ b bytes>str ] [ drop "text that is not valid UTF-8" at _fail ] try ;

\ The offset of the first NUL at or after p and before stop. The first 64 bytes are searched first, so that the
\ short names of the elements do not copy the rest of the document each time.
: _nul ( d:bytes p:int stop:int -- int )
  d p p 64 + stop min slice 0 index-of :> i
  {
    [ i 0 >= ] [ p i + ]
    [ p 64 + stop >= ] [ "a name or a pattern has no terminating NUL byte" p _fail ]
    [ d p stop slice 0 index-of dup 0 < [ drop "a name or a pattern has no terminating NUL byte" p _fail ] when p + ]
  } cond ;

\ A NUL terminated UTF-8 text at p: the text and the offset after its NUL.
: _cstr ( d:bytes p:int stop:int -- str int )
  p stop >= [ "a name is cut short" p _fail ] when
  d p stop _nul :> z
  d p z slice p _text z 1 + ;

\ A BSON string at p (an int32 length, UTF-8 text, a NUL): the text and the offset after it.
: _string ( d:bytes p:int lim:int -- str int )
  d p lim _i32 :> n
  n 1 < [ "a string length of " n int>str cat " is below 1" cat p _fail ] when
  p 4 + :> s
  s n lim "a string" _need
  d s n + 1 - nth 0 <> [ "a string does not end with a NUL byte" s n + 1 - _fail ] when
  d s s n + 1 - slice s _text s n + ;

: _wrap ( key:str v:any -- record )
  { { key v } } >record ;

\ ---- the scalar types ----

: _double ( d:bytes p:int lim:int canon:bool -- any int )
  p 8 lim "a double" _need
  d p p 8 + slice true float-bytes-class :> cls
  {
    [ cls "nan" = ] [ "NaN" ]
    [ cls "inf" = ] [ "Infinity" ]
    [ cls "-inf" = ] [ "-Infinity" ]
    [ canon ] [ d p p 8 + slice true float-bytes>num 0 json:stringify ]
    [ d p p 8 + slice true float-bytes>num ]
  } cond :> v
  v type "str" = [ "$numberDouble" v _wrap ] [ v ] if p 8 + ;

: _int32 ( d:bytes p:int lim:int canon:bool -- any int )
  d p lim _i32 :> v
  canon [ "$numberInt" v int>str _wrap ] [ v ] if p 4 + ;

: _int64 ( d:bytes p:int lim:int canon:bool -- any int )
  d p lim _i64 :> v
  canon [ "$numberLong" v int>str _wrap ] [ v ] if p 8 + ;

\ The date as relaxed Extended JSON writes it: ISO 8601 text to the millisecond (the fraction left out when it is
\ zero) for the years 1970 to 9999, else, and always for canonical, the milliseconds as a $numberLong.
: _date-json ( ms:int canon:bool -- any )
  ms 0 >= ms 253402300799999 <= and canon not and
  [ ms util:iso-from-ms :> s
    "$date" ms 1000 mod 0 = [ s 0 s len 4 - slice ] [ s ] if "Z" cat _wrap ]
  [ "$date" "$numberLong" ms int>str _wrap _wrap ] if ;

: _date ( d:bytes p:int lim:int canon:bool -- any int )
  d p lim _i64 canon _date-json p 8 + ;

: _binary ( d:bytes p:int lim:int -- any int )
  d p lim _i32 :> n
  n 0 < [ "a binary length of " n int>str cat " is negative" cat p _fail ] when
  p 5 + :> b
  p 4 + n 1 + lim "a binary value" _need
  d p 4 + nth :> sub
  sub 2 = [
    n 4 < [ "an old binary value (subtype 2) is shorter than its inner length" b _fail ] when
    d b lim _i32 n 4 - <> [ "the inner length of an old binary value (subtype 2) does not match its length" b _fail ] when
    d b 4 + b n + slice
  ] [ d b b n + slice ] if :> payload
  "$binary" { { "base64" payload "standard" true base64:encode } { "subType" sub util:byte>hex } } >record _wrap
  b n + ;

: _oid ( d:bytes p:int lim:int -- any int )
  p 12 lim "an ObjectId" _need
  "$oid" d p p 12 + slice bytes>hex _wrap p 12 + ;

: _bool ( d:bytes p:int lim:int -- any int )
  p 1 lim "a boolean" _need
  d p nth :> b
  b 1 > [ "a boolean is " b int>str cat ", not 0 or 1" cat p _fail ] when
  b 1 = p 1 + ;

: _regex ( d:bytes p:int lim:int -- any int )
  d p lim _cstr :> q :> pattern
  d q lim _cstr :> r :> options
  "$regularExpression" { { "pattern" pattern } { "options" options } } >record _wrap r ;

: _dbpointer ( d:bytes p:int lim:int -- any int )
  d p lim _string :> q :> ns
  q 12 lim "a DBPointer id" _need
  "$dbPointer" { { "$ref" ns } { "$id" "$oid" d q q 12 + slice bytes>hex _wrap } } >record _wrap q 12 + ;

\ A string element wrapped under key: code (13) and symbol (14).
: _keyed-string ( d:bytes p:int lim:int key:str -- any int )
  d p lim _string :> q :> s
  key s _wrap q ;

: _timestamp ( d:bytes p:int lim:int -- any int )
  p 8 lim "a timestamp" _need
  "$timestamp" { { "t" d p 4 + 4 le-bytes>int } { "i" d p 4 le-bytes>int } } >record _wrap p 8 + ;

\ ---- Decimal128 (IEEE 754-2008 binary integer decimal, as MongoDB writes it) ----

\ The text of the decimal of a sign, a coefficient and an exponent, as the Decimal128 specification of MongoDB writes it
\ (the to-scientific-string of the General Decimal Arithmetic specification): positional when the exponent is 0 or
\ below and the adjusted exponent is -6 or more, else d.dddE+n.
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

: _decimal ( d:bytes p:int lim:int -- any int )
  p 16 lim "a decimal128" _need
  d p 16 le-bytes>int :> n
  n 127 shr 1 = :> minus
  n 122 shr 31 band :> g
  n 125 shr 3 band 3 = :> big
  big [ n 111 shr 16383 band ] [ n 113 shr 16383 band ] if 6176 - :> e
  n 1 113 shl 1 - band :> raw
  raw 10 34 pow >= big or [ 0 ] [ raw ] if :> coef
  {
    [ g 31 = ] [ "NaN" ]
    [ g 30 = ] [ minus [ "-Infinity" ] [ "Infinity" ] if ]
    [ minus coef e _decimal-text ]
  } cond :> text
  "$numberDecimal" text _wrap p 16 + ;

\ ---- one value of any type ----

\ The value of the element type t that starts at p: the JSON value and the offset after it. The types that hold other
\ elements (3, 4 and 15) are read by _node.
: _scalar ( d:bytes p:int t:int lim:int canon:bool -- any int )
  t {
    1 [ d p lim canon _double ]
    2 [ d p lim _string ]
    5 [ d p lim _binary ]
    6 [ "$undefined" true _wrap p ]
    7 [ d p lim _oid ]
    8 [ d p lim _bool ]
    9 [ d p lim canon _date ]
    10 [ json:null p ]
    11 [ d p lim _regex ]
    12 [ d p lim _dbpointer ]
    13 [ d p lim "$code" _keyed-string ]
    14 [ d p lim "$symbol" _keyed-string ]
    16 [ d p lim canon _int32 ]
    17 [ d p lim _timestamp ]
    18 [ d p lim canon _int64 ]
    19 [ d p lim _decimal ]
    255 [ "$minKey" 1 _wrap p ]
    127 [ "$maxKey" 1 _wrap p ]
    [ "an unknown element type 0x" t util:byte>hex cat p 1 - _fail ]
  } case ;

\ The value of the element type t (3 a document, 4 an array, 15 code with scope, any scalar) that starts at p, and the
\ offset after it. lim is where the enclosing document's elements end (the offset of its closing NUL), depth the nesting
\ so far (the top document is 1).
: _node ( d:bytes p:int t:int lim:int depth:int canon:bool -- any int )
  t 3 = t 4 = or [
    depth _max-depth > [ "nesting is deeper than " _max-depth int>str cat " levels" cat p _fail ] when
    d p lim _i32 :> size
    size 5 < [ "a document length of " size int>str cat " is below the minimum of 5" cat p _fail ] when
    p size + :> end
    end lim > [
      "a document length of " size int>str cat " runs past the end of the data or of the enclosing value" cat p _fail
    ] when
    d end 1 - nth 0 <> [ "a document does not end with a NUL byte" end 1 - _fail ] when
    end 1 - :> stop
    [ p 4 + [ dup stop < ] [
        :> q
        d q nth :> et
        d q 1 + stop _cstr :> vp :> name
        d vp et stop depth 1 + canon recurse :> after :> val
        { name val } emit
        after
      ] while drop ] collect :> items
    t 4 = [ items [ 1 nth ] map ] [
      items >record :> rec
      rec keys len items len <> [ "a key is repeated in a document" p _fail ] when
      rec ] if
    end exit
  ] when
  t 15 = [
    depth _max-depth > [ "nesting is deeper than " _max-depth int>str cat " levels" cat p _fail ] when
    d p lim _i32 :> total
    total 14 < [ "a code with scope length of " total int>str cat " is below the minimum of 14" cat p _fail ] when
    p total + :> end
    end lim > [ "a code with scope length of " total int>str cat " runs past the end of the enclosing document" cat p _fail ] when
    d p 4 + end _string :> sp :> code
    d sp 3 end depth 1 + canon recurse :> after :> scope
    after end <> [ "the length of a code with scope does not match its contents" p _fail ] when
    { { "$code" code } { "$scope" scope } } >record end exit
  ] when
  d p t lim canon _scalar ;

\ ---- the words ----

\ One document at p, as the JSON value and the offset after it.
: _one ( d:bytes p:int canon:bool -- any int )
  d p 3 d len 1 canon _node ;

: decode ( data:bytes mode:choice{relaxed|canonical}=relaxed indent:int=4 -- str )
  "Read one BSON document (bsonspec.org 1.1) and write it as JSON text in MongoDB Extended JSON v2. mode relaxed (the default) writes an int32, an int64 and a finite double as JSON numbers (an int64 in all its digits) and a date from 1970 to 9999 as ISO 8601 text to the millisecond; canonical writes {\"$numberInt\":\"1\"}, {\"$numberLong\":\"1\"}, {\"$numberDouble\":\"1.0\"} and {\"$date\":{\"$numberLong\":\"ms\"}}. Both write NaN and the infinities as {\"$numberDouble\":\"NaN\"} (or \"Infinity\", \"-Infinity\"). The same in both modes: ObjectId {\"$oid\":hex}, binary {\"$binary\":{\"base64\":..,\"subType\":hex}} (subtype 2 is shown without its inner length), regular expression {\"$regularExpression\":{\"pattern\":..,\"options\":..}}, timestamp {\"$timestamp\":{\"t\":N,\"i\":N}}, decimal128 {\"$numberDecimal\":text}, JavaScript code {\"$code\":..} (with {\"$scope\":{...}} when it has a scope), symbol {\"$symbol\":..}, DBPointer {\"$dbPointer\":{\"$ref\":..,\"$id\":{\"$oid\":..}}}, undefined {\"$undefined\":true}, {\"$minKey\":1}, {\"$maxKey\":1}, null as null, an array as an array (its keys are not checked). A repeated key in a document, text that is not UTF-8, a length that does not fit, a boolean other than 0 and 1, an unknown element type, nesting deeper than 64 levels, empty input and bytes after the document are E_COERCE with the offset. indent is the spaces per level (default 4; 0 gives compact text)." doc
  "Data format" category
  data len 5 < [ "the data is shorter than the 5 bytes of an empty document" 0 _fail ] when
  data 0 mode "canonical" = _one :> next :> value
  next data len <> [ "unexpected data after the document (" data len next - int>str cat " bytes; decode-all reads several documents)" cat next _fail ] when
  value indent json:stringify ;

META: decode
  use-when "You have one BSON document, as bytes from a MongoDB dump, wire message or file, and want it as JSON text." ;
  param mode "relaxed writes plain JSON numbers and ISO dates; canonical writes every number and date with its type." ;
  param indent "Spaces per level; 0 writes compact JSON." ;
  see-also bson:decode-all ;
  link "https://bsonspec.org/spec.html" "BSON specification" ;
  link "https://github.com/mongodb/specifications/blob/master/source/extended-json/extended-json.md" "MongoDB Extended JSON specification" ;
  checks input binary ;
  expects "BSON data" ;
;

: decode-all ( data:bytes mode:choice{relaxed|canonical}=relaxed indent:int=4 -- str )
  "Read a run of concatenated BSON documents (a mongodump .bson file, a stream of documents) and write them as a JSON array of Extended JSON v2 values, in the shapes of decode. Empty input gives []. A document that is cut short or bytes that do not form whole documents are E_COERCE with the offset." doc
  "Data format" category
  mode "canonical" = :> canon
  [ 0 [ dup data len < ] [
      :> p
      data p canon _one :> next :> value
      value emit
      next
    ] while drop ] collect indent json:stringify ;

META: decode-all
  use-when "You have a file of concatenated BSON documents, such as a mongodump collection, and want them as a JSON array." ;
  param mode "relaxed writes plain JSON numbers and ISO dates; canonical writes every number and date with its type." ;
  param indent "Spaces per level; 0 writes compact JSON." ;
  see-also bson:decode ;
  link "https://bsonspec.org/spec.html" "BSON specification" ;
  checks input binary ;
  expects "BSON data" ;
;
