\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ legacyutil: what the encodings of the legacy-text pack share. Internal: callable from the other vocabularies of the pack,
\ never listed in the catalogue.
IN: legacyutil

: check-name ( name:str -- )
  "E_RANGE unless the file name of a framed encoding has a character and no control character." doc
  name len 0 =
  [ "the file name cannot be empty" fail-range ] when
  name str>codes [ dup 32 < swap 127 = or ] any?
  [ "the file name cannot contain a control character" fail-range ] when ;
