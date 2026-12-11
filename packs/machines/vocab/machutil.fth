\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ machutil: shared FL helpers of the cipher machine vocabularies (enigma, typex, bombe, sigaba, lorenz, colossus): letters and
\ settings as numbers, rotor tables, the plugboard, the endless cycles of the Lorenz wheels and the teleprinter (ITA2) text.
\ They moved here from the core util vocabulary, unchanged, because only these vocabularies use them. This vocabulary is
\ internal (the manifest marks it `internal`), so its words are callable from the other vocabularies of the pack
\ (machutil:name) but are never listed in the catalogue and have no category. Private (_) words cannot be called across
\ vocabularies, so a helper that two vocabularies need belongs here. The words that the core also uses (letters?, digits?,
\ number-tokens, decode-table, perm-invert) stay in util and are called as util:name.
IN: machutil

\ What to do with the bytes of a text that are not letters. Enigma and Typex use it.
CHOICE: other-chars
  option keep "Bytes that are not letters pass through unchanged." ;
  option remove "Bytes that are not letters are dropped." ;
;

: popcount-26 ( m:int -- int )
  "How many of the low 26 bits of m are set: the size of a set of letters held as a bit mask (bit 0 = A)." doc
  0 26 range 0 [ m swap shr 1 band + ] reduce ;

: letter-indices ( s:str -- bytes )
  "The letters of s (either case) as numbers 0 to 25, A = 0. A character that is not a letter gives a meaningless number, so check with letters? first; a character above U+00FF is E_RANGE." doc
  s upper latin1>bytes [ 65 - ] map ;

: digit-values ( s:str -- bytes )
  "The digits of s as numbers 0 to 9. A character that is not a digit gives a meaningless number, so check with digits? first; a character above U+00FF is E_RANGE." doc
  s latin1>bytes [ 48 - ] map ;

MEMO: letter-table ( -- bytes )
  "A 256-byte table for translate: a letter byte (either case) becomes its number 0 to 25, every other byte 255." doc
  0 256 range [ dup 32 bor 97 - dup 0 >= over 25 <= and [ nip ] [ drop drop 255 ] if ] map list>bytes ;

: letter-numbers ( s:str -- bytes )
  "The letters of s (either case) as numbers 0 to 25, A = 0, with every other character dropped. Unlike letter-indices it accepts any text." doc
  s str>bytes letter-table translate [ 255 <> ] filter ;

: count-of ( items x:any -- int )
  "How many elements of items (bytes or a list of any values) equal x (compared with =)." doc
  items [ x = ] filter len ;

: perm? ( items n:int -- bool )
  "True when items (a list or bytes of ints) has exactly n elements and uses each of 0 to n-1 once. n up to 65000 or so (the check is a bit mask)." doc
  items len n = items 0 [ 1 swap shl bor ] reduce 1 n shl 1 - = and ;

: table-compose3 ( p:bytes f1:bytes f2:bytes -- bytes )
  "The 26-byte table of x -> f2[f1[p[x]]]: three 26-byte permutations applied in turn, p first." doc
  0 26 range [ p swap nth f1 swap nth f2 swap nth ] map list>bytes ;

: rotor-shifted ( w:bytes s:int -- bytes )
  "The 26-byte table of a rotor with wiring w (a permutation of 0 to 25, input contact to output contact) turned by shift s (window position minus ring setting): x -> (w[(x + s) mod 26] - s) mod 26. Use perm-invert of w for the signal going the other way." doc
  0 26 range [ s + 26 mod w swap nth s - 26 mod ] map list>bytes ;

: rotor-shift-table ( w:bytes -- bytes )
  "The 676-byte table of a rotor for every shift: entry s*26 + x is rotor-shifted of w at s, for x. A machine keeps s*26 as the row offset of each rotor and steps it with (offset + 26) mod 676." doc
  0 676 range [ dup 26 div swap 26 mod over + 26 mod w swap nth swap - 26 mod ] map list>bytes ;

: rotor-notch-flags ( turn:bytes ring:int -- bytes )
  "A 676-byte flag table for a rotor stepped by row offset (see rotor-shift-table). turn holds the window positions 0 to 25 of its turnover notches (any number, or none); ring is the ring setting 0 to 25. Entry s*26 is 1 when the window position (s + ring) mod 26 is a notch, every other entry is 0." doc
  0 676 range
  [ dup 26 mod 0 =
    [ 26 div ring + 26 mod turn swap count-of 0 > [ 1 ] [ 0 ] if ]
    [ drop 0 ] if ]
  map list>bytes ;

: rotor-reflect-table ( r:bytes fl:bytes il:bytes -- bytes )
  "A 676-byte table for the rotor next to the reflector: for each shift s and contact x, the signal goes through the rotor (fl, a rotor-shift-table), then the fixed 26-byte permutation r (a reflector, possibly with fixed rotors folded in), then back through the rotor (il, the rotor-shift-table of its inverse wiring)." doc
  0 676 range [ dup dup 26 mod - swap fl swap nth r swap nth + il swap nth ] map list>bytes ;

\ The number 0 to 25 of a setting token that is a number 1 to 26.
: _setting-number ( t:str what:str -- int )
  t len 3 < [ t str>int 1 - ] [ -1 ] if :> v
  v 0 < v 25 > or [ what ": a number must be 1 to 26" cat fail-range ] when
  v ;

\ The value 0 to 25 of one setting token: a number 1 to 26 or a single letter.
: _setting-token ( t:str what:str -- int )
  {
    [ t util:digits? ] [ t what _setting-number ]
    [ t len 1 = t util:letters? and ] [ t str>bytes 0 nth 32 bor 97 - ]
    [ what ": write letters (BUL), letters apart (B U L) or numbers 1 to 26 (2 21 12)" cat fail-range ]
  } cond ;

: letter-settings ( s:str n:int what:str -- bytes )
  "Machine settings (ring settings, start positions) as n numbers 0 to 25: one word of n letters (BUL), or n tokens separated by white space or commas, each a letter or a number 1 to 26 (B U L, 2 21 12). The wrong count or a bad token is E_RANGE with a message that starts with what." doc
  s util:number-tokens :> tokens
  tokens len 0 = [ what ": the setting is empty" cat fail-range ] when
  tokens len 1 = tokens 0 nth util:letters? and
  [ tokens 0 nth str>bytes [ 32 bor 97 - ] map ]
  [ tokens [ what _setting-token ] map list>bytes ] if :> settings
  settings len n <>
  [ what ": " cat n int>str cat " settings are needed" cat fail-range ] when
  settings ;

\ The partner of letter i in a flat list of plugboard letters (pairs side by side), else i.
: _plug-partner ( i:int fl:bytes -- int )
  fl [ i = ] find :> k
  k 0 < [ i ] [ k 1 bxor fl swap nth ] if ;

: _plug-pair ( t:str -- bytes )
  t len 2 = t util:letters? and not
  [ "plugboard: each pair is two letters, like AB" fail-range ] when
  t letter-indices ;

: plugboard-table ( s:str -- bytes )
  "A plugboard written as letter pairs (AB CD EF, separated by white space or commas, either case) as a 26-byte permutation that swaps each pair and leaves the other letters alone. A group that is not two different letters, or a letter used twice, is E_RANGE." doc
  [ s util:number-tokens [ _plug-pair emit-all ] each ] collect-bytes :> fl
  0 26 range [ fl swap count-of 1 > ] any?
  [ "plugboard: a letter may be in one pair only" fail-range ] when
  0 26 range [ fl _plug-partner ] map list>bytes ;

: cycle-bytes ( pat:bytes start:int n:int -- bytes )
  "n bytes of the endless repetition of pat, the first being pat[start] (start counted from 0, below the length of pat). Built by doubling, so it is linear in n; n 0 gives no bytes." doc
  pat [ dup len start n + < ] [ dup cat ] while
  start start n + slice ;

: ita2-alphabet ( -- str )
  "The 32 teleprinter characters (ITA2) in Bletchley Park notation, ordered by their five-bit code (impulse 1 is bit 0): / null, E, 4 line feed, A, 9 space, S, I, U, 3 carriage return, D, R, J, N, F, C, K, T, Z, L, W, H, Y, P, Q, O, B, G, 5 figure shift, M, X, V, 8 letter shift." doc
  "/E4A9SIU3DRJNFCKTZLWHYPQOBG5MXV8" ;

: ita2-code ( u:int tbl:bytes -- int )
  "The code of a Bletchley Park character: u is its upper-case byte and tbl the table of ita2-alphabet from decode-table. + gives 27 (figure shift) and - gives 31 (letter shift); otherwise the table entry (254 white space, 255 not a character)." doc
  { [ u 43 = ] [ 27 ] [ u 45 = ] [ 31 ] [ tbl u nth ] } cond ;

: ita2-entry ( b:int base:bytes -- int )
  "The code of the byte b (either case) in Bletchley Park notation, through the alphabet table base (see ita2-code)." doc
  b 97 122 between? [ b 32 - ] [ b ] if base ita2-code ;

: ita2-table2 ( base:bytes -- bytes )
  "The 256-byte translate table of Bletchley Park notation built from an alphabet table (see ita2-entry)." doc
  0 256 range [ base ita2-entry ] map list>bytes ;

MEMO: ita2-table ( -- bytes )
  "A 256-byte table for translate: the ITA2 code of each Bletchley Park character in either case, 27 for + and 31 for -, 254 for ASCII white space and 255 for any other byte." doc
  ita2-alphabet 254 255 util:decode-table ita2-table2 ;

: from-bp ( s:str -- bytes )
  "The ITA2 codes (0 to 31) of text in Bletchley Park notation, either case, white space ignored. Any other character is E_COERCE." doc
  s str>bytes ita2-table translate :> codes
  codes [ 255 = ] any?
  [ "not an ITA2 character: use the letters, 3 4 5 8 9 / (and + and -); white space is ignored" fail-coerce ] when
  codes [ 254 <> ] filter ;

: gather ( data:bytes perm:list -- bytes )
  "The bytes of data at the positions listed in perm, in that order (apply a permutation: result[i] = data[perm[i]])." doc
  perm [ data swap nth ] map list>bytes ;

: perm-invert-list ( perm:list -- list )
  "The inverse of a permutation of 0 to len-1 held as a list of any length (util:perm-invert takes bytes, so it stops at 256): element perm[i] = j becomes element j = i." doc
  0 perm len range [ perm swap nth ] sort-by ;

: pad-to-multiple ( data:bytes w:int pad:str -- bytes )
  "data followed by as many copies of the one-letter pad as bring its length to a multiple of w; an empty pad, or a length that already fits, leaves it as it is." doc
  data len w mod :> short
  pad len 0 = short 0 = or
  [ data ]
  [ data pad w short - repeat-str str>bytes cat ] if ;

: split-white ( s:str -- list )
  "The pieces of s between runs of ASCII white space (9 to 13 and 32), as a list of strings, empty pieces dropped. Unlike util:number-tokens it does not split at commas." doc
  s str>codes [ dup space? [ drop 32 ] when ] map codes>str " " split [ len 0 > ] filter ;
