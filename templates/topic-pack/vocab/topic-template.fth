\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ topic-template: the example vocabulary of a topic pack. One op, written in FL over the words of the math pack.
\
\   topic-template:midpoint ( a:str b:str -- str )  the fraction halfway between two fractions
IN: topic-template

\ A typed slot coerces the text to the kind at the call, so this is the parser.
: _rat-in ( x:ext{rat} -- ext{rat} ) x ;

\ calc:fraction reads the text as the calculator does (trimmed, refused with E_COERCE) and writes it in lowest terms.
: _rat ( t:str -- ext{rat} ) t calc:fraction _rat-in ;

\ A fraction prints itself; a whole number comes back as a plain int.
: _text ( x:any -- str )
  x type "ext" = [ x ext>text ] [ x value:to-text ] if ;

: midpoint ( a:str b:str="0" -- str )
  "Find the fraction halfway between two fractions, exactly: 1/3 and 1/2 give 5/12. Each is a fraction n/d or an integer. The result is in lowest terms, and is an integer when the denominator comes to 1. Text that is not a fraction is E_COERCE." doc
  "Math" category
  a _rat b _rat + "1/2" _rat * _text ;

META: midpoint
  use-when "You have two fractions or integers and want the exact number halfway between them." ;
  param b "The second fraction, written n/d, or an integer." ;
  expects "A fraction written n/d, or an integer" ;
;
