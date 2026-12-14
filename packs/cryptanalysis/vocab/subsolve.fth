\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ subsolve: break a simple substitution cipher (every letter of the alphabet replaced by another, always the same one)
\ from the ciphertext alone, by hill climbing on the quadgram statistics of English. The fitness of a key is the sum of
\ the log10 probabilities of the quadgrams of the text it deciphers to; a climb swaps the plain letters of two cipher
\ letters and keeps the swap when the fitness rises, from a start key (the first restart: the letters in order of
\ frequency; the others: a random key from the seeded generator), and the best of the restarts is the answer. The
\ search and the table (src/quadgrams.ts, counted from six public-domain books by scripts/gen-ngrams.mjs) are in the
\ private primitives of src/prims/subsolve.ts; the records and the documentation are FL.
IN: subsolve

: solve ( data:bytes restarts:int[1..200]=20 iterations:int[50..100000]=5000 seed:int[0..4294967295]=1 -- record )
  "Solve a monoalphabetic substitution of the letters A to Z by hill climbing on English quadgram statistics. Only ASCII letters are changed (case is kept); every other byte, and the spaces and punctuation of the text, are kept as they are. The result is a record: key, the 26 letters that the cipher letters A to Z stand for (cipher to plain; a cipher letter that does not occur in the text is given the plain letters left over, in order); plaintext, the text deciphered with it (the data must be UTF-8 text); score, the mean log10 probability of the quadgrams of the plaintext (about -4.1 for English, about -6.0 for random letters: judge a result by it); and seed. Each of restarts starts from a key (the first from the letter frequencies, the others random), climbs by swapping the plain letters of two cipher letters while the score rises, then shakes the key and climbs again until iterations swaps have been tried; the best key of all is returned. The run is the same for the same seed. At least 40 letters are needed, else E_RANGE; in tests on English a text of 300 letters was solved about 19 times in 20, 150 to 200 letters about 5 times in 6, 100 letters 2 times in 3 and 60 letters 1 time in 3. A text that is not English, or not a substitution, still gets its best key: check the score. At most the first 3000 letters take part in the search. E_LIMIT_TIME when the run's time is used up." doc
  "Analysis" category
  data restarts iterations seed subsolve:_solve :> r
  {
    { "key" r 0 nth }
    { "plaintext" r 1 nth bytes>str }
    { "score" r 2 nth }
    { "seed" seed }
  } >record ;

META: solve
  use-when "You have a ciphertext in which each letter stands for another one, all through the text, and no key: recover the key and the plain English." ;
  param restarts "How many climbs to run, each from a new start key. More is slower and more sure." ;
  param iterations "The most swaps of two key letters tried in one climb." ;
  param seed "The seed of the random start keys: the same seed gives the same result." ;
  see-also classical:substitute subsolve:score ;
  link "https://en.wikipedia.org/wiki/Substitution_cipher" "Substitution cipher on Wikipedia" ;
  link "https://en.wikipedia.org/wiki/Hill_climbing" "Hill climbing on Wikipedia" ;
;

: score ( data:bytes -- num )
  "The quadgram fitness of a text: the mean log10 probability of the quadgrams of its letters (A to Z, either case; all other bytes are dropped and the letters run together), from the table counted in six English books. English scores about -4.1 and a text of random letters about -6.0; the more negative, the less like English. At least 4 letters are needed, else E_RANGE; a few hundred letters give a steady value." doc
  "Analysis" category
  data subsolve:_score ;

META: score
  use-when "You have a text and want to know how much it looks like English, as one number to compare with another text or with the result of a solver." ;
  see-also subsolve:solve ;
  link "https://en.wikipedia.org/wiki/N-gram" "N-gram on Wikipedia" ;
;
