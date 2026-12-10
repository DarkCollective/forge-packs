\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ yenc: yEnc 1.3, the binary-to-text encoding of Usenet. Each byte is shifted by 42 and the critical characters (NUL,
\ line feed, carriage return and =) are escaped with =, so the text is about as long as the data. A whole yEnc block has
\ the lines =ybegin and =yend, which carry the size and the CRC-32 of the data. Written in FL on the core words, with the
\ escaping done on whole texts (translate, split and join) rather than byte by byte; no primitives. Errors are raised
\ with fail-coerce and fail-range.
IN: yenc

USING: crc ;

\ ---- tables ----

\ The byte shifted by 42 (what the encoder writes), and its inverse.
MEMO: _shift ( -- bytes )
  0 256 range [ 42 + 255 band ] map list>bytes ;

MEMO: _unshift ( -- bytes )
  0 256 range [ 42 - 255 band ] map list>bytes ;

\ The character that follows the = of an escape, back to the shifted byte, and then to the data byte.
MEMO: _unescape ( -- bytes )
  0 256 range [ 106 - 255 band ] map list>bytes ;

\ ---- encode ----

\ The text with every critical character written as an escape: = and then the character plus 64. The = comes first,
\ so that the escapes made after it are not escaped again.
: _escape ( text:str -- str )
  text "=" split "=}" join
  "\u{0}" split "=@" join
  "\n" split "=J" join
  "\r" split "=M" join ;

\ The escape of one character code.
: _pair ( code:int -- str )
  { 61 code 64 + 255 band } codes>str ;

\ The line, with its first character escaped when it is a tab, a space or a dot and its last when it is a tab or a
\ space and the line is full (a news server or a mail program may strip them or take a dot for the end of the article).
\ A character that is already escaped is never a tab, space or dot.
: _edges ( line:str full:bool -- str )
  line len :> n
  line str>codes :> codes
  codes first :> a
  codes last :> z
  { 9 32 46 } a contains? [ a _pair ] [ line 0 1 slice ] if
  line 1 n 1 - 1 max slice cat
  {
    [ n 1 = ] [ "" ]
    [ full { 9 32 } z contains? and ] [ z _pair ]
    [ line n 1 - n slice ]
  } cond cat ;

\ Where the line that starts at p ends: after room characters of the text, or one more when that would split an escape.
: _line-end ( text:str p:int room:int -- int )
  p room + text len min :> e
  text e 1 - nth "=" = [ e 1 + ] [ e ] if ;

\ Writes the line that starts at p, ended by a carriage return and a line feed, and leaves where the next starts. An
\ escaped first character takes two of the per characters of the line, so there is room for one less.
: _emit-line ( text:str per:int p:int -- int )
  text p p 1 + slice latin1>bytes 0 nth :> first
  { 9 32 46 } first contains? :> special
  per special [ 1 - ] when :> room
  text p room _line-end :> e
  text p e slice p room + text len <= _edges latin1>bytes emit-all
  "\r\n" str>bytes emit-all
  e ;

\ The encoded lines of the data.
: _lines ( data:bytes per:int -- bytes )
  data _shift translate bytes>latin1 _escape :> text
  [ 0 [ dup text len < ] [ text per rot _emit-line ] while drop ] collect-bytes ;

: _check-name ( name:str -- )
  name len 0 =
  [ "the file name cannot be empty" fail-range ] when
  name str>codes [ dup 32 < swap 127 = or ] any?
  [ "the file name cannot contain a control character" fail-range ] when ;

\ The CRC-32 of the data as eight lower case hex digits.
: _crc ( data:bytes -- str )
  data "CRC-32" crc:checksum bytes>hex ;

: encode ( data:bytes name:str="data" line-length:int[2..998]=128 framing:bool=true -- bytes )
  "Encode bytes as yEnc 1.3 text. Each byte plus 42 is written as one character, except that NUL, line feed, carriage return and = are written as = and the character plus 64 (and a tab, space or dot in the first column of a line and a tab or space in the last column of a full line, the same way). Lines are ended by a carriage return and a line feed and hold line-length characters, one more when that would split an escape. With framing the data are preceded by the line =ybegin line=<line-length> size=<size> name=<name> and followed by the line =yend size=<size> crc32=<CRC-32 of the data as eight hex digits>, as the yEnc 1.3 specification asks; without it only the data lines are given. The name is written as UTF-8. The empty input gives only the framing lines." doc
  "Encodings" category
  name _check-name
  data len :> n
  data line-length _lines :> body
  framing
  [
    "=ybegin line=" line-length int>str cat " size=" cat n int>str cat " name=" cat name cat "\r\n" cat str>bytes
    body cat
    "=yend size=" n int>str cat " crc32=" cat data _crc cat "\r\n" cat str>bytes cat
  ]
  [ body ] if ;

META: encode
  use-when "You need to send binary data as text with little overhead, as Usenet binaries are posted, or to produce a yEnc block for a newsreader." ;
  param name "The file name written in the =ybegin line (as UTF-8)." ;
  param line-length "The number of characters on a line before the break: 128 is the usual value, 2 to 998 are allowed. A line may hold one more, so that an escape is not split." ;
  param framing "Write the =ybegin and =yend lines, with the size and the CRC-32. Off, only the data lines are written." ;
  inverse decode ;
  see-also uuencode:encode base64:encode crc:checksum ;
  link "https://web.archive.org/web/20090226060014/http://www.yenc.org/yenc-draft.1.3.txt" "The yEnc 1.3 specification" ;
  link "https://en.wikipedia.org/wiki/Yenc" "yEnc on Wikipedia" ;
;

\ ---- decode ----

\ The bytes of the text of the data lines: every = and the character after it is one byte, every other character one
\ byte shifted by 42. An = that ends the text, or is followed by another =, is an error.
: _unescape-text ( text:str -- bytes )
  text "=" split :> pieces
  pieces 1 pieces len slice :> escaped
  escaped [ len 0 = ] any?
  [ "an = is not followed by an escaped character" fail-coerce ] when
  [
    pieces 0 nth latin1>bytes _unshift translate emit-all
    escaped [
      latin1>bytes :> b
      b 0 1 slice _unescape translate emit-all
      b 1 b len slice _unshift translate emit-all
    ] each
  ] collect-bytes ;

\ The text of the field key of a line (key=text, as the =yend line has), or the empty text when it has none.
: _field ( line:str key:str -- str )
  line " " split :> tokens
  key "=" cat :> prefix
  tokens [ prefix starts-with? ] find :> at
  tokens at 0 max nth :> token
  at 0 < [ "" ] [ token prefix len token len slice ] if ;

\ Checks the size and the CRC-32 of the =yend line against the decoded data. A part of a multi-part file has the CRC-32
\ of the part in pcrc32; crc32 is then that of the whole file, which the part cannot be checked against.
: _check-end ( end:str out:bytes part:bool -- )
  end "size" _field :> size
  size len 0 > [ size str>int out len <> [ "the size in the =yend line is not the size of the data" fail-coerce ] when ] when
  end "pcrc32" _field :> pcrc
  end "crc32" _field :> whole
  {
    [ pcrc len 0 > ] [ pcrc ]
    [ part ] [ "" ]
    [ whole ]
  } cond :> crc
  crc len 0 >
  [ crc 16 str>int-radix out "CRC-32" crc:checksum 0 4 be-bytes>int <>
    [ "the CRC-32 in the =yend line is not that of the data" fail-coerce ] when ] when ;

\ The data lines: not blank, not the =ypart line.
: _data-lines ( lines:list -- list )
  lines [ dup len 0 > swap "=ypart" starts-with? not and ] filter ;

\ A block with =ybegin and =yend lines. Lines before =ybegin and after =yend are ignored.
: _framed ( lines:list begin:int verify:bool -- bytes )
  lines begin 1 + lines len slice :> rest
  rest [ "=yend" starts-with? ] find :> at
  at 0 < [ "the =yend line is missing" fail-coerce ] when
  rest 0 at slice :> body
  body _data-lines "" join _unescape-text :> out
  verify [ rest at nth out body [ "=ypart" starts-with? ] any? _check-end ] when
  out ;

: decode ( data:bytes verify:bool=true -- bytes )
  "Decode yEnc text. The text may be a whole yEnc block, from the =ybegin line to the =yend line (a =ypart line after the =ybegin line is skipped, and lines before the =ybegin line and after the =yend line are ignored), or only its data lines. Line ends may be line feeds or carriage return and line feed. With verify, the size and the CRC-32 (crc32, or pcrc32 for a part) of the =yend line are checked against the decoded data, and a difference is an error; a block without =yend fields is not checked, and neither is text without framing. An = at the end of a line or before another = is an error." doc
  "Encodings" category
  data bytes>latin1 "\r\n" split "\n" join "\n" split :> lines
  lines [ "=ybegin " starts-with? ] find :> begin
  begin 0 <
  [ lines _data-lines "" join _unescape-text ]
  [ lines begin verify _framed ] if ;

META: decode
  use-when "You have yEnc text, such as a Usenet article body with =ybegin and =yend lines or only its data lines, and want the bytes it stands for." ;
  param verify "Check the size and the CRC-32 of the =yend line. Off, they are ignored." ;
  inverse encode ;
  see-also uuencode:decode base64:decode crc:checksum ;
  link "https://web.archive.org/web/20090226060014/http://www.yenc.org/yenc-draft.1.3.txt" "The yEnc 1.3 specification" ;
  link "https://en.wikipedia.org/wiki/Yenc" "yEnc on Wikipedia" ;
  expects "yEnc text" ;
;
