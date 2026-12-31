\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ stat: descriptive statistics and least-squares regression over lists of numbers (int, fraction or num). Exact numbers
\ give exact results; a num among them gives nums. The words are internal to FL: the ops of `statistics` call them.
\ `to-list` of the math pack turns a matrix or vector into such a list (matrix:to-list).
IN: stat

USING: statdata ;

: _need ( xs:list least:int -- )
  xs len least < [
    least 1 = [ "there are no numbers in the input" ]
    [ "at least " least int>str cat " values are needed" cat ] if
    fail-range
  ] when ;

: total ( xs:list -- any )
  "The sum of the numbers (0 for none)." doc
  "Statistics" category
  xs 0 [ + ] reduce ;

: mean ( xs:list -- any )
  "The arithmetic mean, exactly for exact numbers. Needs one value (E_RANGE)." doc
  "Statistics" category
  xs 1 _need
  xs total xs len statdata:ratio ;

: minimum ( xs:list -- any )
  "The smallest of the numbers. Needs one value (E_RANGE)." doc
  "Statistics" category
  xs 1 _need
  xs xs 0 nth [ min ] reduce ;

: maximum ( xs:list -- any )
  "The largest of the numbers. Needs one value (E_RANGE)." doc
  "Statistics" category
  xs 1 _need
  xs xs 0 nth [ max ] reduce ;

: _between ( s:list j:int f:any -- any )
  s j nth :> lo
  f 0 = [ lo ] [ s j 1 + nth lo - f * lo + ] if ;

: _quantile-sorted ( s:list p:any -- any )
  p s len 1 - * :> h
  h floor-int :> j
  s j h j - _between ;

: quantile ( xs:list p:any -- any )
  "The quantile of order p, 0 to 1, by method 7 of Hyndman and Fan (linear interpolation at (n - 1) p between the sorted values; R's default). Exact for exact arguments. E_RANGE for p outside 0 to 1 or no values." doc
  "Statistics" category
  xs 1 _need
  p 0 < p 1 > or [ "a quantile needs an order from 0 to 1" fail-range ] when
  xs sorted p _quantile-sorted ;

: median ( xs:list -- any )
  "The middle value of the sorted numbers, or the mean of the two middle ones." doc
  "Statistics" category
  xs half quantile ;

\ { value count } of each run of equal values in a sorted list.
: _runs ( s:list -- list )
  s len :> n
  0 n range [ :> i i 0 = [ true ] [ s i nth s i 1 - nth <> ] if ] filter :> starts
  starts [ :> k :> at
    k 1 + starts len < [ starts k 1 + nth ] [ n ] if :> next
    { s at nth next at - }
  ] mapi ;

: frequencies ( xs:list -- list )
  "{ value count } for each distinct value, in ascending order. Needs one value (E_RANGE)." doc
  "Statistics" category
  xs 1 _need
  xs sorted _runs ;

: modes ( xs:list -- list )
  "Every value that occurs most often, in ascending order (all of them when each occurs once). Needs one value." doc
  "Statistics" category
  xs frequencies :> f
  f 0 [ 1 nth max ] reduce :> top
  f [ 1 nth top = ] filter [ 0 nth ] map ;

\ The sum of the products of the deviations, with the second-order correction that keeps num data accurate (it is 0 for
\ exact data).
: _co ( xs:list ys:list -- any )
  xs mean :> mx
  ys mean :> my
  xs [ mx - ] map :> dx
  ys [ my - ] map :> dy
  dx dy zip [ :> p p 0 nth p 1 nth * ] map total
  dx total dy total * xs len statdata:ratio - ;

: _paired ( xs:list ys:list -- )
  xs len ys len <> [ "x and y must have the same number of values" fail-range ] when ;

: _divisor ( n:int kind:str -- int )
  kind "sample" = [ n 2 < [ "at least 2 values are needed" fail-range ] when n 1 - ] [ n ] if ;

: variance ( xs:list kind:str -- any )
  "The variance: kind population divides the sum of squared deviations by n, sample by n - 1 (two values at least)." doc
  "Statistics" category
  xs 1 _need
  xs xs _co xs len kind _divisor statdata:ratio ;

: standard-deviation ( xs:list kind:str -- any )
  "The square root of the variance; exact when the variance is the square of a fraction, else as the option \"Exact or approximate\" (math.mode) is set." doc
  "Statistics" category
  xs kind variance "the standard deviation" root ;

: covariance ( xs:list ys:list kind:str -- any )
  "The covariance of paired values: population divides by n, sample by n - 1." doc
  "Statistics" category
  xs ys _paired
  xs 1 _need
  xs ys _co xs len kind _divisor statdata:ratio ;

: _r-squared ( sxx:any syy:any sxy:any -- any )
  sxy sxy * sxx syy * statdata:ratio ;

: _r ( r2:any sxy:any -- any )
  r2 "the correlation coefficient" root sxy 0 < [ neg ] when ;

: correlation ( xs:list ys:list -- any )
  "Pearson's correlation coefficient. It is exact when its square is the square of a fraction, else as the option \"Exact or approximate\" (math.mode) is set. E_RANGE for fewer than two pairs or a constant variable." doc
  "Statistics" category
  xs ys _paired
  xs 2 _need
  xs xs _co :> sxx
  ys ys _co :> syy
  xs ys _co :> sxy
  sxx 0 = syy 0 = or [ "the correlation is undefined when x or y is constant" fail-range ] when
  sxx syy sxy _r-squared sxy _r ;

: _fit-line ( xs:list ys:list sxx:any -- list )
  xs ys _co :> sxy
  ys ys _co :> syy
  sxy sxx statdata:ratio :> slope
  ys mean slope xs mean * - :> intercept
  { slope intercept syy 0 = [ "undefined" ] [ sxx syy sxy _r-squared ] if } ;

: regression ( xs:list ys:list -- list )
  "The least-squares line y = intercept + slope x, as { slope intercept r-squared }, exact for exact values. r-squared is the string undefined when y is constant. Two pairs at least and x not constant (E_RANGE)." doc
  "Statistics" category
  xs ys _paired
  xs 2 _need
  xs xs _co :> sxx
  sxx 0 = [ "a line needs at least two different x values" fail-range ] when
  xs ys sxx _fit-line ;

: residuals ( xs:list ys:list -- list )
  "y minus the value of the least-squares line, for each pair in order." doc
  "Statistics" category
  xs ys regression :> fit
  fit 0 nth :> slope
  fit 1 nth :> intercept
  xs ys zip [ :> p p 1 nth slope p 0 nth * intercept + - ] map ;

: _dot ( a:list b:list -- any )
  a b zip [ :> p p 0 nth p 1 nth * ] map total ;

: products ( xs:list ys:list -- any )
  "The sum of the products of two lists of the same length." doc
  "Statistics" category
  xs ys _dot ;

\ Solve the normal equations (A'A) c = A'y for the columns of A.
: _normal-solve ( cols:list ys:list -- list )
  cols [ :> a cols [ a _dot ] map ] map matrix:from-list
  cols [ ys _dot ] map matrix:from-list
  matrix:solve matrix:to-list ;

: _next-power ( cols:list xs:list -- list )
  cols cols len 1 - nth xs zip [ :> p p 0 nth p 1 nth * ] map :> col
  cols col append ;

: polyfit ( xs:list ys:list degree:int[1..8] -- list )
  "The least-squares polynomial of the given degree, as { c0 c1 ... } with y = c0 + c1 x + ... Exact for exact values. It needs more distinct x values than the degree (E_RANGE)." doc
  "Statistics" category
  xs ys _paired
  xs degree 1 + _need
  { xs [ drop 1 ] map }
  0 degree range [ drop xs _next-power ] each
  ys _normal-solve ;

: _column ( rows:list j:int -- list )
  rows [ j nth ] map ;

: _check-width ( row:list width:int -- list )
  row len width <> [ "every line must have the same number of values" fail-coerce ] when
  row ;

: multiple-regression ( rows:list -- list )
  "Least squares of y on one to eight explanatory variables: each row is x1 ... xk y; the result is { c0 c1 ... ck } with y = c0 + c1 x1 + ... Exact for exact values." doc
  "Statistics" category
  rows 1 _need
  rows 0 nth len :> width
  width 2 < width 9 > or [ "a line needs 1 to 8 x values and then y" fail-coerce ] when
  rows [ width _check-width ] map :> r
  r len width < [ "at least as many lines as coefficients are needed" fail-range ] when
  { r [ drop 1 ] map }
  0 width 1 - range [ :> j r j _column append ] each
  r width 1 - _column _normal-solve ;
