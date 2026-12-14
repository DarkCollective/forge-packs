\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ cpio: the cpio archive, one file in (cpio:cpio) or any number out (cpio:uncpio, cpio:entry). FL on the core words,
\ no primitives. Every format of the cpio family is read: the "new ASCII" newc (magic 070701, a 110 byte header of
\ 13 fields of 8 hex digits, names and data padded to 4 bytes), the "new CRC" form (070702, the same header, whose
\ check field holds the sum of the data bytes), the portable ASCII odc (070707, a 76 byte header of octal fields, no
\ padding) and the old binary form (the 16-bit magic 070707, a 26 byte header, in either byte order, names and data
\ padded to 2 bytes; the 32-bit fields are two words, the high one first). The archive ends at the entry named
\ TRAILER!!! (what follows it is ignored) or at the end of the data. Writing is newc. An entry's data is a slice of the
\ input, so the total of all entries can never pass the input length.
IN: cpio

\ ---- numbers ----

\ A number of the header in the radix: digits only, else E_COERCE.
: _num ( s:str radix:int -- int )
  [ s radix str>int-radix ] [ drop "cpio header: bad number (not a cpio archive, or corrupt data)" fail-coerce ] try
  dup 0 < [ "cpio header: bad number (not a cpio archive, or corrupt data)" fail-coerce ] when ;

\ The ASCII field of h from to, as a number in the radix.
: _asc ( h:bytes from:int to:int radix:int -- int )
  h from to slice bytes>latin1 radix _num ;

\ Field i (0 to 12) of a newc header: 8 hex digits after the 6 of the magic.
: _hex ( h:bytes i:int -- int )
  6 i 8 * + :> a
  h a a 8 + 16 _asc ;

\ The bytes of a field up to its first NUL.
: _cstr ( field:bytes -- bytes )
  field bytes>latin1 "\x00" split 0 nth latin1>bytes ;

\ ---- the headers ----

\ Fails unless the data starts with a cpio magic; the format: newc, crc, odc, le or be (the old binary forms).
: _format ( data:bytes -- str )
  data len 0 = [ "not cpio data: the input is empty" fail-coerce ] when
  data 0 data len 6 min slice :> head
  {
    [ head "070701" str>bytes = ] [ "newc" ]
    [ head "070702" str>bytes = ] [ "crc" ]
    [ head "070707" str>bytes = ] [ "odc" ]
    [ head 0 head len 2 min slice #[ c7 71 ] = ] [ "le" ]
    [ head 0 head len 2 min slice #[ 71 c7 ] = ] [ "be" ]
    [ "not cpio data: the magic is not 070701, 070702, 070707 or the binary one" fail-coerce ]
  } cond ;

: _check-magic ( data:bytes h:bytes n:int -- )
  data 0 n slice h 0 n slice = not [
    "cpio header with a different magic than the archive (not a cpio archive, or corrupt data)" fail-coerce
  ] when ;

\ The fields of the header at p of a newc or crc archive: hlen, mode, mtime, size, namesize and check.
: _newc ( data:bytes p:int -- record )
  data p 110 "cpio data" util:need-bytes
  data p p 110 + slice :> h
  data h 6 _check-magic
  { { "hlen" 110 }
    { "mode" h 1 _hex }
    { "mtime" h 5 _hex }
    { "size" h 6 _hex }
    { "namesize" h 11 _hex }
    { "check" h 12 _hex } }
  >record ;

: _odc ( data:bytes p:int -- record )
  data p 76 "cpio data" util:need-bytes
  data p p 76 + slice :> h
  data h 6 _check-magic
  { { "hlen" 76 }
    { "mode" h 18 24 8 _asc }
    { "mtime" h 48 59 8 _asc }
    { "size" h 65 76 8 _asc }
    { "namesize" h 59 65 8 _asc }
    { "check" 0 } }
  >record ;

\ Two words, the high one first, as one integer (word i of the header).
: _w32 ( h:bytes i:int be:bool -- int )
  h i be util:u16 65536 * h i 1 + be util:u16 + ;

: _bin ( data:bytes p:int be:bool -- record )
  data p 26 "cpio data" util:need-bytes
  data p p 26 + slice :> h
  data h 2 _check-magic
  { { "hlen" 26 }
    { "mode" h 3 be util:u16 }
    { "mtime" h 8 be _w32 }
    { "size" h 11 be _w32 }
    { "namesize" h 10 be util:u16 }
    { "check" 0 } }
  >record ;

: _fields ( data:bytes p:int fmt:str -- record )
  {
    [ fmt "newc" = fmt "crc" = or ] [ data p _newc ]
    [ fmt "odc" = ] [ data p _odc ]
    [ data p fmt "be" = _bin ]
  } cond ;

\ x rounded up to a multiple of al.
: _align ( x:int al:int -- int )
  x al + 1 - al div al * ;

: _alignment ( fmt:str -- int )
  {
    [ fmt "newc" = fmt "crc" = or ] [ 4 ]
    [ fmt "odc" = ] [ 1 ]
    [ 2 ]
  } cond ;

\ ---- walking the entries ----

\ Fails unless the sum of the data bytes (mod 2^32) is the check field of a crc entry.
: _verify-sum ( d:bytes check:int name:str -- )
  d bytes>list sum 4294967295 band check <> [
    "cpio crc entry " name cat " has a data checksum that does not match its header (corrupt data)" cat fail-coerce
  ] when ;

\ The record of an entry, or an empty list for what is not a file or a directory (links, devices, FIFOs, sockets).
: _record ( d:bytes f:record name:str -- any )
  f "mode" get :> mode
  mode 61440 band :> kind
  {
    [ kind 16384 = ] [
      { { "name" name } { "size" 0 } { "dir" true } { "mtime" f "mtime" get }
        { "mode" mode 4095 band } { "data" #[ ] } } >record
    ]
    [ kind 32768 = ] [
      { { "name" name } { "size" d len } { "dir" false } { "mtime" f "mtime" get }
        { "mode" mode 4095 band } { "data" d } } >record
    ]
    [ { } ]
  } cond ;

\ Emits the record of the entry at p (when it is a file or directory) and returns the offset of the next header. Returns -1 at
\ the end of the data or at the trailer.
: _step ( data:bytes p:int fmt:str verify:bool -- int )
  data len p - 0 <= [ -1 exit ] when
  data p fmt _fields :> f
  f "hlen" get p + :> nstart
  f "namesize" get :> ns
  ns 1 < [ "cpio header: the name size is 0 (not a cpio archive, or corrupt data)" fail-coerce ] when
  data nstart ns "cpio data" util:need-bytes
  data nstart nstart ns + slice _cstr :> nb
  nb "TRAILER!!!" str>bytes = [ -1 exit ] when
  fmt _alignment :> al
  nstart ns + al _align :> dstart
  f "size" get :> size
  data dstart size "cpio data" util:need-bytes
  data dstart dstart size + slice :> d
  nb util:text-lossless :> name
  fmt "crc" = verify and [ d f "check" get name _verify-sum ] when
  d f name _record dup type "record" = [ emit ] [ drop ] if
  dstart size + al _align ;

: _entries ( data:bytes verify:bool -- list )
  data _format :> fmt
  [ 0 [ dup 0 >= ] [ data swap fmt verify _step ] while drop ] collect ;

\ ---- reading ----

: uncpio ( data:bytes verify:bool=true -- list )
  "List a cpio archive: one record per file or directory in archive order, with name, size, dir, mtime (Unix seconds), mode (the permission bits, 0 to 4095) and data (empty for a directory). Read are newc (070701), crc (070702), odc (070707, POSIX portable ASCII) and the old binary form in both byte orders; the format is found from the magic of the first header. Entries that are not files or directories (symbolic links, devices, FIFOs, sockets) are skipped; a file with hard links has its data only in the last link of the archive, so an earlier link has size 0. The archive ends at the entry TRAILER!!! (anything after it is ignored) or at the end of the data. With verify (the default) the data of a crc entry must add up (the sum of its bytes, mod 2^32) to the check field (E_COERCE); off, a wrong sum is ignored. Empty input, a wrong magic, a bad number or data that ends early is E_COERCE. An entry is a slice of the input, so the total is never above the input. Use cpio:entry to go on with one file." doc
  "Compression" category
  data verify _entries ;

META: uncpio
  use-when "You have a cpio archive (an initramfs, an RPM payload once decompressed, a .cpio file) and want to list its files and read their contents." ;
  param verify "Check the data sum of crc (070702) entries; off, a wrong sum is read anyway." ;
  see-also cpio:entry cpio:cpio tar:untar ;
  link "https://en.wikipedia.org/wiki/Cpio" "cpio on Wikipedia" ;
;

: entry ( data:bytes name:str verify:bool=true -- bytes )
  "The bytes of one file of a cpio archive, found by its name exactly as cpio:uncpio lists it (the first, if the name is repeated). A name that is not there is E_RANGE and the message lists the first entries. verify and damaged data are as for cpio:uncpio." doc
  "Compression" category
  data verify _entries name util:pick-named "data" get ;

META: entry
  use-when "You have a cpio archive and want one file from it, found by its exact name." ;
  param name "The file's name as uncpio lists it, for example etc/hostname." ;
  param verify "Check the data sum of crc entries." ;
  see-also cpio:uncpio cpio:cpio ;
  link "https://en.wikipedia.org/wiki/Cpio" "cpio on Wikipedia" ;
;

\ ---- writing ----

\ v as 8 hex digits (lower case).
: _hex8 ( v:int -- bytes )
  v 16 int>str-radix :> t
  "0" 8 t len - repeat-str t cat str>bytes ;

: _cpio-name ( s:str -- bytes )
  s str>bytes
  dup len 0 = [ "the file name cannot be empty" fail-range ] when
  dup len 255 > [ "the file name is longer than 255 bytes" fail-range ] when
  dup #[ 00 ] util:contains-bytes? [ "the file name cannot contain a NUL character" fail-range ] when
  dup "TRAILER!!!" str>bytes = [ "the file name TRAILER!!! is the end of a cpio archive" fail-range ] when ;

\ Bytes b with NULs added up to a multiple of 4 in length.
: _pad4 ( b:bytes -- bytes )
  b len 4 _align b len - zero-bytes b swap cat ;

\ A newc header with the name and the NUL that ends it, padded: ino, mode, uid, gid, nlink, mtime, size.
: _header ( name:bytes ino:int mode:int uid:int gid:int nlink:int mtime:int size:int -- bytes )
  "070701" str>bytes
  ino _hex8 cat mode _hex8 cat uid _hex8 cat gid _hex8 cat nlink _hex8 cat mtime _hex8 cat size _hex8 cat
  0 _hex8 cat 0 _hex8 cat 0 _hex8 cat 0 _hex8 cat
  name len 1 + _hex8 cat 0 _hex8 cat
  name cat #[ 00 ] cat _pad4 ;

: cpio ( data:bytes filename:str="file.txt" mode:int=420 mtime:int=0 uid:int=0 gid:int=0 -- bytes )
  "A cpio archive (newc, 070701) holding the input as one file named filename, then the TRAILER!!! entry. The header holds the permission bits mode (420 is 0644) with the file type of a regular file, the Unix time mtime (0 by default, so the output is the same on every run), uid and gid (0), inode 1, one link and the device numbers 0; the name and the data are padded to 4 bytes. The archive is not padded to a block size as GNU cpio does. A name of up to 255 bytes is written as given. An empty name, a NUL, the name TRAILER!!! or a mode, id, time or size that does not fit its field (up to 4294967295) is E_RANGE. GNU cpio, bsdtar, the Linux kernel's initramfs reader and Python read the output." doc
  "Compression" category
  mode 0 4095 "mode" check-int-range
  uid 0 4294967295 "uid" check-int-range
  gid 0 4294967295 "gid" check-int-range
  mtime 0 4294967295 "mtime" check-int-range
  data len 0 4294967295 "the size" check-int-range
  filename _cpio-name 1 mode 32768 bor uid gid 1 mtime data len _header
  data _pad4 cat
  "TRAILER!!!" str>bytes 0 0 0 0 1 0 0 _header cat ;

META: cpio
  use-when "You have bytes and need a cpio archive holding them as one file with a given name, for example to build an initramfs." ;
  param filename "The name of the file in the archive (UTF-8, up to 255 bytes)." ;
  param mode "The permission bits, 0 to 4095 (420 is 0644)." ;
  param mtime "The modification time in Unix seconds; 0 keeps the output the same on every run." ;
  param uid "The owner's user id (0 to 4294967295)." ;
  param gid "The owner's group id (0 to 4294967295)." ;
  checks output magic-bytes "303730373031" ;
  see-also cpio:uncpio cpio:entry ;
  link "https://en.wikipedia.org/wiki/Cpio" "cpio on Wikipedia" ;
;
