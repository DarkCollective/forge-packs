\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ idutil: shared FL helpers of the identifiers vocabularies. This vocabulary is internal (the manifest marks it
\ `internal`), so its words are callable from the other vocabularies of the pack (idutil:name) but are never listed in the
\ catalogue and have no category. Private (_) words cannot be called across vocabularies, so a helper that two
\ vocabularies need belongs here. It has no see-also: a link between vocabularies is a dependency.
IN: idutil

: strip-separators ( text:str -- str )
  "The text in upper case without spaces and hyphens, which identifiers allow as separators." doc
  text upper strip-space "-" split "" join ;

: digit-values ( digits:str -- list )
  "The values of the characters of the text, most significant first. A character that is not a decimal digit is E_COERCE." doc
  digits str>codes [
    dup dec-digit? not [ "a character is not a decimal digit" fail-coerce ] when
    48 -
  ] map ;
