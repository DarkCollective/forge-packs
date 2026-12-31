\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ statistics: the public text ops of the pack. Numbers are read exactly from text (integers, fractions n/d and decimals,
\ separated by commas, spaces or line breaks) and results are written as integers, fractions or, where there is no exact
\ form and math.mode is approx, decimals. Everything is FL over stat, statdist and statdata.
\
\   count total mean median mode minimum maximum data-range quantile variance standard-deviation frequencies histogram summary sums
\   covariance correlation regression residuals polynomial-fit multiple-regression curve-fit curve-predict
\   normal student-t chi-square f-distribution binomial poisson mean-interval proportion-interval
\   factorial combinations permutations gamma
IN: statistics

USING: statdata ;

\ ---- private: text in, text out ----

: _list ( data:str -- list )
  data statdata:numbers ;

: _xs ( data:str -- list )
  data statdata:pairs 0 nth ;

: _ys ( data:str -- list )
  data statdata:pairs 1 nth ;

: _param ( text:str what:str -- any )
  text what statdata:one ;

: _whole ( text:str what:str -- int )
  text what _param :> x
  x statdata:whole? not [ what " must be a whole number" cat fail-range ] when
  x statdata:floor-int ;

\ ---- reports ----

: _frequency-line ( entry:list n:int -- str )
  entry 0 nth math:show " " cat entry 1 nth int>str cat " " cat
  entry 1 nth n statdata:ratio math:show cat ;

: _line ( label:str value:any -- str )
  label ": " cat value math:show cat ;

: _sample-line ( xs:list -- str )
  xs len 2 < [ "sample variance: undefined (needs 2 values)" ]
  [ "sample variance" xs "sample" stat:variance _line ] if ;

: _summary ( xs:list -- str )
  xs stat:minimum :> lo
  xs stat:maximum :> hi
  { "count" xs len _line
    "sum" xs stat:total _line
    "minimum" lo _line
    "maximum" hi _line
    "range" hi lo - _line
    "mean" xs stat:mean _line
    "median" xs stat:median _line
    "first quartile" xs 1 4 rat:make stat:quantile _line
    "third quartile" xs 3 4 rat:make stat:quantile _line
    "population variance" xs "population" stat:variance _line
    xs _sample-line
  } "\n" join ;

: _fit-report ( fit:list -- str )
  fit 2 nth :> r2
  { "slope" fit 0 nth _line
    "intercept" fit 1 nth _line
    r2 type "str" = [ "r-squared: " r2 cat ] [ "r-squared" r2 _line ] if
  } "\n" join ;

: _coefficients ( cs:list -- str )
  cs [ :> i :> c "c" i int>str cat c _line ] mapi "\n" join ;

: _interval ( bounds:list -- str )
  "lower" bounds 0 nth _line "\n" cat "upper" bounds 1 nth _line cat ;

\ ---- counts in bins of one width ----

\ The power of ten at or below a positive exact number.
: _ten-below ( x:any -- any )
  x math:exponent :> e
  10 e abs pow :> p
  e 0 < [ 1 p rat:make ] [ p ] if ;

\ 1, 2 or 5 times a power of ten: the least that is not below x.
: _nice ( x:any -- any )
  x _ten-below :> u
  { 1 2 5 10 } [ u * ] map [ x >= ] find { 1 2 5 10 } swap nth u * ;

\ Sturges' number of bins for n values, 1 + log2 n rounded up.
: _sturges ( n:int -- int )
  1 [ dup 1 - 2 swap pow n < ] [ 1 + ] while ;

1000 CONSTANT _max-bins

\ { start width bins closed }. closed: the last bin holds its upper end too, as when the bins end at the largest value.
: _bin-plan ( xs:list bins:int from:str width:str -- list )
  xs stat:minimum :> lo
  xs stat:maximum :> hi
  from "" = [ { } ] [ { from "from" _param } ] if :> given
  width "" = [ { } ] [ { width "width" _param } ] if :> wide
  wide len 0 > [ wide first 0 <= [ "width must be above 0" fail-range ] when ] when
  given len 0 > [ given first ] [ lo ] if :> base
  wide len 0 = bins 0 > and :> split
  {
    [ wide len 0 > ] [ wide first ]
    [ hi base <= ] [ 1 ]
    [ split ] [ hi base - bins statdata:ratio ]
    [ hi base - xs len _sturges statdata:ratio _nice ]
  } cond :> w
  {
    [ given len 0 > ] [ base ]
    [ split hi lo = and ] [ lo bins 2 statdata:ratio - ]
    [ split ] [ lo ]
    [ lo w statdata:ratio statdata:floor-int w * ]
  } cond :> start
  bins 0 > [ bins ] [ hi start - w statdata:ratio statdata:floor-int 1 + 1 max ] if :> n
  n _max-bins > [ "that makes more than 1000 bins: give a larger width" fail-range ] when
  { start w n split hi base > and } ;

: _bin-line ( low:any high:any count:int n:int -- str )
  { low math:show high math:show count int>str count n statdata:ratio math:show } " " join ;

: _histogram ( xs:list plan:list -- str )
  plan first :> start
  plan second :> w
  plan 2 nth :> n
  start n w * + :> end
  xs [
    :> x
    x end = plan 3 nth and [ n 1 - ] [ x start - w statdata:ratio statdata:floor-int -1 max n min ] if
  ] map stat:frequencies :> found
  [ :> at found [ first at = ] find :> i i 0 < [ 0 ] [ found i nth second ] if ] :> count-of
  -1 count-of call :> under
  n count-of call :> over-end
  under 0 > [ { "below " start math:show cat ": " cat under int>str cat } ] [ { } ] if
  0 n range [ :> i start i w * + start i 1 + w * + i count-of call xs len _bin-line ] map cat
  over-end 0 > [ { end math:show " or more: " cat over-end int>str cat } ] [ { } ] if cat
  "\n" join ;

\ ---- fitted curves ----

: _decimals ( xs:list -- list ) xs [ math:>num ] map ;

: _different ( xs:list -- int )
  xs statdata:sorted :> s
  s len 0 = [ 0 ] [ 1 1 s len range [ :> i s i nth s i 1 - nth = not ] filter len + ] if ;

\ { chosen others }: the fit of the model, or the best one, and what each other model gave, a fit or a text.
: _fitted ( data:str model:str method:str -- list )
  data _xs :> xs
  data _ys :> ys
  model "best" = [ 3 ] [ 2 ] if :> least
  xs _different least < [
    "at least " least int>str cat " different x values are needed" cat
    least 3 = [ ": every model fits two points" cat ] when fail-range
  ] when
  model "best" = [ statfit:models ] [ { model } ] if
  [ :> m { m m xs _decimals ys _decimals method statfit:attempt } ] map :> tried
  tried [ second type "record" = ] filter [ second ] map :> fits
  fits len 0 = [ model " cannot be fitted: " cat tried first second cat fail-range ] when
  { fits statfit:best tried } ;

: _r2-text ( fit:record -- str )
  fit "r2" get dup type "str" = [ statfit:short ] unless ;

: _tried-line ( t:list -- str )
  t first ": " cat t second type "record" = [ "r-squared " t second _r2-text cat ] [ t second ] if cat ;

\ A value on the curve, with a note where it lies outside the data.
: _predicted ( fit:record find:str lo:num hi:num at:num -- str )
  find "y" = [ at ] [ fit at statfit:inverse ] if :> x
  find "y" = fit "model" get { "logarithmic" "power" } swap contains? and x 0.0 <= and [
    "the fitted curve needs x above 0" fail-range
  ] when
  find "y" = [ "x = " at statfit:short cat ": y = " cat fit at statfit:value statfit:short cat ]
  [ "y = " at statfit:short cat ": x = " cat x statfit:short cat ] if
  x lo < x hi > or [ " (outside the data)" cat ] when ;

\ ---- ops ----

: count ( data:str -- str )
  "How many numbers the input holds (0 for empty input). The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. Text that is not a number is E_COERCE." doc
  "Statistics" category
  data _list len math:show ;

META: count
  use-when "You want to know how many numbers a list holds." ;
  expects "Numbers separated by commas, spaces or line breaks" ;
;

: total ( data:str -- str )
  "The exact sum of the numbers, as a fraction where needed (0 for empty input): 1/3 and 1/6 give 1/2. Unlike arith:sum it keeps fractions. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. Text that is not a number is E_COERCE." doc
  "Statistics" category
  data _list stat:total math:show ;

META: total
  use-when "You want the exact sum of numbers that include fractions." ;
  expects "Numbers separated by commas, spaces or line breaks" ;
;

: mean ( data:str -- str )
  "The arithmetic mean, exactly: 1 2 4 give 7/3. Unlike arith:mean, which rounds to 20 decimal places, the result is a fraction. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. No numbers is E_RANGE. Text that is not a number is E_COERCE." doc
  "Statistics" category
  data _list stat:mean math:show ;

META: mean
  use-when "You want the exact average of a list of numbers, as a fraction rather than a rounded decimal." ;
  expects "Numbers separated by commas, spaces or line breaks" ;
;

: median ( data:str -- str )
  "The median, exactly: the middle value of the sorted numbers, or the mean of the two middle ones. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. No numbers is E_RANGE. Text that is not a number is E_COERCE." doc
  "Statistics" category
  data _list stat:median math:show ;

META: median
  use-when "You want the exact middle value of a list, including fractions." ;
  expects "Numbers separated by commas, spaces or line breaks" ;
;

: minimum ( data:str -- str )
  "The smallest number. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. No numbers is E_RANGE. Text that is not a number is E_COERCE." doc
  "Statistics" category
  data _list stat:minimum math:show ;

META: minimum
  use-when "You want the smallest value in a list of numbers." ;
  expects "Numbers separated by commas, spaces or line breaks" ;
;

: maximum ( data:str -- str )
  "The largest number. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. No numbers is E_RANGE. Text that is not a number is E_COERCE." doc
  "Statistics" category
  data _list stat:maximum math:show ;

META: maximum
  use-when "You want the largest value in a list of numbers." ;
  expects "Numbers separated by commas, spaces or line breaks" ;
;

: data-range ( data:str -- str )
  "The range, the largest number minus the smallest, exactly. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. No numbers is E_RANGE." doc
  "Statistics" category
  data _list :> xs
  xs stat:maximum xs stat:minimum - math:show ;

META: data-range
  use-when "You want how far the largest value of a list is from the smallest." ;
;

: mode ( data:str -- str )
  "The most frequent value or values, one per line in ascending order. When every value occurs once, all of them are modes. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. No numbers is E_RANGE." doc
  "Statistics" category
  data _list stat:modes statdata:show-lines ;

META: mode
  use-when "You want the value that occurs most often in a list." ;
;

: quantile ( data:str p:str="1/2" -- str )
  "The quantile of order p (0 to 1) by method 7 of Hyndman and Fan (1996): with the values sorted and counted from 0, the value at position (n - 1) p, interpolated linearly between neighbours; the default of R and of spreadsheets' PERCENTILE.INC. Exact: the quartile of 1 2 3 4 at 1/4 is 7/4. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. p outside 0 to 1 or no numbers is E_RANGE." doc
  "Statistics" category
  data _list p "p" _param stat:quantile math:show ;

META: quantile
  use-when "You want a percentile or quartile of a list, for example p = 1/4 for the first quartile." ;
  param p "The order of the quantile, 0 to 1, such as 1/4 or 0.9." ;
;

: variance ( data:str kind:choice{sample|population}=sample -- str )
  "The variance, exactly: kind sample (the default) divides the sum of squared deviations by n - 1 and needs two values, population divides by n. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. Too few values is E_RANGE." doc
  "Statistics" category
  data _list kind stat:variance math:show ;

META: variance
  use-when "You want the exact variance of a list of numbers, as a sample or a population." ;
  param kind "sample divides by n - 1, population by n." ;
;

: standard-deviation ( data:str kind:choice{sample|population}=sample -- str )
  "The standard deviation, the square root of the variance (kind sample divides by n - 1, population by n). It is exact when the variance is the square of a fraction; otherwise it is E_RANGE in exact mode and a decimal when the option \"Exact or approximate\" (math.mode) is set to approx. arith:standard-deviation instead rounds to 20 places, and its default is population where this one is sample. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. Too few values is E_RANGE." doc
  "Statistics" category
  data _list kind stat:standard-deviation math:show ;

META: standard-deviation
  use-when "You want the spread of a list as a standard deviation (set the option \"Exact or approximate\" (math.mode) to approx for irrational results)." ;
  param kind "sample divides by n - 1, population by n." ;
;

: frequencies ( data:str -- str )
  "A frequency table: one line per distinct value in ascending order, with the value, how often it occurs and the fraction of the total, separated by spaces. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. No numbers is E_RANGE." doc
  "Statistics" category
  data _list :> xs
  xs stat:frequencies [ xs len _frequency-line ] map "\n" join ;

META: frequencies
  use-when "You want how often each value occurs in a list, with each share of the total." ;
;

: histogram ( data:str bins:int[0..1000]=0 from:str="" width:str="" -- str )
  "Counts in bins of one width: one line for each bin, with its lower end, its upper end, how many values it holds and their share of the total, separated by spaces. A value on the border of two bins is in the upper one. With no settings the bins have a round width (1, 2 or 5 times a power of ten) and there are about 1 + log2 n of them for n values. bins alone cuts the range from the smallest to the largest value into that many, and the last one holds the largest value too. from is the lower end of the first bin and width the width of each; values outside the bins are counted on lines of their own, below and or more. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. No numbers, or more than 1000 bins, is E_RANGE." doc
  "Statistics" category
  data _list :> xs
  xs len 0 = [ "the list holds no numbers" fail-range ] when
  xs xs bins from width _bin-plan _histogram ;

META: histogram
  use-when "You have measurements that seldom repeat exactly and want to see how they spread, as counts in ranges such as 0 to 10 and 10 to 20." ;
  param bins "How many bins. 0 chooses, or takes as many as the width needs." ;
  param from "The lower end of the first bin, such as 0. Empty takes the smallest value, or a round number at or below it." ;
  param width "The width of each bin, such as 10 or 1/2. Empty works it out." ;
  see-also frequencies summary ;
  alias bins ;
;

: summary ( data:str -- str )
  "A report of count, sum, minimum, maximum, range, mean, median, first and third quartile (method 7 of Hyndman and Fan) and the population and sample variance, all exact. The standard deviation is left to standard-deviation, because it usually has no exact form. The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. No numbers is E_RANGE." doc
  "Statistics" category
  data _list _summary ;

META: summary
  use-when "You want an overview of a list of numbers: centre, spread and extremes in one report." ;
;

\ The sum of the products of two lists of the same length.
: _products ( xs:list ys:list -- any )
  xs ys zip [ :> p p 0 nth p 1 nth * ] map stat:total ;

: sums ( data:str columns:choice{one|two}=one -- str )
  "The sums that formulas by hand start from, exactly: how many numbers there are, their sum and the sum of their squares. columns set to two reads one x y pair on each line and gives both sums, both sums of squares and the sum of the products. The numbers are integers, fractions such as 3/4 or decimals, separated by commas or spaces, for one column also by line breaks. Text that is not a number, or with two columns a line that does not hold two, is E_COERCE. Empty input gives 0 for each." doc
  "Statistics" category
  columns "one" = [
    data _list :> xs
    { "count" xs len _line "sum x" xs stat:total _line "sum x^2" xs xs _products _line } "\n" join exit
  ] when
  data _xs :> xs
  data _ys :> ys
  { "count" xs len _line
    "sum x" xs stat:total _line
    "sum y" ys stat:total _line
    "sum x^2" xs xs _products _line
    "sum y^2" ys ys _products _line
    "sum x*y" xs ys _products _line
  } "\n" join ;

META: sums
  use-when "You want the sums of squares and of products of data, to work out or check a variance or a line by hand." ;
  param columns "one for a list of numbers, two for an x y pair on each line." ;
  expects "Numbers such as 1, 2, 3, or an x y pair on each line" ;
  see-also summary regression ;
;

: covariance ( data:str kind:choice{sample|population}=sample -- str )
  "The covariance of paired values, exactly: kind sample divides by n - 1, population by n. The input holds one x y pair on each line, the numbers separated by commas or spaces. A line that does not hold two numbers is E_COERCE. Too few pairs is E_RANGE." doc
  "Statistics" category
  data _xs data _ys kind stat:covariance math:show ;

META: covariance
  use-when "You have paired measurements and want their covariance." ;
  param kind "sample divides by n - 1, population by n." ;
;

: correlation ( data:str -- str )
  "Pearson's correlation coefficient r. It is exact when r squared is the square of a fraction (points on a line give 1 or -1); otherwise it is E_RANGE in exact mode and a decimal when the option \"Exact or approximate\" (math.mode) is set to approx. The input holds one x y pair on each line, the numbers separated by commas or spaces. A line that does not hold two numbers is E_COERCE. Fewer than two pairs or a constant variable is E_RANGE." doc
  "Statistics" category
  data _xs data _ys stat:correlation math:show ;

META: correlation
  use-when "You have paired measurements and want to know how closely they follow a straight line." ;
;

: regression ( data:str -- str )
  "The least-squares straight line y = intercept + slope x, as three lines: slope, intercept and r-squared, all exact fractions (r-squared is undefined when y is constant). The input holds one x y pair on each line, the numbers separated by commas or spaces. A line that does not hold two numbers is E_COERCE. Fewer than two pairs or equal x values is E_RANGE." doc
  "Statistics" category
  data _xs data _ys stat:regression _fit-report ;

META: regression
  use-when "You have x y pairs and want the best-fitting straight line with its r-squared." ;
;

: residuals ( data:str -- str )
  "The residuals of the least-squares line, y minus the fitted value, one per pair in the order given, exactly. The input holds one x y pair on each line, the numbers separated by commas or spaces. A line that does not hold two numbers is E_COERCE. Fewer than two pairs or equal x values is E_RANGE." doc
  "Statistics" category
  data _xs data _ys stat:residuals statdata:show-lines ;

META: residuals
  use-when "You want how far each point lies from the fitted straight line." ;
;

: polynomial-fit ( data:str degree:str="2" -- str )
  "The least-squares polynomial of degree 1 to 8, as one line per coefficient c0, c1 and so on, lowest power first, exact for exact data (solved through the normal equations). The input holds one x y pair on each line, the numbers separated by commas or spaces. A line that does not hold two numbers is E_COERCE. Too few different x values is E_RANGE." doc
  "Statistics" category
  data _xs data _ys degree "the degree" _whole stat:polyfit _coefficients ;

META: polynomial-fit
  use-when "You have x y pairs and want the best-fitting parabola or higher polynomial." ;
  param degree "The degree of the polynomial, 1 to 8." ;
;

: curve-fit ( data:str model:choice{best|linear|logarithmic|exponential|power}=best method:choice{direct|logs}=direct -- str )
  "The curve of a kind that comes closest to x y pairs, in decimals to 10 digits: linear y = a+b*x, logarithmic y = a+b*ln(x), exponential y = a*b^x or power y = a*x^b. The lines are the model, its equation and r-squared, 1 less the squares of the gaps in y over those about the mean of y. best tries all four and takes the greatest r-squared, then lists what each gave; all have two parameters, so the comparison is fair, but it says only which comes closest to these points. The method direct makes the squares of the gaps in y least; logs fits a straight line to ln(y) for the exponential and power models, as pocket calculators and spreadsheets do, which gives small values more weight and needs every y above 0. The logarithmic and power models need every x above 0. The input holds one x y pair on each line, the numbers separated by commas or spaces. A line that does not hold two numbers is E_COERCE. Fewer than two different x values, or three for best, is E_RANGE, as is a model that cannot be fitted." doc
  "Statistics" category
  data model method _fitted :> f
  f first :> fit
  { "model: " fit "model" get cat fit statfit:equation "r-squared: " fit _r2-text cat }
  model "best" = [ f second [ _tried-line ] map { "" "compared" } swap cat cat ] when
  "\n" join ;

META: curve-fit
  use-when "You have x y pairs that may follow a curve, such as growth or decay, and want its formula and how well it fits." ;
  param model "The kind of curve, or best to try them all." ;
  param method "direct for the gaps in y; logs to match a pocket calculator or spreadsheet." ;
  expects "One x y pair on each line" ;
  see-also curve-predict regression polynomial-fit ;
;

: curve-predict ( data:str at:str="1" find:choice{y|x}=y model:choice{best|linear|logarithmic|exponential|power}=best method:choice{direct|logs}=direct -- str )
  "Values on the curve that curve-fit gives for x y pairs: y at each x given, or, with find x, the x at which the curve has each y given. The first line is the equation; then one line for each number, marked where its x lies outside the data, since a curve that fits there need not go on so. The numbers are separated by commas, spaces or line breaks. A y that the curve never reaches is E_RANGE, as is an x that is not above 0 for the logarithmic and power models. The models, the methods and the input are those of curve-fit." doc
  "Statistics" category
  at _list _decimals :> ats
  ats len 0 = [ "give at least one number to predict at" fail-range ] when
  data model method _fitted first :> fit
  data _xs _decimals :> xs
  xs xs first [ min ] reduce :> lo
  xs xs first [ max ] reduce :> hi
  { fit statfit:equation } ats [ :> v fit find lo hi v _predicted ] map cat "\n" join ;

META: curve-predict
  use-when "You have x y pairs and want to estimate y at another x, or the x that gives a certain y." ;
  param at "The x values, or with find x the y values, to predict at." ;
  param find "Which of the two to find." ;
  param model "The kind of curve, or best to try them all." ;
  param method "direct for the gaps in y; logs to match a pocket calculator or spreadsheet." ;
  expects "One x y pair on each line" ;
  see-also curve-fit ;
;

: multiple-regression ( data:str -- str )
  "Least squares of y on one to eight explanatory variables: each line holds x1 to xk and then y. One line per coefficient, the intercept c0 first, exact for exact data. Lines of unequal width are E_COERCE; collinear variables or too few lines are E_RANGE." doc
  "Statistics" category
  data statdata:rows stat:multiple-regression _coefficients ;

META: multiple-regression
  use-when "You want to fit y from several variables at once by least squares." ;
;

: normal ( x:str what:choice{cdf|sf|pdf|quantile}=cdf mean:str="0" sd:str="1" -- str )
  "The normal distribution with the given mean and standard deviation. what is cdf (probability of at most x), sf (probability above x, accurate far into the tail), pdf (the density) or quantile (x is then a probability above 0 and below 1). It needs the option \"Exact or approximate\" (math.mode) set to approx unless the result has an exact form (the cdf and sf at the mean are 1/2, the quantile of 1/2 is the mean). Measured relative error for the argument as rounded to a float (for results of 1e-307 and above): cdf, sf and pdf under 1e-14 (z from -37.5 to 37.5), quantile under 1e-12 (p from 1e-300). A standard deviation that is not positive, or a probability outside 0 to 1, is E_RANGE." doc
  "Statistics" category
  x "the input" _param :> v
  mean "the mean" _param :> m
  sd "the standard deviation" _param :> s
  what {
    "pdf" [ v m s statdist:normal-pdf ]
    "cdf" [ v m s statdist:normal-cdf ]
    "sf" [ v m s statdist:normal-sf ]
    [ v m s statdist:normal-quantile ]
  } case math:show ;

META: normal
  use-when "You want a normal probability, density or critical value (set the option \"Exact or approximate\" (math.mode) to approx)." ;
  param what "cdf, sf, pdf or quantile." ;
  param mean "The mean of the distribution." ;
  param sd "The standard deviation, above 0." ;
;

: student-t ( x:str what:choice{cdf|sf|pdf|quantile}=cdf df:str="1" -- str )
  "Student's t distribution with df degrees of freedom (1/10 to 1000000, not only whole). what is cdf, sf (the upper tail), pdf or quantile (x is then a probability above 0 and below 1). It needs the option \"Exact or approximate\" (math.mode) set to approx unless the result has an exact form (the cdf and sf at 0 are 1/2). Measured relative error for the arguments as rounded to floats: tails under 5e-13 up to 100 degrees of freedom and under 5e-11 up to 1000000, pdf under 1e-13, quantile under 1e-13 up to 100 degrees of freedom and under 4e-11 up to 1000000. A quantile beyond the largest float is E_RANGE, as are bad df or probability." doc
  "Statistics" category
  x "the input" _param :> v
  df "the degrees of freedom" _param :> n
  what {
    "pdf" [ v n statdist:t-pdf ]
    "cdf" [ v n statdist:t-cdf ]
    "sf" [ v n statdist:t-sf ]
    [ v n statdist:t-quantile ]
  } case math:show ;

META: student-t
  use-when "You want a t probability or critical value (set the option \"Exact or approximate\" (math.mode) to approx)." ;
  param what "cdf, sf, pdf or quantile." ;
  param df "Degrees of freedom." ;
;

: chi-square ( x:str what:choice{cdf|sf|pdf|quantile}=cdf df:str="1" -- str )
  "The chi-square distribution with df degrees of freedom (1/10 to 1000000). what is cdf, sf (the upper tail), pdf or quantile (x is then a probability from 0 to below 1). It needs the option \"Exact or approximate\" (math.mode) set to approx unless the result has an exact form (0 at x of 0 or less). Measured relative error for the arguments as rounded to floats: tails under 2e-13 up to 100 degrees of freedom and under 1e-12 up to 1000000, pdf under 1e-12, quantile under 5e-13 (tested up to 1000). A quantile under the smallest float is 0. Bad df or probability, or the density at 0 below 2 degrees of freedom, is E_RANGE." doc
  "Statistics" category
  x "the input" _param :> v
  df "the degrees of freedom" _param :> n
  what {
    "pdf" [ v n statdist:chi-square-pdf ]
    "cdf" [ v n statdist:chi-square-cdf ]
    "sf" [ v n statdist:chi-square-sf ]
    [ v n statdist:chi-square-quantile ]
  } case math:show ;

META: chi-square
  use-when "You want a chi-square probability or critical value, for example for a goodness-of-fit test (approx mode)." ;
  param what "cdf, sf, pdf or quantile." ;
  param df "Degrees of freedom." ;
;

: f-distribution ( x:str what:choice{cdf|sf|pdf|quantile}=cdf df1:str="1" df2:str="1" -- str )
  "The F distribution (Fisher and Snedecor) of a ratio of two variances, with df1 degrees of freedom above the line and df2 below it (each 1/10 to 1000000). what is cdf, sf (the upper tail, the p-value of an F test), pdf or quantile (x is then a probability from 0 to below 1). It needs the option \"Exact or approximate\" (math.mode) set to approx unless the result has an exact form (0 at x of 0 or less). Measured relative error for the arguments as rounded to floats: tails, pdf and quantile under 2e-13 up to 100 degrees of freedom and under 1e-10 up to 1000000. A quantile under the smallest float is 0. Bad df or probability, or the density at 0 with df1 below 2, is E_RANGE." doc
  "Statistics" category
  x "the input" _param :> v
  df1 "the degrees of freedom df1" _param :> m
  df2 "the degrees of freedom df2" _param :> n
  what {
    "pdf" [ v m n statdist:f-pdf ]
    "cdf" [ v m n statdist:f-cdf ]
    "sf" [ v m n statdist:f-sf ]
    [ v m n statdist:f-quantile ]
  } case math:show ;

META: f-distribution
  use-when "You want the p-value or critical value of an F test, such as an analysis of variance (ANOVA) or two variances compared (approx mode)." ;
  param what "cdf, sf, pdf or quantile." ;
  param df1 "Degrees of freedom of the variance above the line." ;
  param df2 "Degrees of freedom of the variance below the line." ;
  expects "One number: the F ratio, or a probability for quantile" ;
;

: binomial ( k:str what:choice{pmf|cdf|sf|quantile}=pmf n:str="10" p:str="1/2" -- str )
  "The binomial distribution of the number of successes in n trials (0 to 1000000) of probability p. what is pmf (exactly k), cdf (at most k), sf (more than k) or quantile (k is then a probability from 0 to 1, and the answer the least count reaching it). For a fraction p and n of at most 1000 every answer is an exact fraction, in either mode; above 1000 it needs the option \"Exact or approximate\" (math.mode) set to approx and is a decimal (measured relative error under 2e-10 up to 1000000 trials, for the smaller of p and 1 - p as rounded to a float). Bad n or p is E_RANGE." doc
  "Statistics" category
  k "the input" _param :> v
  n "the number of trials" _whole :> m
  p "the probability" _param :> q
  what {
    "pmf" [ v m q statdist:binomial-pmf ]
    "cdf" [ v m q statdist:binomial-cdf ]
    "sf" [ v m q statdist:binomial-sf ]
    [ v m q statdist:binomial-quantile ]
  } case math:show ;

META: binomial
  use-when "You want the exact probability of k successes in n trials, such as coin tosses or pass rates." ;
  param what "pmf, cdf, sf or quantile." ;
  param n "The number of trials." ;
  param p "The probability of success, such as 1/6." ;
;

: poisson ( k:str what:choice{pmf|cdf|sf|quantile}=pmf mean:str="1" -- str )
  "The Poisson distribution of a count of events with the given mean (0 to 1000000). what is pmf (exactly k), cdf (at most k), sf (more than k) or quantile (k is then a probability below 1). There is no exact form, so it needs the option \"Exact or approximate\" (math.mode) set to approx (except for the mean 0 and values outside the support). Measured relative error under 5e-13 (mean up to 1000000), for the mean as rounded to a float. A negative mean is E_RANGE." doc
  "Statistics" category
  k "the input" _param :> v
  mean "the mean" _param :> m
  what {
    "pmf" [ v m statdist:poisson-pmf ]
    "cdf" [ v m statdist:poisson-cdf ]
    "sf" [ v m statdist:poisson-sf ]
    [ v m statdist:poisson-quantile ]
  } case math:show ;

META: poisson
  use-when "You want the probability of a count of rare events with a known mean rate (approx mode)." ;
  param what "pmf, cdf, sf or quantile." ;
  param mean "The mean number of events." ;
;

: mean-interval ( data:str method:choice{t|z}=t level:str="0.95" sigma:str="1" -- str )
  "A confidence interval for the mean, as the lines lower and upper (measured relative error under 1e-13, for the values as rounded to floats). method t (the default) uses the sample standard deviation and Student's t with n - 1 degrees of freedom and needs two values; z uses the known population standard deviation sigma and the normal distribution. level is the confidence, above 0 and below 1. It needs the option \"Exact or approximate\" (math.mode) set to approx (values with no spread give the mean twice for t). The input is a list of numbers (integers, fractions such as 3/4 or decimals) separated by commas, spaces or line breaks, read exactly. Too few values, or a bad level or sigma, is E_RANGE." doc
  "Statistics" category
  data _list :> xs
  level "the confidence level" _param :> c
  method "z" = [ xs c sigma "sigma" _param statdist:mean-interval-z ] [ xs c statdist:mean-interval-t ] if _interval ;

META: mean-interval
  use-when "You want a confidence interval for the average of your measurements (approx mode)." ;
  param method "t: sigma unknown; z: sigma known." ;
  param level "The confidence level, such as 0.95." ;
  param sigma "The known standard deviation, used by z only." ;
;

: proportion-interval ( successes:str trials:str="100" method:choice{wilson|clopper-pearson}=wilson level:str="0.95" -- str )
  "A confidence interval for a proportion, from the number of successes (the input) in the number of trials, as the lines lower and upper. method wilson (the default) is the score interval of Wilson (1927) without continuity correction; clopper-pearson is the exact binomial interval of Clopper and Pearson (1934), found as beta quantiles. Measured relative error of the bounds, for the level as rounded to a float: under 1e-13 up to 1000 trials, 1e-12 up to 100000 and 5e-11 up to 1000000. It needs the option \"Exact or approximate\" (math.mode) set to approx. Bad counts or level are E_RANGE." doc
  "Statistics" category
  successes "the number of successes" _whole :> k
  trials "the number of trials" _whole :> n
  level "the confidence level" _param :> c
  k n c method statdist:proportion-interval _interval ;

META: proportion-interval
  use-when "You observed k successes in n trials and want a confidence interval for the true rate (approx mode)." ;
  param trials "The number of trials." ;
  param method "wilson or clopper-pearson." ;
  param level "The confidence level, such as 0.95." ;
;

\ ---- counting ----

: factorial ( n:str -- str )
  "n!, the product of the whole numbers from 1 to n: 5 gives 120, and 0 gives 1. It is the number of orders that n things can be put in. Exact for a whole n up to 5000. For any other number it is gamma(n + 1), a decimal, which needs the option \"Exact or approximate\" (math.mode) set to approx; that ends at 170.6, where the result is beyond the largest float. A negative whole number is E_RANGE." doc
  "Statistics" category
  n "the input" _param statcount:factorial math:show ;

META: factorial
  use-when "You want n!, the number of orders of n things." ;
  expects "One number, such as 5" ;
  see-also permutations combinations gamma ;
;

: combinations ( n:str chosen:int=2 repeats:bool=false -- str )
  "The number of ways to choose some of n things when the order does not matter: 5 cards of 52 is 2598960. With repeats each thing can be chosen as often as wanted. Always exact. n is 0 to 1000000000000, and the smaller of chosen and n - chosen at most 5000; more is E_RANGE. Choosing more than there are, without repeats, is 0." doc
  "Statistics" category
  n "the number of things" _whole chosen repeats statcount:combinations int>str ;

META: combinations
  use-when "You want to count hands of cards, lottery tickets, teams or pairs, where the order does not matter." ;
  param chosen "How many are chosen." ;
  param repeats "Each thing can be chosen more than once." ;
  expects "One number, how many things there are, such as 52" ;
  see-also permutations factorial binomial ;
  alias ncr choose ;
;

: permutations ( n:str chosen:int=2 repeats:bool=false -- str )
  "The number of ways to put some of n things in a row, where the order matters: the first 3 places of 8 runners can fall 336 ways. With repeats each thing can be used as often as wanted: 4 digits of 10 make 10000 codes. Always exact. n is 0 to 1000000000000 and chosen at most 5000; more is E_RANGE. Choosing more than there are, without repeats, is 0." doc
  "Statistics" category
  n "the number of things" _whole chosen repeats statcount:permutations int>str ;

META: permutations
  use-when "You want to count finishing orders, seatings, codes or passwords, where the order matters." ;
  param chosen "How many places are filled." ;
  param repeats "Each thing can be used more than once." ;
  expects "One number, how many things there are, such as 8" ;
  see-also combinations factorial ;
  alias npr ;
;

: gamma ( x:str what:choice{value|log}=value -- str )
  "The gamma function, which fills in the factorial between the whole numbers: gamma(x) is (x - 1)! for a whole x, so 5 gives 24. That is exact up to 5001. Any other x gives a decimal and needs the option \"Exact or approximate\" (math.mode) set to approx. what set to log gives the natural logarithm of the size of gamma(x), for numbers whose gamma is beyond the largest float (from 171.63 up). Measured relative error under 2e-13; for log it is under 1e-12 of the larger of 1 and the result. Zero and the negative whole numbers, where gamma has no value, are E_RANGE." doc
  "Statistics" category
  x "the input" _param
  what "log" = [ statcount:ln-gamma ] [ statcount:gamma ] if math:show ;

META: gamma
  use-when "You want a factorial between whole numbers, or the logarithm of a very large factorial." ;
  param what "value, or log for the natural logarithm of its size." ;
  expects "One number, such as 1/2" ;
  see-also factorial ;
;
