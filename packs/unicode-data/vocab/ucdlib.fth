\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ ucdlib: the queries over the Unicode 16.0.0 tables of the ucd vocabulary: general category, script, script
\ extensions, character names (listed, computed and aliases) and the search of a character by its name. This vocabulary
\ is internal (the manifest marks it `internal`), so its words are callable from the other vocabularies of the pack
\ (ucdlib:name) but are never listed in the catalogue and have no category. Private (_) words cannot be called across
\ vocabularies, so every word that codepoint or a later vocabulary of the pack needs is public here. The values come
\ from the pinned tables, never from the regular-expression engine of the host (\p{...}), whose Unicode version varies.
IN: ucdlib

\ ---- search in a table of runs ----

\ The index of the last element of the sorted list xs, between lo and hi, that is at most v; res when there is none.
: _last-le ( xs:list v:int lo:int hi:int res:int -- int )
  lo hi > [ res exit ] when
  lo hi + 2 div :> mid
  xs mid nth v <=
  [ xs v mid 1 + hi mid recurse ]
  [ xs v lo mid 1 - res recurse ] if ;

: last-le ( xs:list v:int -- int )
  "The index of the last element of the ascending list of integers xs that is at most v, or -1 when every element is greater." doc
  xs v 0 xs len 1 - -1 _last-le ;

\ ---- general category, script ----

: category ( cp:int -- str )
  "The general category of a code point (two letters, such as Lu or Cn), from the Unicode 16.0.0 tables." doc
  ucd:gc-starts cp last-le :> i
  ucd:gc-values i nth ;

: script-code ( cp:int -- str )
  "The Script property of a code point as its four-letter ISO 15924 code (Latn, Zyyy for Common, Zzzz for Unknown)." doc
  ucd:sc-starts cp last-le :> i
  ucd:sc-values i nth ;

: script-name ( code:str -- str )
  "The long name of a script code, as Scripts.txt writes it (Latin, Old_Italic, Common, Unknown)." doc
  ucd:script-names ucd:script-codes code index-of nth ;

: script ( cp:int -- str )
  "The long name of the Script property of a code point, as Scripts.txt writes it." doc
  cp script-code script-name ;

: script-extensions ( cp:int -- str )
  "The Script_Extensions property of a code point: the script codes separated by spaces, which is its Script when the file lists none." doc
  ucd:scx-starts cp last-le :> i
  ucd:scx-values i nth :> v
  v "=" = [ cp script-code ] [ v "," split " " join ] if ;

\ ---- names ----

\ The name of a Hangul syllable (Unicode section 3.12): the short names of its three jamo.
: _hangul-name ( cp:int -- str )
  cp 44032 - :> s
  s 588 div :> l
  s 588 mod 28 div :> v
  s 28 mod :> t
  "HANGUL SYLLABLE " ucd:jamo-l l nth cat ucd:jamo-v v nth cat
  t 0 > [ ucd:jamo-t t 1 - nth cat ] when ;

\ A name from its line: a character from U+4E00 up is a word, a letter is a separator. Each word becomes a space and the
\ word, each separator its run and a ~; the ~ and the space after it go, and so does the first space.
: _decode ( line:str -- str )
  line str>codes [
    dup 19968 >= [ 19968 - ucd:name-words swap nth " " swap cat ] [ 97 - ucd:name-seps swap nth "~" cat ] if
  ] map "" join "~ " split "" join :> s
  s 1 s len slice ;

\ The listed name of a code point, or "" when UnicodeData.txt lists none.
: _listed ( cp:int -- str )
  ucd:name-starts cp last-le :> b
  b 0 < [ "" exit ] when
  ucd:name-offsets b nth :> off
  off cp ucd:name-starts b nth - + :> i
  b 1 + ucd:name-offsets len < [ ucd:name-offsets b 1 + nth ] [ ucd:name-lines len ] if :> end
  i end < [ ucd:name-lines i nth _decode ] [ "" ] if ;

\ The name of a code point that follows a rule (an ideograph: the stub, a hyphen and the code point in hex), or "".
: _ruled ( cp:int -- str )
  ucd:alg-starts cp last-le :> a
  a 0 < [ "" exit ] when
  cp ucd:alg-ends a nth <=
  [ ucd:alg-stubs a nth "-" cat cp 4 pad-hex upper cat ] [ "" ] if ;

: _name2 ( cp:int listed:str -- str )
  listed len 0 > [ listed ] [ cp _ruled ] if ;

: name ( cp:int -- str )
  "The name of a code point in UnicodeData.txt (Unicode 16.0.0), computed for Hangul syllables and the ideographs whose names follow a rule, or the empty text when it has none (controls, private use, unassigned)." doc
  cp 44032 >= cp 55203 <= and [ cp _hangul-name ] [ cp dup _listed _name2 ] if ;

: control-name ( cp:int -- str )
  "The first control alias of NameAliases.txt of a code point (NULL for U+0000), or the empty text." doc
  ucd:control-cps cp index-of :> i
  i 0 < [ "" ] [ ucd:control-names i nth ] if ;

: noncharacter? ( cp:int -- bool )
  "True for the 66 noncharacters: U+FDD0 to U+FDEF and the last two code points of each plane." doc
  cp 64976 65007 between? cp 65534 band 65534 = or ;

: _control-label ( cp:int -- str )
  cp control-name :> c
  c len 0 > [ c ] [ "<control>" ] if ;

: label ( cp:int gc:str -- str )
  "The name of a code point for a table: its name, the control alias of a control, or a placeholder in angle brackets (<control>, <surrogate>, <private-use>, <noncharacter>, <unassigned>) for the rest." doc
  cp name :> n
  {
    [ n len 0 > ] [ n ]
    [ gc "Cc" = ] [ cp _control-label ]
    [ gc "Cs" = ] [ "<surrogate>" ]
    [ gc "Co" = ] [ "<private-use>" ]
    [ cp noncharacter? ] [ "<noncharacter>" ]
    [ "<unassigned>" ]
  } cond ;

\ ---- the search of a character by its name ----

\ A query cut into its words and the runs of spaces and hyphens between them, in upper case, with each run of white space
\ or underscores one space and none at the ends.
: _parts ( q:str -- list )
  q upper "[\\s_]+" " " "" regex:replace "^ | $" "" "" regex:replace
  "[^ -]+|[ -]+" "" regex:find-all [ "text" get ] map ;

: _sep? ( p:str -- bool )
  p 0 1 slice :> c
  c " " = c "-" = or ;

: _words-of ( parts:list -- list )
  parts [ _sep? not ] filter ;

\ A separator as the letter that stands for it in name-lines; one that no name has gives a character that is in none.
: _sep-char ( p:str -- str )
  p " " = [ "" exit ] when
  ucd:name-seps p index-of :> k
  k 0 < [ "?" ] [ 97 k + cp>str ] if ;

\ A word as the character that stands for it in name-lines; a word that is in no name gives a character that is in none.
: _word-char ( w:str -- str )
  ucd:name-words w index-of :> n
  n 0 < [ "?" ] [ n 19968 + cp>str ] if ;

: _char ( p:str -- str )
  p _sep? [ p _sep-char ] [ p _word-char ] if ;

\ The code point of the n-th line of name-lines.
: _line-cp ( n:int -- int )
  ucd:name-offsets n last-le :> b
  ucd:name-starts b nth n ucd:name-offsets b nth - + ;

\ The code point whose name is written exactly as the parts say (hyphens in their places), or -1.
: _strict ( parts:list -- int )
  ucd:name-lines parts [ _char ] map "" join index-of :> n
  n 0 < [ -1 ] [ n _line-cp ] if ;

\ The same with every run of spaces and hyphens ignored (UAX #44 loose matching): the first such name, or -1.
: _loose ( parts:list -- int )
  ucd:name-keys parts _words-of [ _word-char ] map "" join index-of :> n
  n 0 < [ -1 ] [ n _line-cp ] if ;

\ A hangul syllable name: the first (leading, vowel, trailing) jamo that spell the short name x, as a code point, or -1.
: _spell ( x:str -- int )
  [ 0 19 range [ :> l
      ucd:jamo-l l nth :> ls
      x ls starts-with? [
        x ls len x len slice :> r
        0 21 range [ :> v
          ucd:jamo-v v nth :> vs
          r vs starts-with? [
            r vs len r len slice :> r2
            r2 len 0 = [ 0 ] [ ucd:jamo-t r2 index-of 1 + ] if :> t
            t 0 > r2 len 0 = or [ 44032 l 21 * v + 28 * + t + emit ] when
          ] when
        ] each
      ] when
    ] each ] collect :> found
  found len 0 > [ found 0 nth ] [ -1 ] if ;

\ The code point of a name that follows a rule: the stub, then the code point in hex. -1 when the words are not such a name.
: _by-rule ( parts:list -- int )
  parts _words-of :> ws
  ws len 2 < [ -1 exit ] when
  ws ws len 1 - nth :> h
  h len 3 > h len 7 < and h str>codes [ hex-digit? ] all? and not [ -1 exit ] when
  h 16 str>int-radix :> cp
  ws 0 ws len 1 - slice " " join :> stub
  cp 1114111 > [ -1 exit ] when
  cp _ruled :> n
  n stub "-" cat h 16 str>int-radix 4 pad-hex upper cat = [ cp ] [ -1 ] if ;

\ The key of an alias: upper case without white space, hyphens and underscores.
: _squash ( s:str -- str )
  s upper "[\\s_-]+" "" "" regex:replace ;

MEMO: _alias-keys ( -- list )
  ucd:alias-names [ _squash ] map ;

\ The code point of an alias of NameAliases.txt, ignoring case, spaces, hyphens and underscores, or -1.
: _alias ( q:str -- int )
  _alias-keys q _squash index-of :> n
  n 0 < [ -1 ] [ ucd:alias-cps n nth ] if ;

: _hangul ( parts:list -- int )
  parts _words-of :> ws
  ws len 3 = [ ws 0 nth "HANGUL" = ws 1 nth "SYLLABLE" = and ] [ false ] if
  [ ws 2 nth _spell ] [ -1 ] if ;

\ The searches in order: by rule, Hangul, exact name, loose name, alias. Each takes the first that finds a code point.
: _find4 ( q:str parts:list -- int )
  parts _loose :> r
  r 0 >= [ r ] [ q _alias ] if ;

: _find3 ( q:str parts:list -- int )
  parts _strict :> r
  r 0 >= [ r ] [ q parts _find4 ] if ;

: _find2 ( q:str parts:list -- int )
  parts _hangul :> r
  r 0 >= [ r ] [ q parts _find3 ] if ;

: _first ( q:str parts:list -- int )
  parts _by-rule :> r
  r 0 >= [ r ] [ q parts _find2 ] if ;

: lookup-cp ( q:str -- int )
  "The code point whose name or NameAliases.txt alias is q, ignoring case, underscores and the spacing between words, and hyphens (UAX #44, rule LM2) unless the name is written exactly; -1 when there is none." doc
  q q _parts _first ;
