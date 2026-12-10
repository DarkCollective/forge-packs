\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ xxencode: xxencode, the variant of uuencode whose alphabet (plus, minus, the digits and the letters) survives the
\ translation between ASCII and EBCDIC. It is the uuencode algorithm with that alphabet, so these words are the words of
\ the uuencode vocabulary with the alphabet xx. Written in FL; no primitives.
IN: xxencode

: encode ( data:bytes name:str="data" mode:str="644" line-length:int[3..63]=45 framing:bool=true -- str )
  "Encode bytes as xxencode text: the lines of uuencode (a length character and then four characters for every three bytes, line-length bytes to a full line), written in the xxencode alphabet, which is + - 0-9 A-Z a-z in the order of the symbol values. The data end with a line of zero length, which is the single character +. With framing the text starts with the line begin <mode> <name> and ends with the line end; without it only the body lines are given. The empty input gives only the framing lines." doc
  "Encodings" category
  data name mode line-length framing "xx" uuencode:encode ;

META: encode
  use-when "You need xxencoded text, the uuencode variant that survives EBCDIC translation, for an old mail or Usenet system or to match an existing file." ;
  param name "The file name written in the begin line." ;
  param mode "The Unix file mode written in the begin line: three or four octal digits." ;
  param line-length "The number of data bytes on a full line: a multiple of 3 from 3 to 63. 45, the usual value, gives lines of 61 characters." ;
  param framing "Write the begin and end lines. Off, only the body lines are written." ;
  inverse decode ;
  see-also uuencode:encode yenc:encode base64:encode ;
  link "https://en.wikipedia.org/wiki/Xxencoding" "Xxencoding on Wikipedia" ;
  checks output charset " -~\n" ;
;

: decode ( data:bytes -- bytes )
  "Decode xxencode text. The text may be a whole xxencoded file, from the begin line to the end line (anything after the end line is ignored), or only its body lines. Line ends may be line feeds or carriage return and line feed. A line shorter than its length character says is read as if it ended in zeros, and the data stop at the line of zero length (+). A character outside the alphabet, a bad begin line or a missing end line is an error." doc
  "Encodings" category
  data "xx" uuencode:decode ;

META: decode
  use-when "You have xxencoded text, a block with begin and end lines or only its body lines, and want the bytes it stands for." ;
  inverse encode ;
  see-also uuencode:decode yenc:decode base64:decode ;
  link "https://en.wikipedia.org/wiki/Xxencoding" "Xxencoding on Wikipedia" ;
  checks input charset " -~\t\r\n" ;
  expects "xxencoded text" ;
;
