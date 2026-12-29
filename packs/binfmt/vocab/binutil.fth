\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ binutil: what two or more of the formats of the binfmt pack share: errors with an offset, the checks on lengths, nesting
\ and text of the readers of BSON, Ion and Thrift, and the text of a decimal, a time stamp and a NUL-padded name.
\ Internal: its words are callable from the other vocabularies of the pack but are never listed in the catalogue.
IN: binutil

\ ---- errors and bounds; format names the data in a message, such as "Ion data" ----

: invalid ( why:str at:int format:str -- )
  "E_COERCE: the data are not valid, with the reason and the offset." doc
  "invalid " format cat ": " cat why cat " at offset " cat at int>str cat fail-coerce ;

: need ( p:int n:int lim:int what:str format:str -- )
  "E_COERCE unless the n bytes from p fit before lim; what names the field." doc
  p n + lim > [
    what " is cut short: it needs " cat n int>str cat " bytes and " cat lim p - 0 max int>str cat " are left" cat
    p format invalid ] when ;

: check-depth ( depth:int max:int p:int format:str -- )
  "E_COERCE when the nesting at p is deeper than max levels." doc
  depth max > [ "nesting is deeper than " max int>str cat " levels" cat p format invalid ] when ;

: utf8 ( b:bytes at:int format:str -- str )
  "The bytes as text; E_COERCE when they are not UTF-8." doc
  [ b bytes>str ] [ drop "text that is not valid UTF-8" at format invalid ] try ;

\ ---- values ----

: one-field ( key:str v:any -- record )
  "A record with one field." doc
  { { key v } } >record ;

: bit? ( v:int m:int -- bool )
  "Whether v has a bit of the mask m." doc
  v m band 0 <> ;

: decimal-text ( minus:bool coef:int e:int -- str )
  "The text of coef * 10^e: digits with a point when the exponent is below 0 and the adjusted exponent is -6 or more, else d.dddE+n." doc
  coef int>str :> c
  c len :> n
  e n + 1 - :> adj
  n e + :> pos
  e 0 < adj -6 >= and :> plain
  {
    [ e 0 = ] [ c ]
    [ plain pos 0 > and ] [ c 0 pos slice "." cat c pos n slice cat ]
    [ plain pos 0 = and ] [ "0." c cat ]
    [ plain ] [ "0." 0 pos neg zero-pad cat c cat ]
    [ c 0 1 slice n 1 > [ "." cat c 1 n slice cat ] when "E" cat adj 0 >= [ "+" ] [ "-" ] if cat adj abs int>str cat ]
  } cond :> body
  minus [ "-" body cat ] [ body ] if ;

\ ---- the reports of program files ----

: text-to-nul ( d:bytes from:int to:int -- str )
  "The text up to the first NUL of d from `from` on, at most to `to`." doc
  from to >= [ "" ] [
    d from to slice bytes>latin1 "\x00" split 0 nth ] if ;

MEMO: _weekdays ( -- list )
  { "Sun" "Mon" "Tue" "Wed" "Thu" "Fri" "Sat" } ;

MEMO: _months ( -- list )
  { "Jan" "Feb" "Mar" "Apr" "May" "Jun" "Jul" "Aug" "Sep" "Oct" "Nov" "Dec" } ;

: ctime ( t:int -- str )
  "A Unix time as the C function ctime and objdump write it, in UTC: Thu Jan  1 00:00:02 1970." doc
  t 86400 div :> days
  t 86400 mod :> tod
  days util:civil-from-days :> d :> m :> y
  _weekdays days 4 + 7 mod nth " " cat
  _months m 1 - nth cat " " cat
  d int>str 2 util:pad-left cat " " cat
  tod 3600 div 2 util:zero-pad cat ":" cat
  tod 60 div 60 mod 2 util:zero-pad cat ":" cat
  tod 60 mod 2 util:zero-pad cat " " cat
  y int>str cat ;
