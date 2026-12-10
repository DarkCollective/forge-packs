\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ uuencode: uuencode, the old Unix-to-Unix encoding, with its begin and end lines (a "uuencoded" file as sent by mail
\ and Usenet) and also the bare body lines. The same code serves xxencode (the xxencode vocabulary), which differs only
\ in its alphabet. Written in FL on the core words: uuencode is Base64 with another alphabet, so the regrouping of
\ three bytes into four 6-bit symbols is base64:encode and base64:decode, and the symbols are mapped to and from the
\ alphabet with translate. No primitives. Errors are raised with fail-coerce and fail-range.
IN: uuencode

USING: base64 ;

\ The alphabet of a uuencoded line.
CHOICE: uuencode-alphabet
  option uu "The uuencode alphabet: the characters from space to underscore, with the grave accent for zero." ;
  option xx "The xxencode alphabet: plus, minus, the digits, then upper case and lower case letters." ;
;

\ ---- alphabets and tables ----

\ The Base64 alphabet, in the order of the symbol values 0 to 63.
: _b64 ( -- bytes )
  "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/" str>bytes ;

\ The 64 characters of the alphabet, as bytes, in the order of the symbol values.
: _alphabet ( alphabet:str -- bytes )
  alphabet "xx" =
  [ "+-0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz" str>bytes ]
  [ { 96 } 33 96 range cat list>bytes ] if ;

\ The symbol value of character c of the alphabet, or -1. The classic uuencode wrote a space for zero, so a space is
\ also zero when the alphabet is that of uuencode (its zero is the grave accent, 96).
: _value ( c:int alpha:bytes -- int )
  alpha c index-of :> v
  {
    [ v 0 >= ] [ v ]
    [ c 32 = alpha 0 nth 96 = and ] [ 0 ]
    [ -1 ]
  } cond ;

\ ---- encode ----

\ The character of the alphabet for the Base64 character b (0 for a byte that is not one).
: _enc-char ( b:int alpha:bytes -- int )
  _b64 b index-of :> v
  v 0 < [ 0 ] [ alpha v nth ] if ;

\ The 256-byte table that maps Base64 characters to the characters of the alphabet.
: _enc-table ( alpha:bytes -- bytes )
  0 256 range [ alpha _enc-char ] map list>bytes ;

\ Line i of the encoded body: the length character, then the characters of the bytes of the line. enc is the whole
\ data as alphabet characters, four for every three bytes, per the number of data bytes of a full line.
: _line ( i:int enc:bytes alpha:bytes n:int per:int -- bytes )
  n i per * - per min :> count
  i per 3 div 4 * * :> at
  { alpha count nth } list>bytes
  enc at at count 3 ceil-div 4 * + slice cat ;

\ The lines of the body, each ended by a line feed, and then the line of zero length when the end is wanted.
: _body ( data:bytes alpha:bytes per:int end:bool -- bytes )
  data len :> n
  data { 0 0 } list>bytes 0 3 n 3 mod - 3 mod slice cat "standard" true base64:encode str>bytes
  alpha _enc-table translate :> enc
  [
    0 n per ceil-div range [ enc alpha n per _line emit-all "\n" str>bytes emit-all ] each
    end [ { alpha 0 nth } list>bytes emit-all "\n" str>bytes emit-all ] when
  ] collect-bytes ;

\ An encoded name or mode may not break the begin line.
: _check-name ( name:str -- )
  name len 0 =
  [ "the file name cannot be empty" fail-range ] when
  name str>codes [ dup 32 < swap 127 = or ] any?
  [ "the file name cannot contain a control character" fail-range ] when ;

: _check-mode ( mode:str -- )
  mode len dup 3 >= swap 4 <= and
  mode str>codes [ 48 55 between? ] all? and not
  [ "the mode must be three or four octal digits" fail-range ] when ;

: _check-line-length ( per:int -- )
  per 3 < per 63 > or per 3 mod 0 <> or
  [ "the line length must be a multiple of 3 from 3 to 63" fail-range ] when ;

: encode ( data:bytes name:str="data" mode:str="644" line-length:int[3..63]=45 framing:bool=true alphabet:choice<uuencode-alphabet>=uu -- str )
  "Encode bytes as uuencode text: each line holds a length character and the characters of up to line-length bytes, four characters for every three bytes, and the data ends with a line of zero length. With framing the text starts with the line begin <mode> <name> and ends with the line end, as the Unix uuencode program writes it; without it only the lines of the body are given, each ended by a line feed. The zero is the grave accent, as in modern uuencode (not a space, as in the oldest). The alphabet xx is that of xxencode. The empty input gives only the framing lines." doc
  "Encodings" category
  name _check-name
  mode _check-mode
  line-length _check-line-length
  alphabet _alphabet :> alpha
  data alpha line-length framing _body bytes>latin1 :> body
  framing
  [ "begin " mode cat " " cat name cat "\n" cat body cat "end\n" cat ]
  [ body ] if ;

META: encode
  use-when "You need to send binary data through a text-only channel the old Unix way, or to produce a uuencoded block for a system that still reads one." ;
  param name "The file name written in the begin line." ;
  param mode "The Unix file mode written in the begin line: three or four octal digits." ;
  param line-length "The number of data bytes on a full line: a multiple of 3 from 3 to 63. 45, the usual value, gives lines of 61 characters." ;
  param framing "Write the begin and end lines. Off, only the body lines are written." ;
  param alphabet "uu (the uuencode alphabet) or xx (the xxencode alphabet: see the xxencode vocabulary)." ;
  inverse decode ;
  see-also base64:encode ;
  link "https://en.wikipedia.org/wiki/Uuencoding" "Uuencoding on Wikipedia" ;
  link "https://pubs.opengroup.org/onlinepubs/9699919799/utilities/uuencode.html" "uuencode in POSIX" ;
  checks output charset " -~\n" ;
;

\ ---- decode ----

\ The lines of the text. A line ends with a line feed, which a carriage return may precede.
: _lines ( data:bytes -- list )
  data bytes>latin1 "\r\n" split "\n" join "\n" split ;

\ The Base64 character for each character of the alphabet; 255 for a byte that is not one.
: _dec-char ( c:int alpha:bytes -- int )
  c alpha _value :> v
  v 0 < [ 255 ] [ _b64 v nth ] if ;

: _dec-table ( alpha:bytes -- bytes )
  0 256 range [ alpha _dec-char ] map list>bytes ;

\ True for a line that starts the end of the data: the line of zero length.
: _zero-line? ( line:str alpha:bytes -- bool )
  line len 0 > [ line latin1>bytes 0 nth alpha _value 0 = ] [ false ] if ;

\ The bytes of one line: its length character and then the characters of the data, four for every three bytes. A line
\ that is shorter than its length says is read as if it ended in zeros (mailers strip trailing spaces), and one that
\ is longer may carry only zero characters after the data.
: _line-bytes ( line:str alpha:bytes table:bytes -- bytes )
  line latin1>bytes :> raw
  raw 0 nth alpha _value :> n
  n 0 < [ "a line does not start with a length character" fail-coerce ] when
  n 3 ceil-div 4 * :> need
  raw 1 raw len slice :> text
  need text len - 0 max :> short
  [ text emit-all short [ alpha 0 nth emit ] times ] collect-bytes :> padded
  padded need padded len slice [ alpha _value 0 = ] all?
  not [ "a line has characters after its data" fail-coerce ] when
  padded 0 need slice table translate :> symbols
  symbols 255 index-of -1 <> [ "a character is not in the alphabet" fail-coerce ] when
  symbols "standard" base64:decode 0 n slice ;

\ The lines of the body, up to the line of zero length, decoded and joined.
: _body-bytes ( lines:list alpha:bytes -- bytes )
  alpha _dec-table :> table
  lines [ alpha _zero-line? ] find :> stop
  lines 0 stop 0 < [ lines len ] [ stop ] if slice
  [ len 0 > ] filter
  [ alpha table _line-bytes ] map #[ ] bjoin ;

\ The begin line: begin, the mode as octal digits and the name, which may hold spaces.
: _check-begin ( line:str -- )
  line " " split :> parts
  {
    [ parts len 3 < ] [ true ]
    [ parts 2 nth len 0 = ]
  } cond
  [ "the begin line must be: begin, a mode of octal digits, a file name" fail-coerce ] when
  parts 1 nth :> mode
  mode len dup 3 >= swap 4 <= and mode str>codes [ 48 55 between? ] all? and not
  [ "the mode in the begin line must be three or four octal digits" fail-coerce ] when ;

\ The lines after the begin line, up to the end line.
: _framed ( lines:list first:int -- list )
  lines first nth _check-begin
  lines first 1 + lines len slice :> rest
  rest [ [ space? ] trim-end "end" = ] find :> at
  at 0 < [ "the end line is missing" fail-coerce ] when
  rest 0 at slice ;

\ The lines of the data: those between the begin line and the end line, or, when there is no begin line, all of them.
: _data-lines ( lines:list -- list )
  lines [ len 0 > ] find :> first
  {
    [ first 0 < ] [ lines ]
    [ lines first nth "begin " starts-with? ] [ lines first _framed ]
    [ lines first lines len slice ]
  } cond ;

: decode ( data:bytes alphabet:choice<uuencode-alphabet>=uu -- bytes )
  "Decode uuencode text. The text may be a whole uuencoded file, from the begin line to the end line (anything after the end line is ignored), or only its body lines. Line ends may be line feeds or carriage return and line feed. A line shorter than its length character says is read as if it ended in zeros, and the data stop at the line of zero length. A character outside the alphabet, a bad begin line or a missing end line is an error." doc
  "Encodings" category
  alphabet _alphabet :> alpha
  data _lines _data-lines alpha _body-bytes ;

META: decode
  use-when "You have uuencoded text, a block with begin and end lines or only its body lines, and want the bytes it stands for." ;
  param alphabet "uu (the uuencode alphabet) or xx (the xxencode alphabet: see the xxencode vocabulary)." ;
  inverse encode ;
  see-also base64:decode ;
  link "https://en.wikipedia.org/wiki/Uuencoding" "Uuencoding on Wikipedia" ;
  checks input charset " -~\t\r\n" ;
  expects "uuencoded text" ;
;
