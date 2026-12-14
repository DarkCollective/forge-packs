\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ ar: the Unix ar archive (the format of .a static libraries and .deb containers), one file in (ar:ar) or any
\ number out (ar:unar, ar:entry). FL on the core words, no primitives. The format: the line "!<arch>", then
\ members of a 60-byte ASCII header (name 16, mtime 12 and uid 6 and gid 6 in decimal, mode 8 in octal, size 10 in
\ decimal, the end marker "`" and a line feed) followed by the data, padded to an even length with a line feed.
\ Reading takes the GNU and System V names ("name/", and "/123" as an offset into the "//" table of long names),
\ the BSD names ("#1/123": the name is the first 123 bytes of the data) and plain names padded with spaces.
\ The symbol table members (GNU "/" and "/SYM64/", BSD "__.SYMDEF" and its variants) and the GNU long name table "//"
\ are not entries. Writing is the GNU form that GNU ar rc writes. An entry's data is a slice of the input.
IN: ar

\ ---- fields ----

\ The text of bytes h from to, without the spaces at either end (the fields are padded with spaces).
: _field ( h:bytes from:int to:int -- str )
  h from to slice bytes>latin1 [ 32 = ] trim-end [ 32 = ] trim-start ;

\ A number of a header field in the radix; an empty field is 0. Anything else than digits is E_COERCE.
: _num ( h:bytes from:int to:int radix:int what:str -- int )
  h from to _field :> t
  t len 0 = [ 0 exit ] when
  "ar header: bad " what cat " field (not an ar archive, or corrupt data)" cat :> msg
  [ t radix str>int-radix ] [ drop msg fail-coerce ] try
  dup 0 < [ msg fail-coerce ] when ;

\ A name that is text, from bytes with no declared encoding: UTF-8 when it is, else Latin-1.
: _text ( s:str -- str )
  s latin1>bytes util:text-lossless ;

\ ---- walking the headers ----

\ Fails unless the data starts with the ar magic.
: _check-magic ( data:bytes -- )
  data len 0 = [ "not ar data: the input is empty" fail-coerce ] when
  data len 8 < [ "not ar data: the input is shorter than the 8 byte magic" fail-coerce ] when
  data 0 8 slice "!<thin>\n" str>bytes = [
    "thin ar archives (members kept in other files) are not supported" fail-coerce
  ] when
  data 0 8 slice "!<arch>\n" str>bytes = not [ "not ar data: the magic !<arch> is missing" fail-coerce ] when ;

\ Emits the record of the header at p and returns the offset of the next one: the data that follows is padded to an
\ even length. Returns -1 at the end of the data. A last member whose padding byte is missing is read.
: _next ( data:bytes p:int verify:bool -- int )
  data len p - :> rest
  rest 0 <= [ -1 exit ] when
  rest 60 < [ "ar data is cut short: the last header is incomplete" fail-coerce ] when
  data p p 60 + slice :> h
  verify h 58 60 slice #[ 60 0a ] = not and [
    "ar header at offset " p int>str cat " has no end marker (not an ar archive, or corrupt data)" cat fail-coerce
  ] when
  h 48 58 _field len 0 = [
    "ar header at offset " p int>str cat " has no size (not an ar archive, or corrupt data)" cat fail-coerce
  ] when
  h 48 58 10 "size" _num :> size
  p 60 + size + data len > [ "ar data is cut short: a member's data ends early (truncated)" fail-coerce ] when
  { { "raw" h 0 16 _field }
    { "size" size }
    { "mtime" h 16 28 10 "mtime" _num }
    { "mode" h 40 48 8 "mode" _num 4095 band }
    { "start" p 60 + } }
  >record emit
  p 60 + size + size 2 mod + ;

\ The headers of all the members, in order, as records.
: _headers ( data:bytes verify:bool -- list )
  data _check-magic
  [ 8 [ dup 0 >= ] [ data swap verify _next ] while drop ] collect ;

\ ---- names ----

\ The name of a GNU long name at offset off of the table member t (up to its line feed, without the slash that ends it).
: _long-name ( data:bytes t:record off:int -- str )
  t "start" get :> s
  t "size" get :> n
  off n >= [ "the ar long name offset " off int>str cat " is outside the // table" cat fail-coerce ] when
  data s off + s n + slice :> rest
  rest 10 index-of :> e
  rest 0 e 0 < [ rest len ] [ e ] if slice bytes>latin1 :> nm
  nm "/" ends-with? [ nm 0 nm len 1 - slice ] [ nm ] if _text ;

\ True for the members that are not entries: the symbol tables and the table of long names.
: _meta? ( raw:str -- bool )
  raw "/" = raw "//" = or raw "/SYM64/" = or ;

: _bsd? ( raw:str -- bool )
  raw "#1/" starts-with? raw len 3 > and ;

: _gnu-long? ( raw:str -- bool )
  raw "/" starts-with? raw len 1 > and [ raw 1 raw len slice util:digits? ] [ false ] if ;

\ The record of an entry: the name and the data from dstart on, dsize bytes.
: _record ( data:bytes m:record name:str dstart:int dsize:int -- record )
  { { "name" name }
    { "size" dsize }
    { "dir" false }
    { "mtime" m "mtime" get }
    { "mode" m "mode" get }
    { "data" data dstart dstart dsize + slice } }
  >record ;

\ The BSD form: the name is the first n bytes of the data (padded with NULs).
: _bsd-record ( data:bytes m:record -- any )
  m "raw" get :> raw
  raw 3 raw len slice str>int :> n
  n m "size" get > [ "the ar BSD name (#1/" n int>str cat ") is longer than the member" cat fail-coerce ] when
  m "start" get :> s
  data s s n + slice bytes>latin1 "\x00" split 0 nth _text :> name
  name "__.SYMDEF" starts-with? [ { } ] [ data m name s n + m "size" get n - _record ] if ;

\ The GNU form: the name is in the // table at the offset after the slash.
: _gnu-record ( data:bytes metas:list t:int m:record -- any )
  m "raw" get :> raw
  t 0 < [ "the ar member " raw cat " names a long name, but there is no // table" cat fail-coerce ] when
  data metas t nth raw 1 raw len slice str>int _long-name :> name
  data m name m "start" get m "size" get _record ;

\ The plain form: name/ or the name itself.
: _plain-record ( data:bytes m:record -- any )
  m "raw" get :> raw
  raw "/" ends-with? [ raw 0 raw len 1 - slice ] [ raw ] if _text :> name
  name "__.SYMDEF" starts-with? [ { } ] [ data m name m "start" get m "size" get _record ] if ;

\ The record of member i, or an empty list when it is not an entry. t is the index of the // table (-1 when there is none).
: _entry ( data:bytes metas:list t:int i:int -- any )
  metas i nth :> m
  m "raw" get :> raw
  {
    [ raw _meta? ] [ { } ]
    [ raw _bsd? ] [ data m _bsd-record ]
    [ raw _gnu-long? ] [ data metas t m _gnu-record ]
    [ data m _plain-record ]
  } cond ;

: _entries ( data:bytes verify:bool -- list )
  data verify _headers :> metas
  metas [ "raw" get "//" = ] find :> t
  0 metas len range [ :> i data metas t i _entry ] map
  [ type "record" = ] filter ;

\ ---- reading ----

: unar ( data:bytes verify:bool=true -- list )
  "List an ar archive: one record per member in archive order, with name, size, dir (always false), mtime (Unix seconds), mode (the permission bits, 0 to 4095) and data. Read are the GNU and System V names (name/ and, for a longer name, an offset /123 into the // table), the BSD names (#1/123: the name is at the start of the data, and size is the size without it) and names padded with spaces. The symbol table (the member named / or /SYM64/ in GNU archives, __.SYMDEF and its variants in BSD ones) and the // table of long names are not listed. Thin archives (!<thin>) are E_COERCE. With verify (the default) every header must end with the marker backquote and line feed (E_COERCE); off, a damaged marker is ignored. Empty input, a wrong magic, a bad number or data that ends early is E_COERCE. A member's data is a slice of the input, so the total is never above the input. Use ar:entry to go on with one file." doc
  "Compression" category
  data verify _entries ;

META: unar
  use-when "You have an ar archive (a .a library, the members of a .deb) and want to list its members and read their data." ;
  param verify "Check that each header ends with its marker; off, a damaged marker is read anyway." ;
  see-also ar:entry ar:ar tar:untar ;
  link "https://en.wikipedia.org/wiki/Ar_(Unix)" "ar on Wikipedia" ;
;

: entry ( data:bytes name:str verify:bool=true -- bytes )
  "The bytes of one member of an ar archive, found by its name exactly as ar:unar lists it (the first, if the name is repeated). A name that is not there is E_RANGE and the message lists the first members. verify and damaged data are as for ar:unar." doc
  "Compression" category
  data verify _entries name util:pick-named "data" get ;

META: entry
  use-when "You have an ar archive and want one member from it, found by its exact name." ;
  param name "The member's name as unar lists it, for example libfoo.o." ;
  param verify "Check each header's end marker." ;
  see-also ar:unar ar:ar ;
  link "https://en.wikipedia.org/wiki/Ar_(Unix)" "ar on Wikipedia" ;
;

\ ---- writing ----

\ A field: the decimal or octal text of v, padded with spaces to w bytes; E_RANGE when it is wider.
: _dec ( v:int radix:int w:int what:str -- bytes )
  v radix int>str-radix :> t
  t len w > [ what " does not fit its ar header field" cat fail-range ] when
  t w util:pad-right str>bytes ;

: _ar-name ( s:str -- bytes )
  s str>bytes
  dup len 0 = [ "the file name cannot be empty" fail-range ] when
  dup len 255 > [ "the file name is longer than 255 bytes" fail-range ] when
  dup #[ 00 ] util:contains-bytes? [ "the file name cannot contain a NUL character" fail-range ] when
  dup #[ 2f ] util:contains-bytes? [ "the file name cannot contain a slash (an ar member has no folder)" fail-range ] when ;

\ The bytes b with spaces added at the right up to w bytes.
: _sp ( b:bytes w:int -- bytes )
  b " " w b len - 0 max repeat-str str>bytes cat ;

\ A header: the name field (16 bytes, ready), mtime, uid, gid, mode and size.
: _header ( name:bytes mtime:int uid:int gid:int mode:int size:int -- bytes )
  name mtime 10 12 "mtime" _dec cat uid 10 6 "uid" _dec cat gid 10 6 "gid" _dec cat
  mode 8 8 "mode" _dec cat size 10 10 "size" _dec cat #[ 60 0a ] cat ;

\ The data, with the line feed that pads it to an even length.
: _padded ( b:bytes -- bytes )
  b len 2 mod 0 = [ b ] [ b #[ 0a ] cat ] if ;

\ The // member that holds one long name: its header has blank fields, its size counts the padding as GNU ar does.
: _table-member ( table:bytes -- bytes )
  "//" str>bytes 48 _sp table len 2 mod table len + int>str str>bytes 10 _sp cat #[ 60 0a ] cat
  table _padded cat ;

: ar ( data:bytes filename:str="file.txt" mode:int=420 mtime:int=0 uid:int=0 gid:int=0 -- bytes )
  "An ar archive (the GNU form) holding the input as one member named filename. The header holds the permission bits mode (420 is 0644, written in octal as GNU ar does), the Unix time mtime (0 by default, so the output is the same on every run), uid and gid (0). A name of up to 15 bytes is written as name/ in the header; a longer one (up to 255) goes into a // table of long names as GNU ar rc writes it (first in the archive), and the member is named by its offset (/0). An empty name, a NUL or a slash is E_RANGE, and so is a mode, id, time or size that does not fit its field (the size is up to 9999999999). No symbol table is written (GNU ar rc writes one only for object files). GNU ar, bsdtar and Python read the output." doc
  "Compression" category
  mode 0 4095 "mode" check-int-range
  uid 0 999999 "uid" check-int-range
  gid 0 999999 "gid" check-int-range
  mtime 0 999999999999 "mtime" check-int-range
  data len 0 9999999999 "the size" check-int-range
  filename _ar-name :> nb
  "!<arch>\n" str>bytes
  nb len 15 > [
    nb #[ 2f 0a ] cat _table-member cat
    "/0" str>bytes 16 _sp
  ] [
    nb #[ 2f ] cat 16 _sp
  ] if
  mtime uid gid mode data len _header cat
  data _padded cat ;

META: ar
  use-when "You have bytes and need an ar archive holding them as one member with a given name, for example to pass to a tool that reads ar." ;
  param filename "The name of the member (UTF-8, up to 255 bytes, no slash)." ;
  param mode "The permission bits, 0 to 4095 (420 is 0644)." ;
  param mtime "The modification time in Unix seconds; 0 keeps the output the same on every run." ;
  param uid "The owner's user id (0 to 999999)." ;
  param gid "The owner's group id (0 to 999999)." ;
  checks output magic-bytes "213c617263683e0a" ;
  see-also ar:unar ar:entry ;
  link "https://en.wikipedia.org/wiki/Ar_(Unix)" "ar on Wikipedia" ;
;
