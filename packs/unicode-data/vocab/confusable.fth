\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ confusable: the detection of look-alike (confusable, homoglyph) characters and of mixed-script text, after UTS #39
\ (Unicode Security Mechanisms). skeleton gives the skeleton of a text (section 4: NFD, each character replaced by the
\ prototype that confusables.txt gives it, NFD again), so two texts that look alike have the same skeleton; confusable?
\ compares two skeletons; detect lists the characters that look like another one and whose script is not that of their
\ word; mixed-script gives the resolved script set of each word (section 5.1) and flags the words that have none. The
\ data are the MA table of confusables.txt of Unicode 16.0.0 (the ucdconf vocabulary of this pack) and the Script and
\ Script_Extensions tables of the UCD 16.0.0 (ucd and ucdlib), so the answer is the same in every browser; the host's
\ \p{...} is never used. Normalisation uses the core word unicode:normalize. Written in FL on the core words and the
\ table words, but for one primitive, _skeleton-map (src/prims/confusable.ts), the character loop of skeleton. The
\ bidirectional-override ("Trojan Source") attack is not detected here.
\ Reference: UTS #39 revision 30 (Unicode 16.0.0, 2024-09-03), https://www.unicode.org/reports/tr39/tr39-30.html: section 4
\ (skeleton) and section 5.1 (mixed-script detection, augmented script sets).
\ The skeleton follows the four steps of internalSkeleton in section 4: NFD, removal of the Default_Ignorable_Code_Point
\ characters, the prototypes, NFD; the bidi reordering of skeleton() is not done.
IN: confusable

\ ---- the prototype of a character ----

MEMO: _conf-len ( -- int )
  ucdconf:conf-text len ;

\ The prototype of a code point as its code points in lower-case hex separated by spaces, or "" when the MA table of
\ confusables.txt has no line for it. The text of the table is searched for the line break and the code point in hex
\ that begin its line.
: _proto-hex ( cp:int -- str )
  "\n" cp 1 pad-hex cat ">" cat :> key
  ucdconf:conf-text key index-of :> i
  i 0 < [ "" exit ] when
  i key len + :> from
  from 140 + _conf-len min :> to
  ucdconf:conf-text from to slice "\n" split 0 nth ;

\ The prototype of a code point as text: the code point itself when it has none.
: _map-cp ( cp:int -- str )
  cp _proto-hex :> h
  h len 0 = [ cp cp>str ] [ h " " split [ 16 str>int-radix ] map codes>str ] if ;

\ ---- skeleton ----

\ The ranges of the property Default_Ignorable_Code_Point (DerivedCoreProperties.txt, in the ucdconf tables) as text for
\ _skeleton-map: "first-last" in lower-case hex, the ranges separated by spaces.
MEMO: _ignorable-ranges ( -- str )
  ucdconf:dicp-starts :> starts
  ucdconf:dicp-ends :> ends
  0 starts len range [ :> i starts i nth 1 pad-hex "-" cat ends i nth 1 pad-hex cat ] map " " join ;

\ The text without its Default_Ignorable_Code_Point characters, each other character replaced by its prototype in the MA
\ table of confusables.txt (text and ranges as ucdconf:conf-text and _ignorable-ranges give them). One pass in TypeScript:
\ in FL a character cost 60 to 200 steps and a search of the 72 KB text of the table, which 64 KiB of text could not afford.
: skeleton ( text:str -- str )
  "The UTS #39 skeleton of a text (section 4): the text in NFD, the characters that have the property Default_Ignorable_Code_Point removed (zero width space and joiners, soft hyphen, variation selectors, tag characters and similar), each remaining character replaced by the prototype that the MA table of confusables.txt (Unicode 16.0.0) gives it, and the result in NFD again. Texts that look alike have the same skeleton: the Cyrillic and the Latin a, a capital I and a lower-case l, the digit 0 and the letter O. The skeleton is meant for comparing, not for showing, and it is not case folded. The characters are handled in one primitive pass, so a text of 64 KiB takes a few hundred interpreter steps and a few milliseconds." doc
  "Unicode data" category
  text "nfd" unicode:normalize ucdconf:conf-text _ignorable-ranges confusable:_skeleton-map "nfd" unicode:normalize ;

META: skeleton
  use-when "You have a name, domain or word that may use look-alike characters, and want a form in which look-alikes are equal, to compare it with another." ;
  see-also confusable? detect ;
  link "https://www.unicode.org/reports/tr39/#Confusable_Detection" "UTS #39: confusable detection" ;
  link "https://www.unicode.org/Public/security/16.0.0/confusables.txt" "confusables.txt, Unicode 16.0.0" ;
  checks output utf8 ;
;

: confusable? ( text:str other:str="" -- bool )
  "True when the two texts have the same skeleton (UTS #39 section 4), that is when they can look the same: the text and an other that differs in look-alike characters such as the Cyrillic and the Latin a. A text is always confusable with itself. The characters are handled in one primitive pass, so 64 KiB of each text fit a run of untrusted pipelines." doc
  "Unicode data" category
  text skeleton other skeleton = ;

META: confusable?
  use-when "You have two texts, such as a known name and one you received, and want to know whether they can look the same although their characters differ." ;
  see-also skeleton detect ;
  link "https://www.unicode.org/reports/tr39/#Confusable_Detection" "UTS #39: confusable detection" ;
  param other "The text to compare the input with." ;
;

\ ---- words and scripts ----

\ Script codes that say no script: Common, Inherited, Unknown.
: _neutral? ( code:str -- bool )
  code "Zyyy" = code "Zinh" = or code "Zzzz" = or ;

\ The ASCII punctuation marks (general category P); the ASCII symbols ($ + < = > ^ ` | ~) are not separators.
: _ascii-punct? ( cp:int -- bool )
  "!\"#%&'()*,-./:;?@[\\]_{}" cp cp>str index-of 0 >= ;

\ A separator of words: a space, another separator (general category Z), a punctuation mark (P) or a control (Cc). ASCII is
\ answered without the tables: the controls and the space are U+0000 to U+0020 and U+007F.
: _sep? ( cp:int -- bool )
  cp 128 < [ cp 32 <= cp 127 = or cp _ascii-punct? or exit ] when
  cp ucdlib:category :> gc
  gc "Cc" = gc 0 1 slice "Z" = or gc 0 1 slice "P" = or ;

\ The Script of a code point as its four-letter code. ASCII is answered without the tables: its letters are Latin and the
\ rest is Common.
: _script ( cp:int -- str )
  cp 128 < [ cp 65 90 between? cp 97 122 between? or [ "Latn" ] [ "Zyyy" ] if exit ] when
  cp ucdlib:script-code ;

\ Script codes that are a script: all but Common and Inherited (Unknown is one that no other script shares).
: _plain? ( code:str -- bool )
  code "Zyyy" = code "Zinh" = or not ;

\ The words of a text: its runs of characters that are no separator, as lists { start end } (code points, end exclusive). The
\ text is turned into a text of S and W, one for each character, which is cut at the S. No regular expression is used, so
\ the pipelines that use these words need no host that can stop a run, and no property of the host.
: _spans ( text:str -- list )
  [ text [ _sep? [ 83 ] [ 87 ] if ] map "S" split 0 [ :> piece :> pos
      piece len :> n
      n 0 > [ { pos pos n + } emit ] when
      pos n + 1 + ] reduce drop ] collect ;

: _has ( xs:list x:str -- bool )
  xs x index-of 0 >= ;

\ The elements of a list, each once, in the order they first stand.
: _distinct ( xs:list -- list )
  xs { } [ :> x :> acc acc x _has [ acc ] [ acc x append ] if ] reduce ;

\ The script that most of the code points have (the first of them on a tie), or "" when the list is empty.
: _dominant ( scripts:list -- str )
  scripts _distinct :> ds
  ds { "" 0 } [ :> d :> best
    scripts [ d = ] filter len :> n
    n best 1 nth > [ { d n } ] [ best ] if ] reduce 0 nth ;

\ ---- script sets ----

\ The pairs { script augmented-with } of UTS #39 section 5.1: Han is also Hanb, Jpan and Kore, Hiragana and Katakana are
\ also Jpan, Bopomofo is also Hanb and Hangul is also Kore, so that the scripts of the combinations in use together
\ (Japanese, Korean, Bopomofo with Han) are one script set.
MEMO: _augment ( -- list )
  { { "Hani" "Hanb Jpan Kore" } { "Hira" "Jpan" } { "Kana" "Jpan" } { "Bopo" "Hanb" } { "Hang" "Kore" } } ;

\ The script set of a code point, which has the Script sc: its Script_Extensions (the Script when ScriptExtensions.txt lists none)
\ with the augmentation above; { "ALL" } for a Common or Inherited character, which goes with every script. ASCII is
\ answered without the tables.
: _char-set ( cp:int sc:str -- list )
  cp 128 < [ sc "Latn" = [ { "Latn" } ] [ { "ALL" } ] if exit ] when
  ucd:scx-starts cp ucdlib:last-le :> i
  ucd:scx-values i nth :> v
  v "=" = [ { sc } ] [ v "," split ] if :> sx
  sx "Zyyy" _has sx "Zinh" _has or [ { "ALL" } exit ] when
  _augment sx [ :> p :> acc sx p 0 nth _has [ acc p 1 nth " " split cat ] [ acc ] if ] reduce ;

\ The intersection of two script sets, ALL being the set of every script.
: _isect ( a:list b:list -- list )
  {
    [ a "ALL" _has ] [ b ]
    [ b "ALL" _has ] [ a ]
    [ a [ b swap _has ] filter ]
  } cond ;

\ The resolved script set of the code points of a word (UTS #39 section 5.1), given their Scripts.
: _resolve ( w:list scripts:list -- list )
  0 w len range { "ALL" } [ :> j :> acc acc w j nth scripts j nth _char-set _isect ] reduce _distinct sort ;

\ ---- detect ----

: _hex4 ( cp:int -- str )
  "U+" cp 4 pad-hex upper cat ;

\ The positions in a word of the characters that look like another character (the MA table has a mapping) and have a script, and
\ one that is not the dominant script dom of the word.
: _candidates ( w:list scripts:list dom:str -- list )
  [ 0 w len range [ :> j
      scripts j nth :> sc
      sc _neutral? not sc dom <> and
      [ w j nth _proto-hex len 0 > [ j emit ] when ] when
    ] each ] collect ;

\ The rows of the characters of one word, which starts at start in the text, that look like a character of another script
\ than the word. A word whose resolved script set is not empty (Japanese: Han, Hiragana and Katakana) has no row.
: _word-rows ( w:list start:int -- )
  w [ _script ] map :> scripts
  scripts [ _neutral? not ] filter _dominant :> dom
  w scripts dom _candidates :> js
  js len 0 = [ exit ] when
  w scripts _resolve len 0 = not [ exit ] when
  js [ :> j
    w j nth :> cp
    [ start j + emit
      cp cp>str emit
      cp _hex4 emit
      cp dup ucdlib:category ucdlib:label emit
      scripts j nth ucdlib:script-name emit
      dom ucdlib:script-name emit
      cp _map-cp emit ] collect emit
  ] each ;

: detect ( text:str -- ext{table} )
  "A table with one row for each character of the text that looks like another character (it has a mapping in the MA table of confusables.txt, Unicode 16.0.0) and whose script is not the dominant script of its word. A word is a run of characters between white space and punctuation; its dominant script is the Script (Scripts.txt) that most of its characters have, the first on a tie, and Common, Inherited and Unknown characters count for none. The columns are pos (the position in the text, in code points, from 0), char, cp (U+ and the code point in hex), name (the Unicode name), script and dominant (the Script as Scripts.txt writes it) and prototype (the character or characters it is confusable with). A word whose scripts go together (the resolved script set of mixed-script is not empty, as in Japanese text with Han, Hiragana and Katakana) and a text in one script give no row. A character that is itself the prototype of others, such as the Latin o, has no mapping and no row: find the words that mix it with other scripts by mixed-script. A character costs about 150 interpreter steps in ASCII text and up to 700 in other text, and each character that is listed costs about 1500 more, so 3000 characters always fit the step limit of a run of untrusted pipelines, and ordinary text with few rows up to about 6000; a longer text may be E_LIMIT_STEPS." doc
  "Unicode data" category
  text str>codes :> cs
  [ text _spans [ :> sp
      sp 0 nth :> s
      cs s sp 1 nth slice s _word-rows ] each ] collect :> rows
  { "pos" "char" "cp" "name" "script" "dominant" "prototype" } rows table:from-rows ;

META: detect
  use-when "You have text that may hide look-alike characters, such as a Cyrillic a in a Latin word, and want each with its position, script and look-alike." ;
  see-also mixed-script skeleton ;
  link "https://www.unicode.org/reports/tr39/#Confusable_Detection" "UTS #39: confusable detection" ;
  link "https://www.unicode.org/Public/security/16.0.0/confusables.txt" "confusables.txt, Unicode 16.0.0" ;
;

\ ---- mixed-script ----

: _mixed-row ( cs:list sp:list -- )
  sp 0 nth :> s
  cs s sp 1 nth slice :> w
  w [ _script ] map :> scripts
  w scripts _resolve :> r
  [ s emit
    w codes>str emit
    scripts [ _plain? ] filter _distinct [ ucdlib:script-name ] map ", " join emit
    r " " join emit
    r len 0 = emit ] collect emit ;

: mixed-script ( text:str -- ext{table} )
  "A table with one row for each word of the text (a run of characters between white space and punctuation) and its resolved script set (UTS #39 section 5.1): the intersection of the Script_Extensions of its characters, where Common and Inherited characters (digits, marks, most symbols) go with every script, and where Han also counts as Hanb, Jpan and Kore, Hiragana and Katakana as Jpan, Bopomofo as Hanb and Hangul as Kore, so that Japanese, Korean and Bopomofo text with Han is not mixed. A word that has no script at all, such as a number, resolves to ALL. A character that is unassigned, private use or a noncharacter counts as the script Unknown, which no other script shares. The columns are pos (the position of the word in the text, in code points, from 0), word, scripts (the Scripts of its characters, in the order found, without Common and Inherited), resolved (the resolved set as ISO 15924 codes, sorted, or ALL) and mixed (true when the resolved set is empty: the word mixes scripts, the Latin a and the Cyrillic a in one word). The restriction levels of section 5.2 are not computed. A character costs about 150 interpreter steps in ASCII text and up to 1000 in other text, so about 5000 characters are the most that fit the step limit of a run of untrusted pipelines; a longer text is E_LIMIT_STEPS." doc
  "Unicode data" category
  text str>codes :> cs
  [ text _spans [ cs swap _mixed-row ] each ] collect :> rows
  { "pos" "word" "scripts" "resolved" "mixed" } rows table:from-rows ;

META: mixed-script
  use-when "You have text, such as a domain, a name or a username, and want to find the words that mix scripts, such as Latin letters with a Cyrillic or Greek one." ;
  see-also detect skeleton ;
  link "https://www.unicode.org/reports/tr39/#Mixed_Script_Detection" "UTS #39: mixed-script detection" ;
  link "https://www.unicode.org/Public/16.0.0/ucd/ScriptExtensions.txt" "ScriptExtensions.txt, Unicode 16.0.0" ;
;
