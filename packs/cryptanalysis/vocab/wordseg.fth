\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ wordseg: put the spaces back into English text that has lost them, such as the plaintext of a solved substitution
\ cipher. Every run of letters is cut into the words of the most probable split under a unigram model of word
\ frequencies (src/words.ts, counted from six public-domain books by scripts/gen-words.mjs). The search is a private
\ primitive of src/prims/wordseg.ts, a dynamic program over a table too large to walk in FL; the documentation is FL.
IN: wordseg

: segment ( data:str -- str )
  "Insert spaces between the English words of run-together text, as in ATTHEEDGEOFTHEVILLAGE giving AT THE EDGE OF THE VILLAGE. Each maximal run of the letters A to Z and a to z is cut on its own; the other characters (spaces, punctuation, digits, letters with accents) are kept where they are and end a run, and every letter keeps its case: only spaces are added, and none is added to a run that is one word. The cut is the most probable split under a unigram model: the score of a split is the sum of the log10 probabilities of its words, found by dynamic programming. A word of the table (all the 30297 words of six English books from Project Gutenberg, counted by scripts/gen-words.mjs) scores log10 of its relative frequency; any other string of L letters is an unknown word and scores log10 m + log10 ((1 - q) / q) + L log10 (q / 26), where m is the share of the words that are not in the table, q = 1 - 1 / mean for the mean length of those words (a geometric length) and each letter has the probability 1/26. Every unknown piece pays that constant, so a long run of letters that is not English stays whole instead of being cut into junk, unless a cut makes a known word. In held-out tests on running English text about 97 words in 100 are found. The words are the vocabulary of these books (19th-century fiction): modern words, names and rare words may be cut wrongly or left joined; single letters are only a and i." doc
  "Analysis" category
  data wordseg:_segment ;

META: segment
  use-when "Text has lost its spaces, such as the output of a solved substitution cipher in capitals: put the spaces back, then fix the case with a later step." ;
  see-also subsolve:solve classical:substitute ;
  link "https://en.wikipedia.org/wiki/Word_segmentation" "Word segmentation on Wikipedia" ;
  link "https://en.wikipedia.org/wiki/Viterbi_algorithm" "Viterbi algorithm on Wikipedia" ;
;
