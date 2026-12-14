\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ crcsearch: find the parameters of an unknown CRC from messages with their CRCs, in the way of Greg Cook's CRC RevEng
\ (reveng.sourceforge.io). The input is text, one pair of a message and its CRC per line. The reading of the lines, the
\ known parameters and the records of the result are FL; the search is one private primitive, _search
\ (src/prims/crcsearch.ts), whose header describes the method: the xor of two messages of one length cancels init and
\ xorout, so the polynomial divides a polynomial built from the pair, and is found as a divisor of the gcd of those over
\ all pairs; init and xorout are then solved and every message is checked with the forward model. With no two messages of
\ one length, a width of up to 16 bits is searched over every polynomial (at least 3 messages are then needed). The names
\ are those of the catalogue (util:crc-presets); the primary name of an entry is the one the catalogue gives it.
IN: crcsearch

\ The names the catalogue puts first among the several it gives to one algorithm (the others are its aliases), one per
\ line, a line feed on each side.
MEMO: _primary ( -- str )
  "\nCRC-4/G-704\nCRC-5/EPC-C1G2\nCRC-5/G-704\nCRC-6/G-704\nCRC-7/MMC\nCRC-8/I-432-1\nCRC-8/MAXIM-DOW\nCRC-8/SMBUS\nCRC-8/TECH-3250\nCRC-10/ATM\nCRC-11/FLEXRAY\nCRC-12/DECT\nCRC-12/UMTS\nCRC-15/CAN\nCRC-16/ARC\nCRC-16/DECT-R\nCRC-16/DECT-X\nCRC-16/GENIBUS\nCRC-16/IBM-3740\nCRC-16/IBM-SDLC\nCRC-16/ISO-IEC-14443-3-A\nCRC-16/KERMIT\nCRC-16/MAXIM-DOW\nCRC-16/MODBUS\nCRC-16/PROFIBUS\nCRC-16/SPI-FUJITSU\nCRC-16/UMTS\nCRC-16/XMODEM\nCRC-24/OPENPGP\nCRC-32/AIXM\nCRC-32/BASE91-D\nCRC-32/BZIP2\nCRC-32/CKSUM\nCRC-32/ISCSI\nCRC-32/ISO-HDLC\nCRC-32/JAMCRC\nCRC-32/XFER\nCRC-64/ECMA-182\nCRC-64/XZ\n" ;

\ A hex parameter as a number, or -1 when it is left empty.
: _hex-param ( s:str -- int )
  s strip-space :> t
  t len 0 = [ -1 ] [ t 16 str>int-radix ] if ;

\ A reflection parameter as 1, 0 or -1 (any).
: _flag ( s:str -- int )
  { [ s "true" = ] [ 1 ] [ s "false" = ] [ 0 ] [ -1 ] } cond ;

\ The line without a trailing carriage return and without blanks at either end.
: _clean ( line:str -- str )
  line "\r" split "" join [ 32 = ] trim-start [ 32 = ] trim-end ;

\ The message bytes and the CRC of one line: the CRC is the last word, the message is what comes before it.
: _pair ( line:str hex:bool -- list )
  line " " split :> parts
  parts len 2 < [ "crcsearch: a line needs a message and a CRC, separated by a space: " line cat fail-range ] when
  parts parts len 1 - nth :> crc
  parts 0 parts len 1 - slice " " join :> msg
  crc len 0 = [ "crcsearch: a line has no CRC after the message: " line cat fail-range ] when
  hex [ msg strip-space hex>bytes ] [ msg str>bytes ] if :> data
  crc 16 str>int-radix :> v
  { data v } ;

: _hex ( v:int w:int -- str )
  v w 7 + 8 div 2 * pad-hex upper ;

\ The primary name of a list of the catalogue names that fit, or the first, or "" when there is none.
: _name ( names:list -- str )
  names len 0 = [ "" ] [
    names [ :> n _primary "\n" n cat "\n" cat index-of 0 >= ] find :> i
    i 0 < [ names 0 nth ] [ names i nth ] if
  ] if ;

: _record ( row:list -- record )
  row 0 nth :> w
  row 7 nth :> text
  text len 0 = [ { } ] [ text "\n" split ] if :> names
  {
    { "name" names _name }
    { "names" names }
    { "width" w }
    { "poly" row 1 nth w _hex }
    { "init" row 2 nth w _hex }
    { "refin" row 3 nth 1 = }
    { "refout" row 4 nth 1 = }
    { "xorout" row 5 nth w _hex }
    { "ambiguous" row 6 nth 1 = }
  } >record ;

: search ( data:bytes width:int[1..64] format:choice{hex|text}=hex poly:str[0..32]="" init:str[0..32]="" refin:choice{any|true|false}=any refout:choice{any|true|false}=any xorout:str[0..32]="" limit:int[1..100]=10 -- list )
  "Find the parameters of an unknown CRC of the given width from messages and their CRCs. The data is text with one pair per line, the message and then the CRC in hex, separated by a space (at least 2 lines, no blank message). The message is hex text (format hex, white space ignored) or text taken as UTF-8 (format text, spaces allowed: the CRC is the last word of the line). Give the poly, init, xorout (hex) and the reflections that are known to narrow the search; leave the others empty or any. The result is a list of records, the most likely first (a catalogue algorithm first), with name (the catalogue name or empty), names (all its names), width, poly, init, xorout (hex), refin, refout and ambiguous. Messages of one length cannot tell init and xorout apart: then ambiguous is true, init is one choice and the catalogue algorithms that fit are listed; messages of several lengths settle both. Without two messages of one length, the width must be 16 or less and at least 3 messages are needed, else E_RANGE; E_RANGE too when a CRC does not fit the width or when no CRC of the width fits the pairs. A polynomial without the term 1 is not searched unless it is given. At most limit results." doc
  "Analysis" category
  data bytes>str "\n" split [ _clean ] map [ len 0 > ] filter :> lines
  lines [ format "hex" = _pair ] map :> pairs
  pairs [ 0 nth ] map :> msgs
  pairs [ 1 nth ] map :> crcs
  msgs crcs width
  poly _hex-param init _hex-param refin _flag refout _flag xorout _hex-param
  util:crc-presets limit crcsearch:_search
  [ _record ] map ;

META: search
  use-when "You have messages with their CRCs from a protocol or file format and want the CRC algorithm: polynomial, init, reflections and xorout, or its catalogue name." ;
  param width "Width of the CRC in bits, 1 to 64." ;
  param format "How the message of each line is written: hex text, or text (UTF-8)." ;
  param poly "The polynomial without its top bit, in hex, when known; empty to search for it." ;
  param init "The initial register value, in hex, when known; empty if not." ;
  param refin "Whether each input byte is reflected, when known; any to try both." ;
  param refout "Whether the register is reflected before xorout, when known; any to try both." ;
  param xorout "The value xored into the final register, in hex, when known; empty if not." ;
  param limit "The most results to give." ;
  see-also crc:custom crc:checksum ;
  link "https://reveng.sourceforge.io/crc-catalogue/" "Catalogue of parametrised CRC algorithms (Greg Cook)" ;
  link "https://reveng.sourceforge.io/" "CRC RevEng" ;
;
