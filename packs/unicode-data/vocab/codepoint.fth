\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ codepoint: a Unicode code-point inspector. inspect gives a table with one row per code point (the code point, the
\ character, its name, general category and script, its UTF-8 bytes and its UTF-16 units), name gives the name of one
\ character and lookup gives the character of a name; names and from-names do the same for a whole text, one line per
\ character. The data are the tables of Unicode 16.0.0 held in the ucd
\ vocabulary of this pack (generated from the Unicode Character Database, see the NOTICE file), so the answer is the
\ same in every browser; the general category and the script are never taken from the regular-expression engine of the
\ host. Written in FL on the core words and the table words; no primitives. Errors are raised with fail-coerce.
IN: codepoint

\ ---- the cells of a row ----

: _hex ( v:int n:int -- str )
  v n pad-hex upper ;

\ The character as a cell: a control character as its Control Pictures symbol (U+2400 + the code, U+2421 for DEL),
\ another control, a private-use code point and an unassigned code point as U+FFFD, a combining mark after U+25CC
\ DOTTED CIRCLE, any other character as itself.
: _glyph ( cp:int gc:str -- str )
  {
    [ cp 32 < ] [ cp 9216 + cp>str ]
    [ cp 127 = ] [ 9249 cp>str ]
    [ gc "Cc" = gc "Cs" = or gc "Co" = or gc "Cn" = or ] [ 65533 cp>str ]
    [ gc "Mn" = gc "Mc" = or gc "Me" = or ] [ 9676 cp>str cp cp>str cat ]
    [ cp cp>str ]
  } cond ;

: _utf8 ( cp:int -- str )
  cp cp>str str>bytes bytes>list [ 2 _hex ] map " " join ;

: _utf16 ( cp:int -- str )
  cp 65535 >
  [ 55296 cp 65536 - 10 shr + 4 _hex :> hi
    56320 cp 65536 - 1023 band + 4 _hex :> lo
    hi " " cat lo cat ]
  [ cp 4 _hex ] if ;

: _row ( cp:int -- list )
  cp ucdlib:category :> gc
  [ "U+" cp 4 _hex cat emit
    cp gc _glyph emit
    cp gc ucdlib:label emit
    gc emit
    cp ucdlib:script emit
    cp _utf8 emit
    cp _utf16 emit ] collect ;

\ ---- inspect ----

: inspect ( text:str -- ext{table} )
  "A table with one row per code point of the text (not per UTF-16 unit): cp (U+ and the code point in hex, at least 4 digits), char (the character; a Control Pictures symbol for a C0 control or DEL, U+FFFD for another control, a private-use or an unassigned code point, and a combining mark after U+25CC), name (the Unicode name, the first control alias of NameAliases.txt for a control, or <unassigned>, <noncharacter>, <private-use> or <control> when there is none), gc (the general category, two letters), script (the Script property as Scripts.txt writes it, Unknown for an unassigned code point), utf8 and utf16 (the code units in upper-case hex). The data are those of Unicode 16.0.0 in every browser. Each character costs about 1400 interpreter steps, so about 3000 characters are the most that fit the step limit of a run of untrusted pipelines; a longer text is E_LIMIT_STEPS." doc
  "Unicode data" category
  text str>codes [ _row ] map :> rows
  { "cp" "char" "name" "gc" "script" "utf8" "utf16" } rows table:from-rows ;

META: inspect
  use-when "You have text with odd, invisible or look-alike characters and want each code point with its name, category, script and encodings." ;
  see-also name lookup names from-names ;
  link "https://www.unicode.org/reports/tr44/" "UAX #44: Unicode Character Database" ;
  link "https://www.unicode.org/Public/16.0.0/ucd/UnicodeData.txt" "UnicodeData.txt, Unicode 16.0.0" ;
;

\ ---- name and lookup ----

\ The name of a code point as name gives it, or the empty text when it has none (the label is a placeholder in angle
\ brackets).
: _named ( cp:int -- str )
  cp dup ucdlib:category ucdlib:label :> n
  n "<" starts-with? [ "" ] [ n ] if ;

: name ( text:str -- str )
  "The Unicode name of a one-character text, from UnicodeData.txt (Unicode 16.0.0): the name that is listed, the computed name of a Hangul syllable or of an ideograph named by a rule (CJK UNIFIED IDEOGRAPH-4E00), or for a control character its first control alias of NameAliases.txt (NULL for U+0000). A text of other than one character, and a character that has no name (an unassigned or private-use code point, a noncharacter, a control with only another kind of alias), is E_COERCE." doc
  "Unicode data" category
  text str>codes :> cs
  cs len 1 = not [ "the text must be exactly one character" fail-coerce ] when
  cs 0 nth :> cp
  cp _named :> n
  n len 0 = [ "U+" cp 4 _hex cat " has no name" cat fail-coerce ] when
  n ;

META: name
  use-when "You have one character, such as a look-alike or an invisible one, and want its Unicode name." ;
  see-also inspect lookup names from-names ;
  inverse lookup ;
  link "https://www.unicode.org/Public/16.0.0/ucd/UnicodeData.txt" "UnicodeData.txt, Unicode 16.0.0" ;
  link "https://www.unicode.org/Public/16.0.0/ucd/NameAliases.txt" "NameAliases.txt, Unicode 16.0.0" ;
  checks output utf8 ;
;

: lookup ( query:str -- str )
  "The character that has a Unicode name or a NameAliases.txt alias (Unicode 16.0.0), such as SNOWMAN, ZWJ or CJK UNIFIED IDEOGRAPH-4E00. The match ignores case, underscores and the spacing between words, and the hyphens too unless the name is written exactly (UAX #44, rule LM2: left to right mark finds LEFT-TO-RIGHT MARK). Hangul syllable names and the names that follow a rule are computed. A name that no character has is E_COERCE." doc
  "Unicode data" category
  query ucdlib:lookup-cp :> cp
  cp 0 < [ "no character has this name" fail-coerce ] when
  cp cp>str ;

META: lookup
  use-when "You have the Unicode name of a character, such as SNOWMAN or ZERO WIDTH JOINER, or an alias such as ZWJ, and want the character itself." ;
  see-also name inspect names from-names ;
  inverse name ;
  link "https://www.unicode.org/reports/tr44/#UAX44-LM2" "UAX #44: loose matching of names" ;
  link "https://www.unicode.org/Public/16.0.0/ucd/NameAliases.txt" "NameAliases.txt, Unicode 16.0.0" ;
  checks output utf8 ;
;

\ ---- names and from-names ----

\ The line of one code point: its name, or U+ and the code point in hex when it has none.
: _line ( cp:int -- str )
  cp _named :> n
  n len 0 = [ "U+" cp 4 _hex cat ] [ n ] if ;

: names ( text:str -- str )
  "The Unicode names of a text, one line per code point (not per UTF-16 unit), joined with newlines and with none at the end. Each line is what name gives for that character: the listed or computed name, or the first control alias of a control. A character that has no name (an unassigned or private-use code point, a noncharacter, a control with only another kind of alias) gives U+ and its code point in upper-case hex, at least 4 digits, which from-names reads back. Empty text gives empty text. Each character costs about 800 interpreter steps, so about 6000 characters are the most that fit the step limit of a run; a longer text is E_LIMIT_STEPS." doc
  "Unicode data" category
  text str>codes [ _line ] map "\n" join ;

META: names
  use-when "You have a text, such as one with odd, invisible or look-alike characters, and want the Unicode name of each character as a list of lines." ;
  see-also inspect name lookup from-names ;
  inverse from-names ;
  link "https://www.unicode.org/Public/16.0.0/ucd/UnicodeData.txt" "UnicodeData.txt, Unicode 16.0.0" ;
  link "https://www.unicode.org/Public/16.0.0/ucd/NameAliases.txt" "NameAliases.txt, Unicode 16.0.0" ;
  checks output utf8 ;
;

\ A line of the form U+ and 4 to 6 hex digits, in either case.
: _cp-line? ( line:str -- bool )
  line "^[Uu]\\+[0-9A-Fa-f]{4,6}$" "" regex:test ;

\ The character of one non-blank line: the code point of a U+ line, or the character of the name.
: _char-of ( line:str -- str )
  line _cp-line? [
    line 2 line len slice 16 str>int-radix :> cp
    {
      [ cp 1114111 > ] [ "the line '" line cat "' is above U+10FFFF" cat fail-coerce ]
      [ cp 55296 >= cp 57343 <= and ] [ "the line '" line cat "' is a surrogate" cat fail-coerce ]
      [ cp cp>str ]
    } cond
  ] [
    line ucdlib:lookup-cp :> cp
    cp 0 < [ "no character has the name '" line cat "'" cat fail-coerce ] when
    cp cp>str
  ] if ;

\ The line without one trailing carriage return.
: _chomp ( line:str -- str )
  line "\r" ends-with? [ line 0 line len 1 - slice ] [ line ] if ;

: from-names ( text:str -- str )
  "The text whose characters have the names of the lines, the inverse of names. A line is split off at each newline, loses one trailing carriage return, and is skipped when it is empty or only white space. A line of the form U+ followed by 4 to 6 hex digits (in either case, u+ too) is that code point, and is E_COERCE above U+10FFFF or for a surrogate (U+D800 to U+DFFF). Any other line is a Unicode name or a NameAliases.txt alias, matched as lookup does (ignoring case, underscores and the spacing between words); a name that no character has is E_COERCE and the message quotes the line. Empty text gives empty text. Each line of a name costs about 1300 interpreter steps (a U+ line about 200), so about 3800 names are the most that fit the step limit of a run; a longer text is E_LIMIT_STEPS. A host that cannot stop a run in progress refuses it, as it does lookup, because the match of a name uses a regular expression." doc
  "Unicode data" category
  text "\n" split [ _chomp ] map [ strip-space len 0 > ] filter [ _char-of ] map "" join ;

META: from-names
  use-when "You have the Unicode names of characters, one per line (as names gives them, with U+ lines for the nameless ones), and want the text they spell." ;
  see-also lookup name inspect names ;
  inverse names ;
  link "https://www.unicode.org/reports/tr44/#UAX44-LM2" "UAX #44: loose matching of names" ;
  link "https://www.unicode.org/Public/16.0.0/ucd/NameAliases.txt" "NameAliases.txt, Unicode 16.0.0" ;
  checks output utf8 ;
;
