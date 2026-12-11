\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ hagelin: the Hagelin pin-and-lug cipher machines, the M-209 (US Army, 1942) and its Swedish original the
\ C-38. One op, hagelin:crypt, with a mode. The letter transformation is
\ reciprocal (a Beaufort cipher on the reversed alphabet), but the two directions differ around it: the
\ machine enciphers a space as Z and prints a deciphered Z as a space, and the ciphertext is written in
\ groups of five, so the op takes a mode like sigaba:crypt (enigma:encrypt has one word because its
\ machine is reciprocal in every respect).
\
\ Sources (public record; no third-party code, table or text was copied):
\   Wikipedia, "M-209", sections "Key wheels", "Lug cage" and the worked example of the key settings: the
\     six key wheels left to right with 26, 25, 23, 21, 19 and 17 letters (A-Z; A-Z without W; A-X
\     without W; A-U; A-S; A-Q), a pin per letter set effective or ineffective, a drum of 27 bars with two
\     lugs each (each lug at a wheel 1 to 6 or at one of two neutral positions 0), the shift being the number
\     of bars slid left, the reversed alphabet (A to Z) shifted by that number, the pins in play being P O N
\     M L K when the wheels show A A A A A A (the pin read is 15, 14, 13, 12, 11 and 10 letters on from the
\     window letter), every wheel advancing one letter after each letter, the Z for a space, the check
\     string for the key below (the message of 26 letters A with the wheels at AAAAAA).
\   The "Converter M-209-B" manual of the US Army (TM 11-380 and its 1943-44 editions) is the primary
\     description of the same machine; the example key below is the one printed in the Wikipedia article.
\     Its wheel 2 row is garbled there (an em dash where the pin of M should be); the pin of M is
\     effective, which the printed check string confirms (it is the only reading that gives the 24th
\     letter W).
\   Crypto Museum, "Hagelin C-38" (six pin wheels, the civil version of the M-209, functionally
\     identical).
\ Model C-38 is the M-209 (the same machine). The earlier five-wheel C-36 is left out: its cage and pin offsets
\ are not in the public sources used here.
\
\ Per letter: the six pins in play are those at window letter + offset (15 to 10, mod the wheel size);
\ each effective pin tilts its guide arm, and the shift K is the number of bars that have a lug at a
\ wheel whose arm is tilted (a bar counts once however many of its lugs are met). The cipher letter
\ is (25 - p + K) mod 26 with A = 0 (A is Z when K = 0), the same for deciphering. Then every wheel
\ moves on by one letter.
\
\ How it is computed: the pins in play over the whole message are one byte per wheel and letter (the
\ endless repetition of the wheel's pin flags), the six are xored into a mask stream (the bits are
\ different), and a 256-byte table turns each mask into K, so the per-letter work is one lookup.
IN: hagelin

\ ---- the machine data ----

\ The letters on the six key wheels, left to right.
: _alphabets ( -- list )
  { "ABCDEFGHIJKLMNOPQRSTUVWXYZ" "ABCDEFGHIJKLMNOPQRSTUVXYZ" "ABCDEFGHIJKLMNOPQRSTUVX"
    "ABCDEFGHIJKLMNOPQRSTU" "ABCDEFGHIJKLMNOPQRS" "ABCDEFGHIJKLMNOPQ" } ;

\ How many letters on from the window letter the pin in play is, for each wheel.
: _offsets ( -- list )
  { 15 14 13 12 11 10 } ;

\ The example key list of the public record (see the header): effective pins of each wheel, and the lugs.
: _example-pins ( -- str )
  "ABDHIKMNSTVW ADEGJKLMORSUX ABGHJLMNRSTUX CEFHIMNPSTU BDEFHIMNPS ABDHKNOQ" ;

: _example-lugs ( -- str )
  "3-6 0-6 1-6 1-5 4-5 0-4 0-4 0-4 0-4 2-0 2-0 2-0 2-0 2-0 2-0 2-0 2-0 2-0 2-0 2-5 2-5 0-5 0-5 0-5 0-5 0-5 0-5" ;

\ ---- reading the settings ----

: _has ( items:bytes x:int -- bool )
  items x machutil:count-of 0 > ;

\ The pin flags of wheel w (0 based, in use) from its word of effective letters: byte j is 1 << w when the
\ pin of letter j is effective, else 0. A "-" is a wheel with no effective pin.
: _wheel-flags ( word:str alpha:str w:int -- bytes )
  word "-" = [ "" ] [ word ] if upper str>bytes :> have
  alpha str>bytes :> letters
  have [ letters swap _has not ] any?
  [ "pins: wheel " w 1 + int>str cat " has a letter that is not on the wheel" cat fail-range ] when
  letters [ have swap _has [ 1 w shl ] [ 0 ] if ] map ;

\ The index on the wheel of the window letter c.
: _wheel-index ( c:int alpha:str -- int )
  alpha str>bytes [ c = ] find :> k
  k 0 < [ "positions: a letter is not on its wheel" fail-range ] when
  k ;

\ The pin flags of wheel w (0 based) repeated
\ over n letters, starting at the pin in play for the window letter of that wheel.
: _wheel-stream ( w:int words:list pos:str n:int -- bytes )
  _alphabets w nth :> alpha
  alpha len :> size
  words w nth alpha w _wheel-flags :> pat
  pos str>bytes w nth alpha _wheel-index _offsets w nth + size mod :> start
  pat start n machutil:cycle-bytes ;

\ One lug 0 to 6 as the bit of its wheel (a neutral lug 0 has none).
: _lug-bit ( c:int -- int )
  c 48 = [ 0 ] [ 1 c 49 - shl ] if ;

\ A bar written like 3-6 (lug positions 0 to 6) as the set of wheels its lugs are at.
: _bar ( t:str -- int )
  t str>bytes :> b
  b len 3 = :> ok
  ok [ b 1 nth 45 = [ 0 2 range [ 2 * b swap nth 48 54 between? ] all? ] [ false ] if ] [ false ] if
  not [ "lugs: each bar is two lug positions like 3-6, from 0 to 6" fail-range ] when
  b 0 nth _lug-bit b 2 nth _lug-bit bor ;

\ The number of bars that have a lug at a wheel of the set m.
: _shift ( bars:list m:int -- int )
  bars [ m band 0 <> ] filter len ;

\ ---- letters in and out ----

\ The table entry of byte b: 0 to 25 for a letter, a space is Z when enciphering, 254 for white space
\ that is skipped when deciphering, 255 for anything else.
: _in-code ( b:int decrypt:bool -- int )
  {
    [ b 32 bor 97 122 between? ] [ b 32 bor 97 - ]
    [ b 32 = decrypt not and ] [ 25 ]
    [ decrypt b space? and ] [ 254 ]
    [ 255 ]
  } cond ;

MEMO: _in-table-enc ( -- bytes )
  0 256 range [ false _in-code ] map list>bytes ;

MEMO: _in-table-dec ( -- bytes )
  0 256 range [ true _in-code ] map list>bytes ;

\ The output letter of 0 to 25; a deciphered Z (25) is a space.
MEMO: _out-table-enc ( -- bytes )
  0 256 range [ 65 + 255 band ] map list>bytes ;

MEMO: _out-table-dec ( -- bytes )
  0 256 range [ dup 25 = [ drop 32 ] [ 65 + 255 band ] if ] map list>bytes ;

\ The data as letters 0 to 25: other bytes are dropped, or E_COERCE when other is error.
: _letters-in ( data:bytes decrypt:bool other:str -- bytes )
  data decrypt [ _in-table-dec ] [ _in-table-enc ] if translate
  dup [ 255 = ] any? other "error" = and
  [ "a byte is neither a letter nor a space" fail-coerce ] when
  [ 254 < ] filter ;

\ The ciphertext in groups of five letters.
: _grouped ( out:bytes -- bytes )
  out bytes>str 5 util:str-chunks " " join str>bytes ;

\ ---- the machine ----

\ The cipher letters 0 to 25 of the letters 0 to 25: the mask of the pins in play, the shift of the mask, and
\ (25 + K - p) mod 26 with p the letter.
: _cipher ( letters:bytes shifts:bytes words:list p:str -- bytes )
  letters len :> n
  n 0 = [ letters ] [
    0 6 range #[ 00 ] 0 n machutil:cycle-bytes [ words p n _wheel-stream bxor ] reduce
    shifts translate :> ks
    letters [ ks swap nth swap - 25 + 26 mod ] mapi
  ] if ;

: _machine ( data:bytes decrypt:bool model:str pins:str lugs:str pos:str groups:str other:str -- bytes )
  pins len 0 = [ _example-pins ] [ pins ] if util:number-tokens :> words
  words len 6 <> [ "pins: six words are needed, one per wheel" fail-range ] when
  pos upper :> p
  p len 6 <> [ "positions: six letters are needed" fail-range ] when
  lugs len 0 = [ _example-lugs ] [ lugs ] if util:number-tokens :> toks
  toks len 27 <> [ "lugs: the cage has 27 bars" fail-range ] when
  toks [ _bar ] map :> bars
  0 256 range [ bars swap _shift ] map list>bytes :> shifts
  data decrypt other _letters-in :> letters
  letters shifts words p _cipher
  decrypt [ _out-table-dec translate ] [ _out-table-enc translate groups "five" = [ _grouped ] when ] if ;

: crypt ( bytes mode:choice{encrypt|decrypt}=encrypt model:choice{M-209|C-38}=M-209 pins:str[0..300]="" lugs:str[0..300]="" positions:str[6,/[A-Za-z]*/]="AAAAAA" groups:choice{five|none}=five other:choice{drop|error}=drop -- bytes )
  "Hagelin M-209 (and C-38) cipher machine. Enciphers or deciphers letters (case-insensitive): a space is enciphered as Z and a deciphered Z is a space, so a Z in the message cannot be told from a space. The ciphertext is in groups of five. Pins: the effective pin letters of each wheel, six words. Lugs: 27 bars like 3-6 0-6. Positions: the six window letters, the message indicator. Empty pins and lugs: the example key of the public record." doc
  "Cipher machines" category
  mode "decrypt" = model pins lugs positions groups other _machine ;

META: crypt
  use-when "You have an M-209 or C-38 message with its key list and indicator, and want to encipher or decipher it. It is a historical study cipher." ;
  param mode "encrypt, or decrypt (the letters go through the same reciprocal substitution; decrypt skips white space and turns Z into a space)." ;
  param model "M-209: six wheels (26 to 17 letters), 27 bars. C-38: the same machine." ;
  param pins "Effective pin letters of each key wheel, left to right: six words like ABDHIKMNSTVW ADEGJKLMORSUX ... (- for none). Wheel 2 lacks W, 3 lacks W Y Z, 4 ends at U, 5 at S, 6 at Q. Empty: the example key." ;
  param lugs "The 27 bars, each as two lug positions: 1 to 6 is a key wheel, 0 neutral, e.g. 3-6 0-6 1-6 1-5 4-5 0-4 .... Empty: the example key." ;
  param positions "Window letters of the six key wheels, left to right: the message indicator (AAAAAA for the check string)." ;
  param groups "five: the ciphertext is written in groups of five letters when enciphering. none: one run of letters." ;
  param other "drop: ignore bytes that are not letters (or spaces when enciphering). error: raise E_COERCE." ;
  see-also sigaba:crypt ;
  see-also enigma:encrypt ;
  link "https://en.wikipedia.org/wiki/M-209" "M-209 on Wikipedia" ;
  link "https://www.cryptomuseum.com/crypto/hagelin/m209/index.htm" "M-209 at Crypto Museum" ;
;
