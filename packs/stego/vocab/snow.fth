\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ snow: hiding data in the white space at the ends of the lines of a text, in the format of SNOW (Steganographic Nature
\ Of Whitespace, Matthew Kwan, 1999; version 20130616, Apache-2.0; https://www.darkside.com.au/snow/, the sources as
\ copied at https://github.com/607011/snow, files main.c, encode.c, compress.c and encrypt.c). Only the plain mode is
\ written: no compression (-C) and no encryption (-p), which is what `snow -m message -l n cover out` writes and what
\ `snow out` reads. The message is cut into groups of 3 bits, taken from the high bit of each byte on (a last group is
\ padded with zero bits). A group is a number of 0 to 7 spaces, the first bit of the group being the low bit of the
\ number, and each run of spaces is ended by a tab. The data begins with one tab appended to a line; the runs follow
\ it, line after line, as many to a line as fit before column n (the line length, 80 unless asked; a tab goes to the
\ next multiple of 8 columns, the columns being counted in bytes), and when the cover has no more lines SNOW adds
\ empty ones. Every line of the cover loses its trailing white space and ends in a line feed. The reader looks at the
\ white space at the end of each line, skips the lines before the first one whose white space begins with a tab, and
\ reads the runs of spaces. Written in FL on the core words; no primitives. The work is done on the whole message at
\ once: the message is turned into one string of digits with big-number radix conversions; a line takes its share of
\ the digits by arithmetic on its width (every digit after the first of a line fills one whole cell of 8 columns, so
\ a line needs a look at only its first and its last digit); the runs are written with a few global replaces of the
\ digits; and the reader turns the text into classes (white space or not) so that the white space at the end of a
\ line is found with index-of. A 50 KB message takes some 2.3 million VM steps to encode (0.5 s) and 0.3 million to
\ decode (0.2 s). Errors are raised with fail-coerce and fail-range.
IN: snow

\ How the lines of the output end.
CHOICE: snow-newline
  option lf "A line feed, as SNOW writes them (what a reader of SNOW expects)." ;
  option crlf "A carriage return and a line feed, for a text that is to stay in the format of a DOS or Windows file." ;
;

\ ---- tables and numbers ----

\ A translate table that turns the digit characters 0 to 7 round, as the three bits of a group are read: the digit for
\ the bits b1 b2 b3 (b1 first) is 4 b1 + 2 b2 + b3 as an octal digit, and the number of spaces is b1 + 2 b2 + 4 b3. It
\ is its own inverse. Every other byte stays as it is.
MEMO: _flip-table ( -- bytes )
  0 256 range [
    :> b
    b 48 55 between? [ { 48 52 50 54 49 53 51 55 } b 48 - nth ] [ b ] if
  ] map list>bytes ;

\ A translate table that keeps the characters that matter to the reader of SNOW, the space, the tab, the line feed and
\ the carriage return, and turns every other byte into x: only the white space at the ends of the lines is wanted, and a
\ string of these classes can be searched with index-of instead of being walked a character at a time.
MEMO: _class-table ( -- bytes )
  0 256 range [ :> b { 9 10 13 32 } b index-of 0 < [ 120 ] [ b ] if ] map list>bytes ;

\ The column after n, the next multiple of 8 above it (a tab at the column n goes there).
: _tabpos ( n:int -- int )
  n 8 div 1 + 8 * ;

\ ---- the cover ----

\ Whether a code point is one of the four characters SNOW strips from the end of a line.
: _strip? ( c:int -- bool )
  c 32 = c 9 = or c 13 = or c 10 = or ;

\ The line without its trailing spaces, tabs and carriage returns.
: _rstrip ( s:str -- str )
  s rev [ _strip? not ] find :> k
  k 0 < [ "" ] [ s 0 s len k - slice ] if ;

\ The lines of a cover, each stripped: split at the line feeds, the empty piece after a last line feed dropped.
: _lines ( cover:str -- list )
  cover "\n" split :> raw
  raw last "" = [ raw 0 raw len 1 - slice ] [ raw ] if [ _rstrip ] map ;

\ The columns a line takes: a tab goes to the next multiple of 8, every other byte (SNOW works on bytes, so a character
\ of UTF-8 takes more than one) takes one.
: _width ( s:str -- int )
  s "\t" index-of 0 < [ s str>bytes len exit ] when
  s "\t" split :> parts
  parts len 1 - :> n
  parts 0 n slice 0 [ str>bytes len + _tabpos ] reduce
  parts last str>bytes len + ;

\ ---- encode ----

\ The numbers of spaces (as the digit characters 0 to 7, in bytes) of the 3-bit groups of a message, with the digit 0
\ of the tab that starts the data in front. Whole chunks of 1800 bytes (14 400 bits) are turned into octal digits as
\ one number each; a last chunk is padded with zero bits to a whole number of groups.
: _stream ( msg:bytes -- bytes )
  msg len :> n
  [
    0 n 1800 ceil-div range [
      :> i
      i 1800 * :> lo
      i 1 + 1800 * n min :> hi
      hi lo - 8 * :> bits
      bits 3 ceil-div :> digs
      msg lo hi lo - be-bytes>int digs 3 * bits - shl 1 digs 3 * shl + 8 int>str-radix
      1 over len slice str>bytes emit-all
    ] each
  ] collect-bytes
  _flip-table translate :> body
  { 48 } list>bytes body cat ;

\ How many of the digits of s from p on go on a line that has the text of width w, by the rules of SNOW: the first digit
\ needs w + d (d spaces; the tab when d is 0) to stay below the line length, the digits after it each take a cell of 8
\ columns, and a digit goes in when its spaces (and, for 0, its tab) end before the line length.
: _take ( s:bytes p:int w:int lim:int -- int )
  s p nth 48 - :> d
  d 0 > [ w d + lim < ] [ w _tabpos lim < ] if not [ 0 exit ] when
  s len p - 1 - :> rem
  lim 1 - 8 div :> cf
  w d + 8 div 1 + :> m1
  cf m1 - 0 max :> nfull
  nfull rem min :> take
  take 1 + :> cnt
  take nfull = rem nfull > and m1 cf <= and [
    s p 1 + nfull + nth 48 - :> e
    e 0 > e lim cf 8 * - < and [ cnt 1 + ] [ cnt ] if
  ] [ cnt ] if ;

\ One line of the output: emit the text of the line and the digits it takes, and move on to the next line. The text is
\ empty once the cover has no more lines.
: _line ( p:int i:int s:bytes lines:list lim:int -- int int )
  i lines len < [ lines i nth ] [ "" ] if :> text
  s p text _width lim _take :> cnt
  { text s p p cnt + slice bytes>latin1 } emit
  p cnt + i 1 + ;

\ The lines as one text: each ends in a line feed.
: _flat ( lines:list -- str )
  lines len 0 = [ "" ] [ lines "\n" join "\n" cat ] if ;

\ The digits of the lines (their characters 0 to 7 and a line feed after each line) written as runs: each digit is its
\ spaces and a tab, and the tab after the last run of a line is not written when the run has spaces.
: _runs ( digits:str -- str )
  0 8 range digits [ :> k 48 k + cp>str split " " k repeat-str "\t" cat join ] reduce
  " \t\n" split " \n" join ;

: encode ( message:bytes cover:str="" line-length:int=80 newline:choice<snow-newline>=lf -- str )
  "Hide the input bytes in the white space at the ends of the lines of a cover text, in the format of SNOW (Matthew Kwan; plain mode: no compression and no encryption), as `snow -m message -l line-length cover out` writes it. The message is cut into groups of 3 bits (the high bit of the first byte first, a last group padded with zero bits); a group is 0 to 7 spaces, the first bit being the low bit of the number, and a tab ends each run. A tab appended to a line marks where the data starts, and the runs follow it, as many to a line as fit before column line-length (the width of a tab is up to the next multiple of 8, and a byte counts as one column). If the cover has too few lines, empty lines are added, as SNOW does; a cover line that is too long to take any run is kept as it is. As SNOW does, every line of the cover loses the white space at its end and a missing line feed at the end of the text is added (a line feed, or a carriage return and a line feed with newline crlf, ends each line: SNOW itself writes only line feeds, and a cover with carriage returns comes back with line feeds). An empty message writes the cover with its lines cleaned and no data, as SNOW does. line-length is 9 or more: SNOW accepts 8 but then adds empty lines for ever. The cover may be empty. Chain text:encode or hex:decode to give the message as bytes." doc
  "Steganography" category
  line-length 9 < line-length 65536 > or [ "line-length is 9 to 65536" fail-range ] when
  cover _lines :> lines
  message len 0 = [ lines _flat ] [
    message _stream :> s
    s len :> n
    [ 0 0 [ over n < ] [ s lines line-length _line ] while drop2 ] collect :> pairs
    pairs len :> k
    pairs [ 1 nth ] map "\n" join "\n" cat _runs "\n" split :> runs
    [
      0 k range [ :> i pairs i nth first emit-all runs i nth emit-all "\n" emit-all ] each
      lines k lines len min lines len slice _flat emit-all
    ] collect-str
  ] if
  newline "crlf" = [ "\n" split "\r\n" join ] when ;

META: encode
  use-when "You want to hide a short message in the trailing white space of an ordinary text, in the format of the SNOW tool, so that snow can read it." ;
  param cover "The text the message is hidden in, one line per line; it may be empty, and SNOW adds lines when it is too short." ;
  param line-length "The column that the white space of a line must stay below, 80 as in SNOW (snow -l). 9 or more (SNOW's 8 never ends)." ;
  param newline "lf: line feeds end the lines, as SNOW writes them (the default). crlf: carriage return and line feed." ;
  inverse snow:decode ;
  see-also snow:decode snow:detect zerowidth:encode ;
  link "https://web.archive.org/web/20200701063014/www.darkside.com.au/snow/" "SNOW, by Matthew Kwan (archived page)" ;
  link "https://github.com/607011/snow" "A copy of the sources of SNOW 20130616" ;
  link "https://en.wikipedia.org/wiki/Steganography" "Steganography on Wikipedia" ;
;

\ ---- decode ----

\ The text as lines, each up to its first carriage return (SNOW stops reading a line at one).
: _read-lines ( text:str -- list )
  text "\r" index-of 0 < [ text ] [ text "\r\n" split "\n" join ] if :> t
  t "\n" split :> raw
  t "\r" index-of 0 < [ raw ] [ raw [ dup "\r" index-of :> k k 0 < [ ] [ 0 k slice ] if ] map ] if ;

\ The spaces and tabs at the end of a line of class characters (empty when it ends in anything else).
: _trail ( line:str -- str )
  line rev "x" index-of :> k
  line k 0 < [ 0 ] [ line len k - ] if line len slice ;

\ The numbers of spaces of the runs after the tab that starts the data, as the digit characters 0 to 7, one for each
\ run: none when no line has white space that begins with a tab. The white space of every line after it counts from its
\ first character, and a run of spaces at the end of a line is a run as well. A run of 8 or more spaces is E_COERCE.
: _values ( text:str -- str )
  text str>bytes _class-table translate bytes>latin1 _read-lines [ _trail ] map :> runs
  runs [ "\t" index-of 0 = ] find :> j
  j 0 < [ "" exit ] when
  runs j nth 1 over len slice :> head
  { head } runs j 1 + runs len slice cat "\n" join "\n" cat
  " \n" split " \t" join "\n" split "" join :> w
  w "        " index-of 0 < not [ "a run of 8 or more spaces is not SNOW data" fail-coerce ] when
  1 8 range rev w [ :> k " " k repeat-str "\t" cat split 48 k + cp>str join ] reduce
  "\t" split "0" join ;

\ The whole bytes of a string of octal digits (3 bits each, the first digit first), read as numbers in chunks of 5000
\ digits; the bits after the last whole byte are dropped, as SNOW does.
: _unoct ( oct:str -- bytes )
  oct len :> n
  [
    0 n 5000 ceil-div range [
      :> i
      oct i 5000 * i 1 + 5000 * n min slice :> piece
      piece len 3 * :> bits
      piece 8 str>int-radix bits 8 mod shr bits 8 div int>be-bytes emit-all
    ] each
  ] collect-bytes ;

: decode ( text:str -- bytes )
  "Read the message hidden by snow:encode or by SNOW (Matthew Kwan; plain mode: no compression and no encryption), as `snow text` writes it. The lines up to the first one whose trailing white space begins with a tab are skipped (they may end in ordinary spaces); that tab starts the data, and the white space at the end of every line from there on is read as runs of 0 to 7 spaces, each ended by a tab or by the end of the line, 3 bits to a run, the first bit being the low bit of the number of spaces; whole bytes are made of the bits, and the 1 or 2 bits left over are dropped. Carriage returns at the ends of lines are ignored. A text with no such tab gives no bytes. A run of 8 or more spaces is an error (E_COERCE), as it is for SNOW (Illegal encoding). A message that SNOW wrote with compression or a password is read as the bytes of that coding, not as the message." doc
  "Steganography" category
  text _values str>bytes _flip-table translate bytes>latin1 _unoct ;

META: decode
  use-when "You have a text that may carry a hidden message in the trailing spaces and tabs of its lines (SNOW), and want the bytes of the message." ;
  inverse snow:encode ;
  see-also snow:encode snow:detect zerowidth:decode ;
  link "https://web.archive.org/web/20200701063014/www.darkside.com.au/snow/" "SNOW, by Matthew Kwan (archived page)" ;
  link "https://github.com/607011/snow" "A copy of the sources of SNOW 20130616" ;
  expects "text with white space at the ends of lines" ;
;

\ ---- detect ----

: detect ( text:str -- int )
  "Count the bytes that snow:decode would read from the text: 0 when no line has white space that begins with a tab (the start of SNOW data), and otherwise the number of whole bytes in the runs after it. It does not fail on a bad run, and a text with an ordinary trailing tab (a table with an empty last column, say) can show a few bytes of nothing, so a small count is no proof of a hidden message; a large one is a sign. It costs the reading of the white space of each line, not the making of the bytes." doc
  "Steganography" category
  text _values len 3 * 8 div ;

META: detect
  use-when "You want to know whether a text carries SNOW data in the white space of its lines, and how many bytes, before you decode it." ;
  see-also snow:decode zerowidth:detect ;
  link "https://github.com/607011/snow" "A copy of the sources of SNOW 20130616" ;
;
