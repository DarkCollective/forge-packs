\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ numtheory: the public text ops of the pack, FL over ntio, ntprime, ntmod and ntcf. Integers are read exactly from
\ text; every op bounds the size of its input so that it ends within the limits of an untrusted run. Extended gcd,
\ modular inverse and modular power are the core ops arith:ext-gcd, arith:mod-inverse and arith:mod-pow.
\
\   primality next-prime prev-prime factor divisors divisor-count divisor-sum totient carmichael mobius
\   crt diophantine order primitive-root jacobi sqrt-mod continued-fraction sqrt-continued-fraction
\   convergents best-approximation pell
IN: numtheory

\ ---- private: text in, text out ----

: _int ( text:str -- int )
  text 100 "a number" ntio:integer ;

: _modulus ( text:str -- int )
  text _int :> m
  m 1 < [ "the modulus must be 1 or more" fail-range ] when
  m ;

: _powers ( text:str -- list )
  text _int :> n
  n 1 < [ "the number must be 1 or more" fail-range ] when
  n ntprime:powers ;

: _radicand ( text:str -- int )
  text 30 "n" ntio:integer :> n
  n 0 < [ "n must not be negative" fail-range ] when
  n ;

\ ( numerator denominator )
: _rational ( text:str -- int int )
  text 100 "the number" ntio:rational dup 0 nth swap 1 nth ;

: _prime-text ( p:int -- str )
  p int>str p ntprime:proven-limit >= [ " (probable prime)" cat ] when ;

: _power-text ( pe:list -- str )
  pe 0 nth :> p
  pe 1 nth :> e
  p int>str e 1 > [ "^" cat e int>str cat ] when
  p ntprime:proven-limit >= [ " (probable prime)" cat ] when ;

\ The one word of a part of a line, such as the remainder in " 2 ": other text is E_COERCE.
: _one ( text:str -- str )
  text util:tokens :> ws
  ws len 1 <> [ "every line must hold a remainder and a modulus" fail-coerce ] when
  ws 0 nth ;

\ "a m": a remainder and a modulus separated by white space.
: _two ( text:str -- list )
  text util:tokens :> ws
  ws len 2 <> [ "every line must hold a remainder and a modulus" fail-coerce ] when
  { ws 0 nth _int ws 1 nth _modulus } ;

\ "a mod m", the word mod in any letter case.
: _mod-pair ( text:str -- list )
  text lower "mod" split :> parts
  parts len 2 <> [ "every line must hold a remainder and a modulus" fail-coerce ] when
  { parts 0 nth _one _int parts 1 nth _one _modulus } ;

\ One congruence: "a m", "a mod m" or "x = a mod m"; the x must be written exactly so.
: _congruence ( line:str -- list )
  line "=" split :> sides
  sides len 2 > [ "every line must hold a remainder and a modulus" fail-coerce ] when
  sides len 2 = [
    sides 0 nth util:trim-space "x" = not [ "every line must hold a remainder and a modulus" fail-coerce ] when
    sides 1 nth _mod-pair
  ] [
    line lower "mod" split len 2 = [ line _mod-pair ] [ line _two ] if
  ] if ;

: _cf-text ( ts:list -- str )
  ts [ int>str ] map :> s
  "[" s 0 nth cat s len 1 > [ "; " cat s 1 s len slice ", " join cat ] when "]" cat ;

: _fraction-text ( f:list -- str )
  f 0 nth int>str "/" cat f 1 nth int>str cat ;

\ ---- ops ----

: primality ( data:str -- str )
  "Whether an integer is prime: the answer is prime, composite, probable prime, or neither prime nor composite (for 0, 1 and negative numbers). Below 3,317,044,064,679,887,385,961,981 the answer is proven: no composite passes the Miller-Rabin test with the 13 bases 2 to 41 (Sorenson and Webster; OEIS A014233), and this test uses the first 40 primes, 2 to 173, as bases. At or above that bound a number that passes is called a probable prime, never prime. At most 1000 digits, else E_RANGE; text that is not an integer is E_COERCE." doc
  "Number theory" category
  data 1000 "the input" ntio:integer :> n
  {
    [ n 2 < ] [ "neither prime nor composite" ]
    [ n util:prime? not ] [ "composite" ]
    [ n ntprime:proven-limit < ] [ "prime" ]
    [ "probable prime" ]
  } cond ;

META: primality
  use-when "You have a whole number, even a large one, and want to know whether it is prime." ;
  link "https://en.wikipedia.org/wiki/Miller%E2%80%93Rabin_primality_test" "Miller-Rabin primality test on Wikipedia" ;
  expects "One integer" ;
;

: next-prime ( data:str -- str )
  "The smallest prime above the integer (2 for any number below 2). A probable prime is a number at or above 3,317,044,064,679,887,385,961,981 that passes the Miller-Rabin test with the first 40 primes, 2 to 173, as bases; a composite is not excluded there. Such a result is marked (probable prime). At most 300 digits, else E_RANGE; text that is not an integer is E_COERCE." doc
  "Number theory" category
  data 300 "the input" ntio:integer :> n
  n 2 < [ 2 ] [ n 1 + 1 bor [ dup util:prime? not ] [ 2 + ] while ] if _prime-text ;

META: next-prime
  use-when "You want the first prime after a given number." ;
  see-also numtheory:prev-prime ;
  expects "One integer" ;
;

: prev-prime ( data:str -- str )
  "The largest prime below the integer. A number of 2 or less has none (E_RANGE). A probable prime is a number at or above 3,317,044,064,679,887,385,961,981 that passes the Miller-Rabin test with the first 40 primes, 2 to 173, as bases; a composite is not excluded there. Such a result is marked (probable prime). At most 300 digits, else E_RANGE; text that is not an integer is E_COERCE." doc
  "Number theory" category
  data 300 "the input" ntio:integer :> n
  n 2 <= [ "there is no prime below this number" fail-range ] when
  n 3 = [ 2 ] [ n 2 - 1 bor [ dup util:prime? not ] [ 2 - ] while ] if _prime-text ;

META: prev-prime
  use-when "You want the last prime before a given number." ;
  see-also numtheory:next-prime ;
  expects "One integer above 2" ;
;

: factor ( data:str -- str )
  "The prime factorisation, such as 2^3 * 3^2 * 5 for 360, with -1 * in front of a negative number; 1 gives 1. 0 has no factorisation (E_RANGE). Trial division by the primes below 200, then Pollard's rho method (Brent's form, fixed constants, so the result is the same every time) with a bounded count of steps: it usually finds factors of up to 10 or 11 digits; a composite cofactor that is left is E_RANGE and is never shown as a prime. A probable prime is a number at or above 3,317,044,064,679,887,385,961,981 that passes the Miller-Rabin test with the first 40 primes, 2 to 173, as bases; a composite is not excluded there. Such a factor is marked (probable prime). At most 100 digits, else E_RANGE; text that is not an integer is E_COERCE." doc
  "Number theory" category
  data _int :> n
  n 0 = [ "0 has no prime factorisation" fail-range ] when
  n abs ntprime:powers [ _power-text ] map " * " join :> body
  {
    [ n 1 = ] [ "1" ]
    [ n -1 = ] [ "-1" ]
    [ n 0 < ] [ "-1 * " body cat ]
    [ body ]
  } cond ;

META: factor
  use-when "You need the prime factors of an integer." ;
  link "https://en.wikipedia.org/wiki/Pollard%27s_rho_algorithm" "Pollard's rho algorithm on Wikipedia" ;
  expects "One integer, not 0" ;
;

: divisors ( data:str -- str )
  "Every positive divisor, one per line, ascending. The input is one integer of 1 or more, at most 100 digits. 0 and negative numbers are E_RANGE; text that is not an integer is E_COERCE. A number with more than 10000 divisors is E_RANGE. The number is factored first, so a number with two large prime factors can be E_RANGE (work limit); factors at or above 3.3e24 are only probable primes." doc
  "Number theory" category
  data _powers :> pw
  pw ntmod:divisor-count 10000 > [ "the number has more than 10000 divisors, the limit" fail-range ] when
  pw ntmod:divisors [ int>str ] map "\n" join ;

META: divisors
  use-when "You want the list of all divisors of a positive integer." ;
  expects "One positive integer" ;
;

: divisor-count ( data:str -- str )
  "How many positive divisors the number has (tau). The input is one integer of 1 or more, at most 100 digits. 0 and negative numbers are E_RANGE; text that is not an integer is E_COERCE. The number is factored first, so a number with two large prime factors can be E_RANGE (work limit); factors at or above 3.3e24 are only probable primes." doc
  "Number theory" category
  data _powers ntmod:divisor-count int>str ;

META: divisor-count
  use-when "You want to know how many divisors a number has, without listing them." ;
  see-also numtheory:divisors ;
  expects "One positive integer" ;
;

: divisor-sum ( data:str -- str )
  "The sum of the positive divisors, the number itself included (sigma). The input is one integer of 1 or more, at most 100 digits. 0 and negative numbers are E_RANGE; text that is not an integer is E_COERCE. The number is factored first, so a number with two large prime factors can be E_RANGE (work limit); factors at or above 3.3e24 are only probable primes." doc
  "Number theory" category
  data _powers ntmod:divisor-sum int>str ;

META: divisor-sum
  use-when "You want the sum of all divisors, for example to test for a perfect number." ;
  expects "One positive integer" ;
;

: totient ( data:str -- str )
  "Euler's phi: how many of the numbers 1 to n share no factor with n (1 for n = 1). The input is one integer of 1 or more, at most 100 digits. 0 and negative numbers are E_RANGE; text that is not an integer is E_COERCE. The number is factored first, so a number with two large prime factors can be E_RANGE (work limit); factors at or above 3.3e24 are only probable primes." doc
  "Number theory" category
  data _powers ntmod:totient int>str ;

META: totient
  use-when "You need Euler's totient of a number, as in RSA." ;
  link "https://en.wikipedia.org/wiki/Euler%27s_totient_function" "Euler's totient function on Wikipedia" ;
  expects "One positive integer" ;
;

: carmichael ( data:str -- str )
  "Carmichael's lambda: the smallest m above 0 with a^m = 1 modulo n for every a that shares no factor with n. The input is one integer of 1 or more, at most 100 digits. 0 and negative numbers are E_RANGE; text that is not an integer is E_COERCE. The number is factored first, so a number with two large prime factors can be E_RANGE (work limit); factors at or above 3.3e24 are only probable primes." doc
  "Number theory" category
  data _powers ntmod:carmichael int>str ;

META: carmichael
  use-when "You need the Carmichael function of a modulus, the exponent of its group of units." ;
  link "https://en.wikipedia.org/wiki/Carmichael_function" "Carmichael function on Wikipedia" ;
  expects "One positive integer" ;
;

: mobius ( data:str -- str )
  "The Moebius function: 0 when a square above 1 divides n, else 1 for an even count of prime factors and -1 for an odd one (1 for n = 1). The input is one integer of 1 or more, at most 100 digits. 0 and negative numbers are E_RANGE; text that is not an integer is E_COERCE. The number is factored first, so a number with two large prime factors can be E_RANGE (work limit); factors at or above 3.3e24 are only probable primes." doc
  "Number theory" category
  data _powers ntmod:mobius int>str ;

META: mobius
  use-when "You need the Moebius function of a number." ;
  link "https://en.wikipedia.org/wiki/M%C3%B6bius_function" "Moebius function on Wikipedia" ;
  expects "One positive integer" ;
;

: crt ( data:str -- str )
  "The Chinese remainder theorem: each line holds a remainder and a modulus, written a m, a mod m or x = a mod m (mod in any letter case, free spacing), so the output can be fed back in; the answer is x = r mod M, with M the least common multiple of the moduli and 0 <= r < M. The moduli need not be coprime; a system without a solution is E_RANGE naming two congruences that disagree. A modulus below 1, no lines, more than 100 lines, a number of more than 100 digits or a combined modulus of more than 1000 digits is E_RANGE; a line that does not hold two integers is E_COERCE." doc
  "Number theory" category
  data util:lines :> ls
  ls len 0 = [ "there are no congruences in the input" fail-range ] when
  ls len 100 > [ "there are more than 100 congruences, the limit" fail-range ] when
  ls [ _congruence ] map ntmod:solve-crt :> r
  "x = " r 0 nth int>str cat " mod " cat r 1 nth int>str cat ;

META: crt
  use-when "You have several remainders of one unknown number and want the number." ;
  link "https://en.wikipedia.org/wiki/Chinese_remainder_theorem" "Chinese remainder theorem on Wikipedia" ;
  expects "Remainder and modulus per line: a m, a mod m or x = a mod m" ;
;

: diophantine ( data:str -- str )
  "All integer solutions of a x + b y = c. The input is the three integers a b c. The answer is x = x0 + k t and y = y0 - m t for every integer t, with x0 the least value of x that is not negative (when b is not 0). With a = b = c = 0 every pair is a solution; no solution (gcd(a, b) does not divide c) is E_RANGE. A number of more than 100 digits is E_RANGE; anything but three integers is E_COERCE." doc
  "Number theory" category
  data util:tokens :> ws
  ws len 3 <> [ "the input must be the three integers a b c" fail-coerce ] when
  ws 0 nth _int ws 1 nth _int ws 2 nth _int ntmod:diophantine ;

META: diophantine
  use-when "You need the integer solutions of a linear equation in two unknowns." ;
  see-also arith:ext-gcd ;
  link "https://en.wikipedia.org/wiki/Diophantine_equation" "Diophantine equation on Wikipedia" ;
  expects "Three integers: a b c" ;
;

: order ( data:str modulus:str -- str )
  "The multiplicative order of the input modulo the modulus: the smallest k above 0 with a^k = 1. A modulus below 1, or a number that shares a factor with the modulus, is E_RANGE. Numbers have at most 100 digits; the modulus and the order of its group are factored, which can be E_RANGE (work limit). Text that is not an integer is E_COERCE." doc
  "Number theory" category
  data _int modulus _modulus ntmod:order int>str ;

META: order
  use-when "You want the smallest power of a number that is 1 modulo another." ;
  param modulus "The modulus, 1 or more." ;
  link "https://en.wikipedia.org/wiki/Multiplicative_order" "Multiplicative order on Wikipedia" ;
  expects "One integer" ;
;

: primitive-root ( data:str -- str )
  "The smallest primitive root modulo the input, a generator of its units (0 for the modulus 1). There is one only when the modulus is 1, 2, 4, p^k or 2 p^k with p an odd prime, else E_RANGE. A modulus below 1 is E_RANGE. At most 100 digits; factoring can be E_RANGE (work limit)." doc
  "Number theory" category
  data _modulus ntmod:primitive-root int>str ;

META: primitive-root
  use-when "You need a generator of the multiplicative group of a modulus." ;
  link "https://en.wikipedia.org/wiki/Primitive_root_modulo_n" "Primitive root on Wikipedia" ;
  expects "One modulus" ;
;

: jacobi ( data:str n:str -- str )
  "The Jacobi symbol (a/n), -1, 0 or 1, of the input a for an odd positive n (the Legendre symbol when n is prime). An even or non-positive n is E_RANGE. Numbers have at most 100 digits; text that is not an integer is E_COERCE." doc
  "Number theory" category
  data _int :> a
  n _int :> m
  m 1 < m 2 mod 0 = or [ "n must be an odd positive integer" fail-range ] when
  a m ntmod:jacobi int>str ;

META: jacobi
  use-when "You need the Jacobi or Legendre symbol of two integers." ;
  param n "An odd positive integer." ;
  link "https://en.wikipedia.org/wiki/Jacobi_symbol" "Jacobi symbol on Wikipedia" ;
  expects "One integer a" ;
;

: sqrt-mod ( data:str p:str -- str )
  "The square roots of the input modulo a prime p, by Tonelli and Shanks: the two roots r and p - r, smaller first, or one when the number is 0 modulo p or p = 2. A number that is not a square modulo p, or a p that is not prime, is E_RANGE; above 3.3e24 p is only tested to be a probable prime, and a result is always checked. Numbers have at most 100 digits." doc
  "Number theory" category
  data _int p _int ntmod:square-roots [ int>str ] map ", " join ;

META: sqrt-mod
  use-when "You need a square root modulo a prime, as in elliptic curve arithmetic." ;
  param p "A prime modulus." ;
  link "https://en.wikipedia.org/wiki/Tonelli%E2%80%93Shanks_algorithm" "Tonelli-Shanks algorithm on Wikipedia" ;
  expects "One integer" ;
;

: continued-fraction ( data:str -- str )
  "The continued fraction of a rational number, such as [3; 7, 16] for 355/113. The first term is the floor, so it can be negative; the others are positive. The input is a fraction n/d, an integer or a decimal, read exactly, each part at most 100 digits. A denominator below 1 is E_RANGE and other text E_COERCE." doc
  "Number theory" category
  data _rational ntcf:terms _cf-text ;

META: continued-fraction
  use-when "You want the partial quotients of a fraction or a decimal." ;
  link "https://en.wikipedia.org/wiki/Continued_fraction" "Continued fraction on Wikipedia" ;
  expects "n/d, an integer or a decimal" ;
;

: sqrt-continued-fraction ( data:str -- str )
  "The continued fraction of the square root of an integer of 0 or more, with the repeating part in parentheses, such as [2; (1, 1, 1, 4)] for 7; a perfect square has one term. A negative number, more than 30 digits, or a period of more than 10000 terms is E_RANGE." doc
  "Number theory" category
  data _radicand :> r
  r util:isqrt :> a0
  r ntio:square? [ "[" a0 int>str cat "]" cat ]
  [ "[" a0 int>str cat "; (" cat r ntcf:period [ int>str ] map ", " join cat ")]" cat ] if ;

META: sqrt-continued-fraction
  use-when "You want the periodic continued fraction of a square root." ;
  link "https://en.wikipedia.org/wiki/Periodic_continued_fraction" "Periodic continued fraction on Wikipedia" ;
  expects "One integer of 0 or more" ;
;

: convergents ( data:str count:int[1..200]=20 -- str )
  "The convergents p/q of a continued fraction, one per line, from the first, at most count of them. The input is a fraction, an integer, a decimal (each part at most 100 digits), or sqrt(n) with n an integer of 0 or more of at most 30 digits. Other text is E_COERCE." doc
  "Number theory" category
  data util:trim-space :> t
  t "sqrt(" starts-with? t ")" ends-with? and
  [ t 5 t len 1 - slice _radicand count ntcf:surd-terms ]
  [ t _rational ntcf:terms ] if :> ts
  ts 0 ts len count min slice ntcf:convergents [ _fraction-text ] map "\n" join ;

META: convergents
  use-when "You want the successive best fractions for a number or a square root." ;
  param count "The most convergents to list, 1 to 200." ;
  link "https://en.wikipedia.org/wiki/Continued_fraction" "Continued fraction on Wikipedia" ;
  expects "n/d, a decimal or sqrt(n)" ;
;

: best-approximation ( data:str max-denominator:str="1000" -- str )
  "The fraction nearest to the number among those with a denominator of at most max-denominator; of two equally near, the one with the smaller denominator. The input is a fraction n/d, an integer or a decimal, read exactly, each part at most 100 digits. A denominator below 1 is E_RANGE and other text E_COERCE. A max-denominator below 1 is E_RANGE." doc
  "Number theory" category
  data _rational :> den :> num
  max-denominator _int :> limit
  limit 1 < [ "max-denominator must be 1 or more" fail-range ] when
  num den limit ntcf:best _fraction-text ;

META: best-approximation
  use-when "You want a simple fraction close to a decimal, with a limit on the denominator." ;
  param max-denominator "The largest denominator allowed, 1 or more." ;
  expects "n/d, an integer or a decimal" ;
;

: pell ( data:str -- str )
  "The fundamental solution of Pell's equation x^2 - n y^2 = 1, the least x and y above 0, as the lines x = and y =. n is an integer above 1 that is not a square (for a square, or n below 2, there is none: E_RANGE), at most 30 digits. A period of more than 10000 terms or a solution of more than 1000 digits is E_RANGE." doc
  "Number theory" category
  data _radicand :> r
  r ntio:square? [ "there is no solution with y above 0: n must be above 1 and not a square" fail-range ] when
  r ntcf:pell :> y :> x
  "x = " x int>str cat "\ny = " cat y int>str cat ;

META: pell
  use-when "You need the smallest solution of x^2 - n y^2 = 1." ;
  link "https://en.wikipedia.org/wiki/Pell%27s_equation" "Pell's equation on Wikipedia" ;
  expects "One integer above 1, not a square" ;
;
