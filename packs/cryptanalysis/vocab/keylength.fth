\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ keylength: the length of the key of a polyalphabetic cipher (Vigenere and its relatives) or of a repeating-key XOR, from
\ the ciphertext alone. Three views of one fact: a key of length k makes every k-th symbol come from one alphabet, so (1)
\ a piece of plaintext that occurs twice at a distance that is a multiple of k is enciphered twice in the same way and
\ the ciphertext repeats at that distance (Kasiski), (2) a ciphertext lined up against itself shifted by a multiple of k
\ agrees at about the rate of plain text with itself, much above the rate of other shifts (autocorrelation, the
\ coincidence count of Friedman), and (3) the columns of the ciphertext written in rows of k each have the index of
\ coincidence of the plain language when k is right. `estimate` combines the last two and ranks the lengths. Written in
\ FL on the core words and on analysis:index-of-coincidence; the shared helpers are in the internal vocabulary cautil.
IN: keylength

\ ---- Kasiski ----

\ The rows of the repeats: for each pair of successive occurrences of an n-gram, further apart than the n-gram is long, a
\ record with the gram, the position of the first, the position of the next and the distance. The rows are in the order of
\ their first position.
: _repeats ( text:str n:int -- list )
  text len n - 1 + :> count
  count 0 > [ 0 count range [ :> i { text i i n + slice i } ] map ] [ { } ] if
  [ 0 nth ] sort-by :> sorted
  sorted len 1 > [
    sorted 0 sorted len 1 - slice sorted 1 sorted len slice zip
    [ :> p p 0 nth 0 nth p 1 nth 0 nth = p 1 nth 1 nth p 0 nth 1 nth - n >= and ] filter
    [
      :> p
      p 0 nth :> a
      p 1 nth :> b
      {
        { "gram" a 0 nth latin1>bytes }
        { "position" a 1 nth }
        { "next" b 1 nth }
        { "distance" b 1 nth a 1 nth - }
      } >record
    ] map
    [ "position" get ] sort-by
  ] [ { } ] if ;

\ How many of the distances each factor from 2 to max-factor divides, as records with the factor and the count, the
\ factors that divide none left out, the most frequent first (the smaller factor first among equals).
: _factors ( distances:list max-factor:int -- list )
  2 max-factor 1 + range [ :> f { { "factor" f } { "count" distances [ f mod 0 = ] filter len } } >record ] map
  [ "count" get 0 > ] filter
  [ :> r r "count" get neg 1000 * r "factor" get + ] sort-by ;

: kasiski ( data:bytes min-length:int[2..32]=3 max-factor:int[2..256]=40 letters-only:bool=false -- record )
  "Kasiski examination: the n-grams of min-length bytes that occur more than once, with the distances between successive occurrences, and the tally of the factors of those distances. A key of length k leaves repeats at distances that are multiples of k, so the key length is a factor that many distances share (a small factor such as 2 or 3 is common by chance: look for the largest of the high counts). The result is a record: repeats, a list of records with gram (bytes), position, next and distance, in the order of position; and factors, a list of records with factor and count, most frequent first. Repeats that overlap themselves are not counted. With letters-only, only the ASCII letters count, in upper case." doc
  "Analysis" category
  data letters-only cautil:prepare bytes>latin1 min-length _repeats :> rows
  rows [ "distance" get ] map max-factor _factors :> factors
  { { "repeats" rows } { "factors" factors } } >record ;

META: kasiski
  use-when "You have a Vigenere-type or repeating-key XOR ciphertext and want its key length from repeated pieces of it and the factors of their distances." ;
  param min-length "The length of the repeated pieces to look for. 3 is usual; use more for long texts." ;
  param max-factor "The largest factor to tally." ;
  param letters-only "Look only at the ASCII letters, in upper case, as for a text with spaces and punctuation left in." ;
  see-also keylength:estimate keylength:autocorrelation ;
  link "https://en.wikipedia.org/wiki/Kasiski_examination" "Kasiski examination on Wikipedia" ;
;

\ ---- autocorrelation ----

: autocorrelation ( data:bytes max-shift:int[1..4096]=40 letters-only:bool=false -- list )
  "The coincidence count at each shift from 1 to max-shift: the data lined up against itself moved by the shift, and the number of positions at which the two agree. A record per shift with shift, count, compared (the positions compared, the length minus the shift) and rate-ppm (count over compared, in parts per million). A shift that is a multiple of the key length of a repeating key stands out. Shifts that leave nothing to compare are left out. With letters-only, only the ASCII letters count, in upper case. Fewer than two bytes are E_RANGE." doc
  "Analysis" category
  data letters-only cautil:prepare :> d
  d len :> n
  n 2 < [ "fewer than two bytes to compare" fail-range ] when
  1 max-shift n 1 - min 1 + range [
    :> s
    d 0 n s - slice d s n slice cautil:coincidences :> c
    { { "shift" s } { "count" c } { "compared" n s - } { "rate-ppm" c n s - cautil:ratio-ppm } } >record
  ] map ;

META: autocorrelation
  use-when "You have a ciphertext and want to see at which shifts it agrees with itself most, which for a repeating key shows the multiples of the key length." ;
  param max-shift "The largest shift to try." ;
  param letters-only "Look only at the ASCII letters, in upper case." ;
  see-also keylength:estimate keylength:kasiski analysis:index-of-coincidence ;
  link "https://en.wikipedia.org/wiki/Index_of_coincidence" "Index of coincidence on Wikipedia" ;
;

\ ---- the estimate ----

\ The mean of the index of coincidence of the k columns of the data, a float.
: _column-ioc ( data:bytes k:int scope:str -- num )
  0 k range [ :> j data k j cautil:column scope false analysis:index-of-coincidence ] map
  0.0 [ + ] reduce k / ;

\ The rate of the coincidences of the data with itself shifted by k, a float.
: _shift-rate ( data:bytes k:int -- num )
  data len :> n
  data 0 n k - slice data k n slice cautil:coincidences n k - / ;

\ Whether k is a multiple of a shorter length of the pool that scores at least three quarters as well as k: then k is
\ taken to be a multiple of a shorter key, not a key of its own. The scores are those of the lengths ks.
: _multiple? ( k:int own:num ks:list scores:list -- bool )
  0 ks len range [ :> i ks i nth :> d k d mod 0 = d k < and scores i nth own 0.75 * >= and ] any? ;

: estimate ( data:bytes max-length:int[2..256]=40 top:int[1..64]=5 letters-only:bool=false -- list )
  "The most probable key lengths, best first. Each length from 2 to max-length is first scored by the rate of the coincidences of the data with itself shifted by the length; for the 3 times top best of them (8 at the least) the mean index of coincidence of the columns is worked out too (analysis:index-of-coincidence, over the 26 letters with letters-only, else over the 256 byte values). The score of a length is the mean of the two. A length that is a multiple of a shorter one that scores at least three quarters as well is ranked below it. A record per length with length, score, ioc and autocorrelation, the last three in parts per million. A length is tried only when each column has at least two bytes, so the longest is half the data. Fewer than four bytes are E_RANGE." doc
  "Analysis" category
  data letters-only cautil:prepare :> d
  d len :> n
  n 4 < [ "fewer than four bytes to analyse" fail-range ] when
  max-length n 2 div min :> hi
  letters-only [ "letters" ] [ "bytes" ] if :> scope
  2 hi 1 + range [ :> k { k d k _shift-rate } ] map :> rates
  top 3 * 8 max hi 1 - min :> pool
  rates [ 1 nth neg ] sort-by 0 pool slice [ 0 nth ] map sort :> ks
  ks [ :> k { d k scope _column-ioc rates k 2 - nth 1 nth } ] map :> parts
  parts [ :> p p 0 nth p 1 nth + 2 / ] map :> scores
  0 ks len range [
    :> i
    ks i nth :> k
    parts i nth :> p
    scores i nth :> own
    k own ks scores _multiple? [ own 0.5 * ] [ own ] if :> key
    {
      key
      {
        { "length" k }
        { "score" own 1000000 * round }
        { "ioc" p 0 nth 1000000 * round }
        { "autocorrelation" p 1 nth 1000000 * round }
      } >record
    }
  ] map
  [ 0 nth neg ] sort-by [ 1 nth ] map :> ranked
  ranked 0 top ranked len min slice ;

META: estimate
  use-when "You have a Vigenere-type or repeating-key XOR ciphertext and want its most probable key lengths, ranked, to split it into columns that are each a simple cipher." ;
  param max-length "The longest key length to try." ;
  param top "How many lengths to give." ;
  param letters-only "Look only at the ASCII letters, in upper case, and score the columns over 26 letters. Without it the columns are scored over all 256 byte values, as for XOR." ;
  see-also keylength:kasiski keylength:autocorrelation analysis:index-of-coincidence ;
  link "https://en.wikipedia.org/wiki/Index_of_coincidence" "Index of coincidence on Wikipedia" ;
  link "https://en.wikipedia.org/wiki/Vigen%C3%A8re_cipher" "Vigenere cipher on Wikipedia" ;
;
