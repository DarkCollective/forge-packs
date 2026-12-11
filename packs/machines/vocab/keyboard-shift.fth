\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ keyboard-shift: text typed on one keyboard layout, read as if the same keys had been pressed on another.
\ Each character on a key of the from-layout is replaced by the character that the same key shows in the
\ to-layout. Only the 45 keys of the main block are mapped: the 12 keys of the number row (1 to =), the 12
\ of the top letter row, the 11 of the home row and the 10 of the bottom row. The key left of 1, the extra
\ key left of Z on ISO keyboards and the modifier keys are not mapped, so their characters pass through,
\ as do all characters that are not on the from-layout. Upper case letters stay upper case.
\
\ Sources: the unshifted characters of each layout are from the public descriptions of the layouts
\ (Wikipedia: "QWERTY", "Dvorak keyboard layout", "Colemak", "AZERTY", "QWERTZ"; the positions of the keys
\ are those of ISO/IEC 9995-2, which these articles follow). The two QWERTY variants are not layouts in
\ use: they are QWERTY with every row shifted one key along. qwerty-right: the character on each key is the
\ one printed on the key to its right (the rightmost key of a row wraps to the leftmost). qwerty-left is
\ the same to the left.
\
\ The text is read as UTF-8 characters, so accented letters such as the French and German ones are single
\ characters. Mapping is by key position, so it is not the same as transliteration.
IN: keyboard-shift

\ The 45 unshifted characters of a layout, row by row: number row (12), top row (12), home row (11), bottom
\ row (10). The same position means the same key.
: _kb-keys ( name:str -- str )
  name {
    "qwerty" [ "1234567890-=qwertyuiop[]asdfghjkl;'zxcvbnm,./" ]
    "dvorak" [ "1234567890[]',.pyfgcrl/=aoeuidhtns-;qjkxbmwvz" ]
    "colemak" [ "1234567890-=qwfpgjluy;[]arstdhneio'zxcvbkm,./" ]
    "azerty" [ "&é\"'(-è_çà)=azertyuiop^$qsdfghjklmùwxcvbn,;:!" ]
    "qwertz" [ "1234567890ß´qwertzuiopü+asdfghjklöäyxcvbnm,.-" ]
    "qwerty-right" [ "234567890-=1wertyuiop[]qsdfghjkl;'axcvbnm,./z" ]
    "qwerty-left" [ "=1234567890-]qwertyuiop['asdfghjkl;/zxcvbnm,." ]
    [ "unknown layout" fail-range ]
  } case ;

\ The character c in lower case (A to Z become a to z).
: _kb-lower ( c:int -- int )
  c dup 65 90 between? [ 32 + ] when ;

\ The character t, in upper case when the character c it replaces was an upper case letter.
: _kb-case ( t:int c:int -- int )
  c 65 90 between? [ t 97 122 between? [ t 32 - ] [ t ] if ] [ t ] if ;

\ The character that replaces c: its key in src gives the character at the same position in dst. A
\ character with no key in src is kept.
: _kb-remap-code ( c:int src:list dst:list -- int )
  c _kb-lower :> lc
  src [ lc = ] find :> i
  i 0 < [ c ] [ dst i nth c _kb-case ] if ;

: remap ( data:bytes from-layout:choice{qwerty|dvorak|colemak|azerty|qwertz|qwerty-right|qwerty-left}=qwerty to-layout:choice{qwerty|dvorak|colemak|azerty|qwertz|qwerty-right|qwerty-left}=dvorak -- bytes )
  "Read text typed on the from-layout as if the same keys had been pressed on the to-layout: each character on a key of the from-layout becomes the character that key shows on the to-layout (upper case stays upper case). The main block of 45 keys is mapped; other characters are kept. The text is read as UTF-8." doc
  "Text" category
  from-layout _kb-keys str>codes :> src
  to-layout _kb-keys str>codes :> dst
  data bytes>str str>codes [ src dst _kb-remap-code ] map codes>str str>bytes ;

META: remap
  use-when "You typed text on one keyboard layout and want the characters the same keys give on another (Dvorak, Colemak, AZERTY, QWERTZ), for a puzzle." ;
  param from-layout "The layout the text was typed on: qwerty, dvorak, colemak, azerty, qwertz, or qwerty-right and qwerty-left (QWERTY shifted one key to the right or left)." ;
  param to-layout "The layout whose characters the same keys give: the same choices as from-layout." ;
  link "https://en.wikipedia.org/wiki/Keyboard_layout" "Keyboard layout on Wikipedia" ;
  link "https://en.wikipedia.org/wiki/Dvorak_keyboard_layout" "Dvorak keyboard layout on Wikipedia" ;
  link "https://en.wikipedia.org/wiki/AZERTY" "AZERTY on Wikipedia" ;
;
