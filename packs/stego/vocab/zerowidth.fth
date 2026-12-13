\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ zerowidth: hiding data in a text with invisible Unicode characters. Two carriers. (1) The zero-width characters of the
\ "Unicode Steganography with Zero-Width Characters" tool of 330k (Kei Misawa, MIT licence;
\ https://330k.github.io/misc_tools/unicode_steganography.html, source misc_tools/unicode_steganography.js): the
\ secret is written as digits of base n, one invisible character per digit, the default alphabet being U+200C, U+200D,
\ U+202C and U+FEFF (n = 4). Binary mode: each byte is the smallest number of digits that holds 256 values (4 digits
\ for n = 4), most significant digit first. Text mode: each UTF-16 code unit of the secret is the smallest number of
\ digits that holds 65536 values (8 digits for n = 4). The tool scatters the groups of digits at random between the
\ visible parts of the cover; decoding ignores where they sit, so words here embed at the end, at the start or spread
\ evenly. (2) Unicode variation selectors, one per byte, as in the "emoji smuggling" scheme: byte b is U+FE00 + b for
\ b < 16 and U+E0100 + (b - 16) otherwise. Written in FL on the core words; no primitives. Errors are raised with
\ fail-coerce and fail-range.
IN: zerowidth

\ ---- the alphabet ----

\ The code points of the characters, which must be at least two, all different.
: _alphabet ( chars:str -- list )
  chars str>codes :> cs
  cs len 2 < [ "the alphabet needs at least two characters" fail-range ] when
  cs [ cs swap index-of ] map 0 cs len range = not
  [ "the characters of the alphabet must all be different" fail-range ] when
  cs ;

\ The number of digits of base radix that hold limit values: the smallest k with radix ^ k >= limit.
: _width ( radix:int limit:int -- int )
  1 40 range [ radix swap pow limit >= ] find 1 + ;

\ ---- encode ----

\ Emit the w digits of v in base (len cs), most significant first, as the characters of cs.
: _emit-unit ( v:int w:int cs:list -- )
  cs len :> r
  0 w range rev [ r swap pow v swap div r mod cs swap nth emit ] each ;

\ The invisible characters of the number v, as a text.
: _unit-str ( v:int w:int cs:list -- str )
  [ v w cs _emit-unit ] collect-str ;

\ The invisible characters of each number of units (a list or bytes), as a list of texts, one per number.
: _groups ( units:any w:int cs:list -- list )
  [ units [ w cs _unit-str emit ] each ] collect ;

\ Emit the part of the cover between the cut points j and j + 1 (parts - 1 groups cut it into parts), then the group j.
: _spread-one ( cover:str groups:list j:int -- )
  groups len 1 + :> parts
  cover len :> n
  cover j n * parts div j 1 + n * parts div slice emit-all
  groups j nth emit-all ;

\ The groups spread evenly through the cover: group j after the first (j + 1) / (g + 1) of its code points.
: _spread ( cover:str groups:list -- str )
  groups len :> g
  cover len :> n
  [ 0 g range [ cover groups rot _spread-one ] each
    cover n g * g 1 + div n slice emit-all ] collect-str ;

\ The cover and the groups put together: at the end, at the start, or spread evenly through the cover.
: _place ( cover:str groups:list place:str -- str )
  place {
    "end" [ cover groups "" join cat ]
    "start" [ groups "" join cover cat ]
    "spread" [ cover groups _spread ]
    [ "place must be end, start or spread" fail-range ]
  } case ;

\ Emit the UTF-16 code unit or units of a code point.
: _emit-units ( cp:int -- )
  cp 65535 >
  [ 55296 cp 65536 - 10 shr + emit 56320 cp 65536 - 1023 band + emit ]
  [ cp emit ] if ;

\ The UTF-16 code units of the code points of a text, as a list.
: _units ( text:str -- list )
  [ text str>codes [ _emit-units ] each ] collect ;

: encode ( secret:bytes cover:str="" chars:str="\u{200C}\u{200D}\u{202C}\u{FEFF}" place:choice{end|start|spread}=end -- str )
  "Hide the input bytes in a cover text with invisible characters, as the binary mode of the Unicode Steganography tool of 330k does. Each byte becomes the digits of a number in base n (n is the number of characters, 4 by default), written with the characters of chars in order (the first is digit 0), most significant digit first: 4 characters per byte by default, 8 for two characters. chars is at least two different characters (E_RANGE otherwise); the default is U+200C, U+200D, U+202C and U+FEFF, as in the tool. place says where they go: at the end of the cover (the default), at the start, or spread evenly through it (the tool scatters them at random; decoding does not depend on the place). The cover may be empty. Chain text:encode or hex:decode to give the secret as bytes." doc
  "Steganography" category
  chars _alphabet :> cs
  cover secret cs len 256 _width cs _groups place _place ;

META: encode
  use-when "You want to hide a short message or key in an ordinary sentence or document, so that only someone who looks for it finds it." ;
  param cover "The visible text the secret is hidden in; it may be empty." ;
  param chars "The invisible characters, digit 0 first. The default is U+200C, U+200D, U+202C, U+FEFF, as in the tool of 330k." ;
  param place "end: after the cover (the default). start: before it. spread: evenly through it." ;
  inverse zerowidth:decode ;
  see-also zerowidth:encode-text zerowidth:encode-vs zerowidth:detect ;
  link "https://330k.github.io/misc_tools/unicode_steganography.html" "Unicode Steganography with Zero-Width Characters (330k)" ;
  link "https://github.com/330k/misc_tools" "The source of the tool on GitHub" ;
;

: encode-text ( secret:str cover:str="" chars:str="\u{200C}\u{200D}\u{202C}\u{FEFF}" place:choice{end|start|spread}=end -- str )
  "Hide the input text in a cover text with invisible characters, as the text mode of the Unicode Steganography tool of 330k does: each UTF-16 code unit of the secret (a character above U+FFFF is two) becomes the digits of a number below 65536 in base n, 8 characters per unit by default (see zerowidth:encode for the characters and the place). Use zerowidth:encode instead to hide the bytes of the text, for example its UTF-8; the two modes do not read each other's output." doc
  "Steganography" category
  chars _alphabet :> cs
  cover secret _units cs len 65536 _width cs _groups place _place ;

META: encode-text
  use-when "You want to hide a piece of text, in any script, in a cover text, and read it back as text." ;
  param cover "The visible text the secret is hidden in; it may be empty." ;
  param chars "The invisible characters, digit 0 first. The default is U+200C, U+200D, U+202C, U+FEFF, as in the tool of 330k." ;
  param place "end: after the cover (the default). start: before it. spread: evenly through it." ;
  inverse zerowidth:decode-text ;
  see-also zerowidth:encode zerowidth:decode-text ;
  link "https://330k.github.io/misc_tools/unicode_steganography.html" "Unicode Steganography with Zero-Width Characters (330k)" ;
;

\ ---- decode ----

\ The digits (the positions in cs) of the characters of the text that are in the alphabet, the others dropped.
: _digits ( text:str cs:list -- list )
  text str>codes [ cs swap index-of ] map [ 0 >= ] filter ;

\ The value of group i of w digits in base r.
: _group-value ( digs:list i:int w:int r:int -- int )
  digs i w * i 1 + w * slice 0 [ swap r * + ] reduce ;

\ Emit the value of every group of w digits; a number of digits that is not a whole number of groups, or a value of limit or
\ more, is E_COERCE.
: _emit-values ( digs:list w:int r:int limit:int -- )
  digs len w mod 0 <> [ "the hidden characters are not a whole number of groups" fail-coerce ] when
  0 digs len w div range [
    digs swap w r _group-value
    dup limit >= [ "a group of hidden characters is beyond the range of the data" fail-coerce ] when
    emit
  ] each ;

: decode ( text:str chars:str="\u{200C}\u{200D}\u{202C}\u{FEFF}" -- bytes )
  "Read the bytes hidden by zerowidth:encode, or by the binary mode of the Unicode Steganography tool of 330k: the characters of chars are collected from the text wherever they are and every visible character is ignored; each group of digits (4 characters by default) is one byte. A number of hidden characters that is not a whole number of groups, or a group whose value is above 255 (possible when the alphabet has 3, 5, 6 or 7 characters), is an error (E_COERCE); text without hidden characters gives no bytes. The characters must be those the secret was hidden with, in the same order (E_RANGE if they are fewer than two or repeat)." doc
  "Steganography" category
  chars _alphabet :> cs
  cs len 256 _width :> w
  [ text cs _digits w cs len 256 _emit-values ] collect-bytes ;

META: decode
  use-when "You have a text that may carry a hidden message in zero-width characters, and want the bytes of the message." ;
  param chars "The invisible characters, digit 0 first. The default is U+200C, U+200D, U+202C, U+FEFF, as in the tool of 330k." ;
  inverse zerowidth:encode ;
  see-also zerowidth:decode-text zerowidth:detect zerowidth:decode-vs ;
  link "https://330k.github.io/misc_tools/unicode_steganography.html" "Unicode Steganography with Zero-Width Characters (330k)" ;
  expects "text with hidden zero-width characters" ;
;

\ Whether the low surrogate of a pair follows the unit at i.
: _low-follows? ( units:list i:int -- bool )
  i 1 + units len < [ units i 1 + nth 56320 57343 between? ] [ false ] if ;

\ Whether a high surrogate comes before the unit at i.
: _high-before? ( units:list i:int -- bool )
  i 0 > [ units i 1 - nth 55296 56319 between? ] [ false ] if ;

\ Emit the code point that the unit at i begins (nothing for a low surrogate that closes a pair).
: _emit-cp ( units:list i:int -- )
  units i nth :> u
  {
    [ u 55296 56319 between? ] [
      units i _low-follows?
      [ 65536 u 55296 - 10 shl + units i 1 + nth 56320 - + emit ]
      [ "a high surrogate is not followed by a low surrogate" fail-coerce ] if
    ]
    [ u 56320 57343 between? ] [
      units i _high-before? not [ "a low surrogate is not preceded by a high surrogate" fail-coerce ] when
    ]
    [ u emit ]
  } cond ;

: decode-text ( text:str chars:str="\u{200C}\u{200D}\u{202C}\u{FEFF}" -- str )
  "Read the text hidden by zerowidth:encode-text, or by the text mode of the Unicode Steganography tool of 330k: the characters of chars are collected from the text wherever they are and every visible character is ignored; each group of digits (8 characters by default) is one UTF-16 code unit, and the units are the hidden text. A number of hidden characters that is not a whole number of groups, a group above 65535, or a surrogate that is not paired is an error (E_COERCE). Text without hidden characters gives the empty text." doc
  "Steganography" category
  chars _alphabet :> cs
  cs len 65536 _width :> w
  [ text cs _digits w cs len 65536 _emit-values ] collect :> units
  [ 0 units len range [ units swap _emit-cp ] each ] collect-str ;

META: decode-text
  use-when "You have a text that may carry a hidden text message in zero-width characters, and want the message as text." ;
  param chars "The invisible characters, digit 0 first. The default is U+200C, U+200D, U+202C, U+FEFF, as in the tool of 330k." ;
  inverse zerowidth:encode-text ;
  see-also zerowidth:decode zerowidth:detect ;
  link "https://330k.github.io/misc_tools/unicode_steganography.html" "Unicode Steganography with Zero-Width Characters (330k)" ;
  expects "text with hidden zero-width characters" ;
;

\ ---- variation selectors ----

\ The byte a variation selector stands for, or -1 for any other code point: U+FE00 to U+FE0F are 0 to 15, U+E0100 to
\ U+E01EF are 16 to 255.
: _vs-byte ( cp:int -- int )
  {
    [ cp 65024 65039 between? ] [ cp 65024 - ]
    [ cp 917760 917999 between? ] [ cp 917760 - 16 + ]
    [ -1 ]
  } cond ;

\ The variation selector of a byte.
: _vs ( b:int -- int )
  b 16 < [ 65024 b + ] [ 917744 b + ] if ;

: encode-vs ( secret:bytes cover:str="\u{1F600}" -- str )
  "Hide the input bytes in variation selectors, the 'emoji smuggling' scheme: after the cover (by default one emoji, U+1F600) comes one variation selector per byte, U+FE00 + b for a byte b below 16 and U+E0100 + (b - 16) for the other bytes. The result looks like the cover alone and survives copy and paste in most places. The cover may be empty. Chain text:encode or hex:decode to give the secret as bytes." doc
  "Steganography" category
  [ cover emit-all secret [ _vs emit ] each ] collect-str ;

META: encode-vs
  use-when "You want to hide bytes in a single emoji or character with no visible change, to paste into a chat or a document." ;
  param cover "The visible text the selectors follow; the default is one emoji." ;
  inverse zerowidth:decode-vs ;
  see-also zerowidth:decode-vs zerowidth:encode ;
  link "https://en.wikipedia.org/wiki/Variation_Selectors_(Unicode_block)" "Variation Selectors on Wikipedia" ;
  link "https://en.wikipedia.org/wiki/Variation_Selectors_Supplement" "Variation Selectors Supplement on Wikipedia" ;
;

: decode-vs ( text:str -- bytes )
  "Read the bytes hidden in variation selectors by zerowidth:encode-vs: every selector U+FE00 to U+FE0F (a byte 0 to 15) and U+E0100 to U+E01EF (a byte 16 to 255) in the text gives one byte, in order, and every other character is ignored. The ordinary emoji selector U+FE0F in a text with real emoji therefore counts as the byte 15: use zerowidth:detect-vs first. Text without selectors gives no bytes." doc
  "Steganography" category
  [ text str>codes [ _vs-byte dup 0 >= [ emit ] [ drop ] if ] each ] collect-bytes ;

META: decode-vs
  use-when "You have a text, often one emoji, that may carry hidden bytes in variation selectors, and want the bytes." ;
  inverse zerowidth:encode-vs ;
  see-also zerowidth:encode-vs zerowidth:detect-vs ;
  link "https://en.wikipedia.org/wiki/Variation_Selectors_(Unicode_block)" "Variation Selectors on Wikipedia" ;
  expects "text with hidden variation selectors" ;
;

\ ---- detect ----

: detect ( text:str chars:str="\u{200C}\u{200D}\u{202C}\u{FEFF}" -- int )
  "Count the invisible characters of chars in the text (0 when there are none), which is how many characters zerowidth:decode would read. A real text can hold some of them for a reason, such as U+200C and U+200D in Persian or Indic scripts and U+FEFF as a byte order mark, so a small count is not proof of a hidden message; a multiple of 4 that is large is a sign." doc
  "Steganography" category
  chars _alphabet :> cs
  text cs _digits len ;

META: detect
  use-when "You want to know whether a text contains zero-width characters, and how many, before you try to decode it." ;
  param chars "The invisible characters to count. The default is U+200C, U+200D, U+202C, U+FEFF, as in the tool of 330k." ;
  see-also zerowidth:decode zerowidth:detect-vs ;
  link "https://330k.github.io/misc_tools/unicode_steganography.html" "Unicode Steganography with Zero-Width Characters (330k)" ;
;

: detect-vs ( text:str -- int )
  "Count the variation selectors (U+FE00 to U+FE0F and U+E0100 to U+E01EF) in the text (0 when there are none), which is how many bytes zerowidth:decode-vs would read. U+FE0F also follows many ordinary emoji, so a count of one or two is usually no message." doc
  "Steganography" category
  text str>codes [ _vs-byte 0 >= ] filter len ;

META: detect-vs
  use-when "You want to know whether a text carries variation selectors, and how many, before you try to decode it." ;
  see-also zerowidth:decode-vs zerowidth:detect ;
  link "https://en.wikipedia.org/wiki/Variation_Selectors_(Unicode_block)" "Variation Selectors on Wikipedia" ;
;
