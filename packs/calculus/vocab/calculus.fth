\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ calculus: derivatives, Taylor polynomials, sums, antiderivatives and definite integrals over the expressions of the
\ symbolic pack (MATH.md sections 7 and 8, SYMBOLIC.md S.4 and S.5 for behaviour). FL only. The rules are data: the
\ library `calculus:lib` with the sections d (derivative rules) and int (antiderivative table). A variable is independent
\ of every other variable, so d y/d x is 0. Identities that hold for real arguments only are stated where they are used.
\
\ Public text ops (str in, str out):
\   calculus:derivative        ( x:str var order -- str )
\   calculus:taylor            ( x:str var point order -- str )            point: ext{sym}
\   calculus:summation         ( x:str var from to -- str )               from, to: ext{sym}
\   calculus:antiderivative    ( x:str var -- str )
\   calculus:definite-integral ( x:str var from to -- str )               from, to: ext{sym}
\   calculus:numeric-integral  ( x:str var from to -- str )       from, to: ext{sym}; value, then error estimate
\ Words on expressions (public, marked helper, so not ops): lib, deriv, deriv-with, taylor-of, sum-of, integrate,
\ integrate-with, integrate-def, integrate-num.
IN: calculus

\ ---- the rule library ----

MEMO: lib ( -- ext{symlib} )
  "The rule library of the calculus pack: section d, the derivative rules on d(f, x), and section int, the antiderivative table on int(f, x). A right side lin(F, u) of the int section says that F is an antiderivative with respect to u, which gives the antiderivative with respect to x only when du/dx is a non-zero constant: divide F by it. Merge it with symlib:base to combine it with other libraries." doc
  "Calculus" category
  "
[d]
d(?c, ?x) -> 0 if free(?c, ?x)                     # derivative of a constant; [DLMF 1.4(iii)]
d(?x, ?x) -> 1                                     # dx/dx = 1; [DLMF 1.4(iii)]
d(?a + ?b, ?x) -> d(?a, ?x) + d(?b, ?x)            # linearity (sum); [DLMF 1.4(iii), A&S 3.3]
d(?a * ?b^-1, ?x) -> (d(?a, ?x)*?b - ?a*d(?b, ?x))/?b^2    # quotient rule; [DLMF 1.4(iii), A&S 3.3]
d(?a * ?b, ?x) -> d(?a, ?x)*?b + ?a*d(?b, ?x)      # product rule, and with d c = 0 the constant multiple; [A&S 3.3]
d(?u^?n, ?x) -> ?n*?u^(?n - 1)*d(?u, ?x) if free(?n, ?x)    # power rule with the chain rule; [DLMF 4.7]
d(?a^?u, ?x) -> ?a^?u*ln(?a)*d(?u, ?x) if free(?a, ?x)      # exponential to a constant base; [DLMF 4.7]
d(?u^?v, ?x) -> ?u^?v*(d(?v, ?x)*ln(?u) + ?v*d(?u, ?x)/?u)  # general power u^v = exp(v ln u); [DLMF 4.7]
d(sin(?u), ?x) -> cos(?u)*d(?u, ?x)                # [DLMF 4.20]
d(cos(?u), ?x) -> -sin(?u)*d(?u, ?x)               # [DLMF 4.20]
d(tan(?u), ?x) -> d(?u, ?x)/cos(?u)^2              # [DLMF 4.20]
d(asin(?u), ?x) -> d(?u, ?x)/sqrt(1 - ?u^2)        # principal branch; [DLMF 4.24]
d(acos(?u), ?x) -> -d(?u, ?x)/sqrt(1 - ?u^2)       # principal branch; [DLMF 4.24]
d(atan(?u), ?x) -> d(?u, ?x)/(1 + ?u^2)            # [DLMF 4.24]
d(atan2(?u, ?v), ?x) -> (?v*d(?u, ?x) - ?u*d(?v, ?x))/(?u^2 + ?v^2)    # real arguments; [DLMF 4.24, chain rule]
d(sinh(?u), ?x) -> cosh(?u)*d(?u, ?x)              # [DLMF 4.34]
d(cosh(?u), ?x) -> sinh(?u)*d(?u, ?x)              # [DLMF 4.34]
d(tanh(?u), ?x) -> d(?u, ?x)/cosh(?u)^2            # [DLMF 4.34]
d(exp(?u), ?x) -> exp(?u)*d(?u, ?x)                # [DLMF 4.7]
d(ln(?u), ?x) -> d(?u, ?x)/?u                      # [DLMF 4.7]
d(sqrt(?u), ?x) -> d(?u, ?x)/(2*sqrt(?u))          # [DLMF 4.7]
d(abs(?u), ?x) -> ?u*d(?u, ?x)/abs(?u)             # real arguments only, and u not 0; [A&S 3.3]
d(sec(?u), ?x) -> sec(?u)*tan(?u)*d(?u, ?x)        # [DLMF 4.20]
d(csc(?u), ?x) -> -csc(?u)*cot(?u)*d(?u, ?x)       # [DLMF 4.20]
d(cot(?u), ?x) -> -csc(?u)^2*d(?u, ?x)             # [DLMF 4.20]
d(sech(?u), ?x) -> -sech(?u)*tanh(?u)*d(?u, ?x)    # [DLMF 4.34]
d(csch(?u), ?x) -> -csch(?u)*coth(?u)*d(?u, ?x)    # [DLMF 4.34]
d(coth(?u), ?x) -> -csch(?u)^2*d(?u, ?x)           # [DLMF 4.34]
d(asinh(?u), ?x) -> d(?u, ?x)/sqrt(?u^2 + 1)       # [DLMF 4.38]
d(acosh(?u), ?x) -> d(?u, ?x)/(sqrt(?u - 1)*sqrt(?u + 1))    # principal branch; [DLMF 4.38]
d(atanh(?u), ?x) -> d(?u, ?x)/(1 - ?u^2)           # [DLMF 4.38]
d(log10(?u), ?x) -> d(?u, ?x)/(?u*ln(10))          # [DLMF 4.7]
d(int(?f, ?x), ?x) -> ?f                           # fundamental theorem of calculus; [DLMF 1.4(v)]

[int]
int(sin(?u)^2, ?x) -> lin(?u/2 - sin(2*?u)/4, ?u)        # half angle; [DLMF 4.26, A&S 4.3]
int(cos(?u)^2, ?x) -> lin(?u/2 + sin(2*?u)/4, ?u)        # half angle; [DLMF 4.26, A&S 4.3]
int(tan(?u)^2, ?x) -> lin(tan(?u) - ?u, ?u)              # [A&S 4.3]
int(cos(?u)^-2, ?x) -> lin(tan(?u), ?u)                  # [DLMF 4.26]
int(sin(?u)^-2, ?x) -> lin(-cos(?u)/sin(?u), ?u)         # [DLMF 4.26]
int(cosh(?u)^-2, ?x) -> lin(tanh(?u), ?u)                # [DLMF 4.40]
int(sinh(?u)^-2, ?x) -> lin(-cosh(?u)/sinh(?u), ?u)      # [DLMF 4.40]
int(sinh(?u)^2, ?x) -> lin(sinh(2*?u)/4 - ?u/2, ?u)      # half angle; [DLMF 4.35, 4.40]
int(cosh(?u)^2, ?x) -> lin(sinh(2*?u)/4 + ?u/2, ?u)      # half angle; [DLMF 4.35, 4.40]
int(sin(?u)*cos(?u), ?x) -> lin(sin(?u)^2/2, ?u)         # [A&S 4.3]
int(sqrt(1 - ?u^2)^-1, ?x) -> lin(asin(?u), ?u)          # [DLMF 4.26, A&S 3.3]
int((1 + ?u^2)^-1, ?x) -> lin(atan(?u), ?u)              # [DLMF 4.26, A&S 3.3]
int(sqrt(?u^2 + 1)^-1, ?x) -> lin(ln(?u + sqrt(?u^2 + 1)), ?u)    # [DLMF 4.40, A&S 3.3]
int(sqrt(?u^2 - 1)^-1, ?x) -> lin(ln(?u + sqrt(?u^2 - 1)), ?u)    # [DLMF 4.40, A&S 3.3]
int(sqrt(1 - ?u^2), ?x) -> lin((?u*sqrt(1 - ?u^2) + asin(?u))/2, ?u)    # [A&S 3.3]
int(ln(?u)^2, ?x) -> lin(?u*(ln(?u)^2 - 2*ln(?u) + 2), ?u)        # by parts twice; [DLMF 4.10]
int(ln(?u), ?x) -> lin(?u*ln(?u) - ?u, ?u)               # [DLMF 4.10]
int(log10(?u), ?x) -> lin(?u*log10(?u) - ?u/ln(10), ?u)  # [DLMF 4.10]
int(exp(?u), ?x) -> lin(exp(?u), ?u)                     # [DLMF 4.10]
int(e^?u, ?x) -> lin(e^?u, ?u)                           # [DLMF 4.10]
int(sqrt(?u), ?x) -> lin(2*?u*sqrt(?u)/3, ?u)            # power rule, exponent 1/2; [DLMF 4.10]
int(sqrt(?u)^-1, ?x) -> lin(2*sqrt(?u), ?u)              # power rule, exponent -1/2; [DLMF 4.10]
int(?u^-1, ?x) -> lin(ln(?u), ?u)                        # [DLMF 4.10]
int(?u^?n, ?x) -> lin(?u^(?n + 1)/(?n + 1), ?u) if free(?n, ?x) and neq(?n, -1)    # power rule, generic n; [DLMF 4.10]
int(?a^?u, ?x) -> lin(?a^?u/ln(?a), ?u) if num?(?a) and gt(?a, 0) and neq(?a, 1)    # [DLMF 4.10]
int(?a^?u, ?x) -> lin(?a^?u/ln(?a), ?u) if free(?a, ?x) and not num?(?a)    # generic a, not 0 or 1; [DLMF 4.10]
int(sin(?u), ?x) -> lin(-cos(?u), ?u)                    # [DLMF 4.26]
int(cos(?u), ?x) -> lin(sin(?u), ?u)                     # [DLMF 4.26]
int(tan(?u), ?x) -> lin(-ln(cos(?u)), ?u)                # [DLMF 4.26]
int(sec(?u), ?x) -> lin(ln((1 + sin(?u))/cos(?u)), ?u)   # [DLMF 4.26]
int(csc(?u), ?x) -> lin(ln(tan(?u/2)), ?u)               # [DLMF 4.26]
int(cot(?u), ?x) -> lin(ln(sin(?u)), ?u)                 # [DLMF 4.26]
int(sinh(?u), ?x) -> lin(cosh(?u), ?u)                   # [DLMF 4.40]
int(cosh(?u), ?x) -> lin(sinh(?u), ?u)                   # [DLMF 4.40]
int(tanh(?u), ?x) -> lin(ln(cosh(?u)), ?u)               # [DLMF 4.40]
int(sech(?u), ?x) -> lin(2*atan(tanh(?u/2)), ?u)         # [DLMF 4.40]
int(csch(?u), ?x) -> lin(ln(tanh(?u/2)), ?u)             # [DLMF 4.40]
int(coth(?u), ?x) -> lin(ln(sinh(?u)), ?u)               # [DLMF 4.40]
int(asin(?u), ?x) -> lin(?u*asin(?u) + sqrt(1 - ?u^2), ?u)        # by parts; [DLMF 4.26]
int(acos(?u), ?x) -> lin(?u*acos(?u) - sqrt(1 - ?u^2), ?u)        # by parts; [DLMF 4.26]
int(atan(?u), ?x) -> lin(?u*atan(?u) - ln(1 + ?u^2)/2, ?u)        # by parts; [DLMF 4.26]
int(asinh(?u), ?x) -> lin(?u*asinh(?u) - sqrt(?u^2 + 1), ?u)      # by parts; [DLMF 4.40]
int(acosh(?u), ?x) -> lin(?u*acosh(?u) - sqrt(?u - 1)*sqrt(?u + 1), ?u)    # by parts; [DLMF 4.40]
int(atanh(?u), ?x) -> lin(?u*atanh(?u) + ln(1 - ?u^2)/2, ?u)      # by parts; [DLMF 4.40]
int(?x, ?x) -> lin(?x^2/2, ?x)                           # power rule, exponent 1; [DLMF 4.10]
int(?a + ?b, ?x) -> int(?a, ?x) + int(?b, ?x)            # linearity (sum); [DLMF 1.4(iv)]
int(?c, ?x) -> ?c*?x if free(?c, ?x)                     # integral of a constant; [DLMF 1.4(iv)]
int(?c*?f, ?x) -> ?c*int(?f, ?x) if free(?c, ?x) and not free(?f, ?x)    # linearity (constant multiple); [DLMF 1.4(iv)]
" symlib:parse ;

META: lib
  helper ;
;

\ ---- private: taking an expression apart ----

\ One top-down pass of these rules wraps the root in a node that names its head; the first rule that applies wins.
MEMO: _shapes ( -- ext{symlib} )
  { "sin" "cos" "tan" "asin" "acos" "atan" "sinh" "cosh" "tanh" "exp" "ln" "sqrt" "abs" "sec" "csc" "cot" "sech" "csch"
    "coth" "asinh" "acosh" "atanh" "log10" } [ :> f f "(?u) -> kfn(f" cat f cat ", ?u)" cat ] map "\n" join :> fns
  "[s]\n?n -> knum(?n) if num?(?n)\n?a + ?b -> kadd(?a, ?b)\n?a * ?b -> kmul(?a, ?b)\n?a ^ ?b -> kpow(?a, ?b)\n"
  fns cat "\n?w -> katom(?w)\n" cat symlib:parse ;

\ The name and argument of a kfn node: the first variable reads f followed by the name.
: _fn-shape ( m:record -- list )
  m "?a" get sym:>str :> tag
  { "fn" tag 1 tag len slice m "?b" get } ;

\ The head of an expression: { "num" e }, { "add" a b }, { "mul" a b }, { "pow" base exp }, { "fn" name arg } or
\ { "atom" e } (a variable, a constant or an unknown function). A sum or product is split into all but one part and one.
: _shape ( e:any -- list )
  e _shapes "s" sym:rewrite-down :> r
  r "kadd(?a,?b)" symlib:match :> ma
  r "kmul(?a,?b)" symlib:match :> mm
  r "kpow(?a,?b)" symlib:match :> mp
  r "kfn(?a,?b)" symlib:match :> mf
  {
    [ ma len 0 > ] [ { "add" ma 0 nth "?a" get ma 0 nth "?b" get } ]
    [ mm len 0 > ] [ { "mul" mm 0 nth "?a" get mm 0 nth "?b" get } ]
    [ mp len 0 > ] [ { "pow" mp 0 nth "?a" get mp 0 nth "?b" get } ]
    [ mf len 0 > ] [ mf 0 nth _fn-shape ]
    [ r "knum(?a)" symlib:match len 0 > ] [ { "num" e sym:>sym } ]
    [ { "atom" e sym:>sym } ]
  } cond ;

: _head ( e:any -- str ) e _shape 0 nth ;

\ The summands of a sum (the expression itself when it is not one), and the factors of a product.
: _split ( e:any tag:str -- list )
  e _shape :> s
  s 0 nth tag = [ s 1 nth tag recurse s 2 nth tag recurse cat ] [ { e sym:>sym } ] if ;

: _terms ( e:any -- list ) e "add" _split ;
: _factors ( e:any -- list ) e "mul" _split ;

: _sum-list ( l:list -- any ) l 0 [ + ] reduce ;
: _product ( l:list -- any ) l 1 [ * ] reduce ;

: _env0 ( -- record ) { } >record ;
: _env1 ( var:str v:any -- record ) { } >record var v put ;
\ The exact value of an expression with its constant functions applied (sqrt of a square, 2^3).
: _fold ( e:any -- any ) e _env0 sym:eval ;
: _simp ( e:any -- any ) e sym:simplify ;
: _free? ( e:any var:str -- bool ) e var sym:free-of ;
: _exact-number? ( v:any -- bool ) [ v rat:num drop true ] [ drop false ] try ;
: _zero? ( e:any -- bool ) e sym:zero? ;

\ The letters, digits, underscores and opening parentheses of a text; everything else becomes a space.
: _name-code ( c:int -- int )
  {
    [ c 97 122 between? c 65 90 between? or c 48 57 between? or c 95 = or c 40 = or c 127 > or ] [ c ]
    [ 32 ]
  } cond ;

: _variable-token? ( t:str -- bool )
  t len 0 = [ false ] [
    t "(" ends-with? not
    t str>codes 0 nth 48 57 between? not and
    { "pi" "e" "i" } t contains? not and
  ] if ;

\ The names of the variables of an expression.
: _vars ( e:any -- list )
  e sym:>str str>codes [ _name-code ] map codes>str "(" split "( " join " " split
  { } [ :> t :> acc t _variable-token? acc t contains? not and [ acc t append ] [ acc ] if ] reduce ;

\ ---- private: the angle unit ----

\ The rules for trig and inverse trig functions hold in radians only: with math.angle deg nothing is computed for them.
\ Whether a call of one of them stands anywhere in the text of e.
: _trig-name? ( e:any -- bool )
  e sym:>str str>codes [ _name-code ] map codes>str "(" split "( " join " " split
  [ { "sin(" "cos(" "tan(" "sec(" "csc(" "cot(" "asin(" "acos(" "atan(" "atan2(" } swap contains? ] any? ;

\ Whether e has a trig or inverse trig function of var; an unknown function or atan2 is judged by its text.
: _trig-of? ( e:any var:str -- bool )
  e var _free? [ false ] [
    e _shape :> s
    s 0 nth :> tag
    {
      [ tag "add" = tag "mul" = or tag "pow" = or ] [ s 1 nth var recurse s 2 nth var recurse or ]
      [ tag "fn" = ] [
        { "sin" "cos" "tan" "sec" "csc" "cot" "asin" "acos" "atan" } s 1 nth contains? s 2 nth var _free? not and
        s 2 nth var recurse or
      ]
      [ e _trig-name? ]
    } cond
  ] if ;

: _radians ( e:any var:str -- )
  math:angle "deg" = [ e var _trig-of? ] [ false ] if [
    "calculus needs the option \"Angle unit\" (math.angle) set to rad: its rules for trig and inverse trig functions do not hold in degrees" fail-range
  ] when ;

\ ---- private: derivatives ----

: _d1 ( e:any var:str rules:ext{symlib} -- any )
  "d(" e sym:>str cat "," cat var cat ")" cat sym:parse rules "d" sym:rewrite _simp ;

: _d ( e:any var:str order:int rules:ext{symlib} -- any )
  0 order range e sym:>sym [ drop var rules _d1 ] reduce ;

: _check-var ( var:str -- str ) var sym:var sym:>str ;
: _check-expr ( e:any -- any )
  e sym:>sym :> s
  s sym:>str "=" index-of 0 < [ s ] [ "an equation is not an expression; use one side of it" fail-range ] if ;

\ ---- private: numbers ----

: _num-at ( e:any env:record -- any ) e env sym:eval math:>num ;

: _magnitude ( v:any -- num ) v math:re math:>num abs v math:im math:>num abs + ;

\ A number as a num: a value with an unknown or an imaginary part is E_RANGE.
: _real-num ( v:any what:str -- num )
  v math:>num :> n
  n type "num" = [ n ] [ what " is not a real number" cat fail-range ] if ;

\ ---- private: checking an antiderivative ----

\ var takes the point p, every other variable (a parameter) a fixed value of its own, exact when p is.
: _sample-env ( vars:list var:str p:any -- record )
  p type "num" = [ 0.61803 1.21 ] [ 61803 100000 rat:make 121 100 rat:make ] if :> base :> step
  vars { } >record [
    :> name :> acc
    name var = [ acc name p put ] [ acc name acc keys len step * base + put ] if
  ] reduce ;

\ 1 when the two expressions agree at the point, 0 when they differ, -1 when the point is outside their domain.
: _agree ( a:any b:any env:record -- int )
  [
    a env _num-at :> va
    b env _num-at :> vb
    va vb - _magnitude 0.0000001 vb _magnitude 1.0 + * <= [ 1 ] [ 0 ] if
  ] [ drop -1 ] try ;

\ Sample points: the usual ones, then more on both sides and close to zero, for a function defined on a part of the
\ line only.
: _points ( -- list ) { 0.3137 0.7071 1.618 -0.4142 2.7183 -1.3172 0.1193 4.2361 } ;
: _more-points ( -- list )
  { 5.5183 9.7321 17.281 103.71 -2.9173 -7.4091 -15.803 -104.29 0.0137 -0.0229 0.0561 } ;

\ The same points as exact numbers, where a root or a logarithm of a negative number has its complex value.
: _exact-points ( -- list )
  _points _more-points cat [ 10000.0 * round num>int 10000 rat:make ] map ;

: _agreements ( a:any b:any var:str vars:list points:list -- list )
  points [ :> p a b vars var p _sample-env _agree ] map ;

: _enough? ( r:list -- bool ) r [ 1 = ] filter len 3 >= ;

\ r, extended by the agreements at more points while fewer than three points are defined and none differs.
: _extend ( r:list a:any b:any var:str vars:list points:list -- list )
  r [ 0 = ] any? r _enough? or [ r ] [ r a b var vars points _agreements cat ] if ;

\ Equal at every point where both are defined, and defined at three points at least.
: _numeric-equal? ( a:any b:any var:str -- bool )
  a sym:>sym b sym:>sym + _vars :> names
  names var contains? [ names ] [ names var append ] if :> vars
  a b var vars _points _agreements
  a b var vars _more-points _extend
  a b var vars _exact-points _extend :> r
  r [ 0 = ] any? not r _enough? and ;

: _verified? ( big:any f:any var:str rules:ext{symlib} -- bool )
  big var rules _d1 :> back
  [ back f - _zero? ] [ drop false ] try [ true ] [ back f var _numeric-equal? ] if ;

\ Whether a factor is a square root of an expression with var.
: _surd-factor? ( f:any var:str -- bool )
  f _shape :> s
  s 0 nth "fn" = [ s 1 nth "sqrt" = s 2 nth var _free? not and ] [ false ] if ;

\ ---- private: antiderivative, table ----

\ A list holding the antiderivative, or an empty list. u must be linear in var: du/dvar a constant that is not zero.
: _table ( g:any var:str rules:ext{symlib} -- list )
  "int(" g sym:>str cat "," cat var cat ")" cat sym:parse rules "int" sym:rewrite-down :> r
  r "lin(?f,?u)" symlib:match :> m
  m len 0 = [ { } ] [
    m 0 nth "?u" get var rules _d1 :> du
    du var _free? du _zero? not and [ { m 0 nth "?f" get du / } ] [ { } ] if
  ] if ;

\ { constant factor, the rest } of a term.
: _split-const ( f:any var:str -- list )
  f _factors :> fs
  { fs [ var _free? ] filter _product fs [ var _free? not ] filter _product } ;

\ The table on a term with its constant factor taken out; a constant integrates to a multiple of var.
: _table-c ( f:any var:str rules:ext{symlib} -- list )
  f var _split-const :> p
  p 1 nth var _free? [ { p 0 nth p 1 nth * var sym:var * } ] [
    p 1 nth var rules _table :> r
    r len 0 = [ { } ] [ { p 0 nth r 0 nth * } ] if
  ] if ;

\ ---- private: antiderivative, rational functions ----

\ The coefficients of e as a polynomial in var, or an empty list when it is not one.
: _coeffs ( e:any var:str -- list ) [ e var sym:coeffs ] [ drop { } ] try ;
: _exact-poly ( e:any var:str -- list )
  e var _coeffs :> c
  c [ _exact-number? ] all? [ c ] [ { } ] if ;

\ { base, integer exponent } of a factor.
: _base-exp ( f:any -- list )
  f _shape :> s
  s 0 nth "pow" = [ s 2 nth _head "num" = [ s 2 nth _fold type "int" = ] [ false ] if ] [ false ] if
  [ { s 1 nth s 2 nth _fold } ] [ { f 1 } ] if ;

\ The positive divisors of n, for n up to 100000000 (none above it).
: _divisors ( n:int -- list )
  n abs :> m
  m 100000000 > [ { } ] [
    1 m sqrt floor 1 + range [ :> d m d mod 0 = ] filter :> low
    low low [ :> d m d div ] map cat
  ] if ;

\ Horner over exact coefficients, constant term first.
: _horner ( c:list at:any -- any )
  c rev 0 [ :> k :> acc acc at * k + rat:norm ] reduce ;

\ A rational root of a polynomial with exact coefficients, as a list of at most one number (rational root theorem).
: _rational-root ( c:list -- list )
  c 0 nth 0 = [ { 0 } ] [
    c 1 [ rat:den :> d :> acc acc d * acc d gcd div ] reduce :> scale
    c [ scale * rat:norm ] map :> z
    z 0 nth _divisors :> ps
    z z len 1 - nth _divisors :> qs
    ps [ :> p qs [ :> q p q rat:make ] map ] map { } [ cat ] reduce :> pos
    pos pos [ -1 swap * rat:norm ] map cat :> cands
    cands [ :> r c r _horner 0 = ] find :> at
    at 0 < [ { } ] [ { cands at nth } ] if
  ] if ;

: _deflate ( p:list root:any var:str -- list )
  p var sym:from-coeffs var sym:var root - var sym:poly-divmod drop var sym:coeffs ;

\ Linear roots of a monic polynomial: { roots, remainder }, roots repeated with multiplicity.
: _linear-factors ( p:list var:str -- list )
  p len 1 <= [ { { } p } ] [
    p _rational-root :> r
    r len 0 = [ { { } p } ] [
      p r 0 nth var _deflate var recurse :> more
      { more 0 nth r 0 nth append more 1 nth }
    ] if
  ] if ;

\ The factors of one denominator base raised to m: { list of factors, constant }, or an empty list when the base does
\ not split into rational linear factors and at most one quadratic. A factor is { "lin" root m } or { "quad" p q m }
\ for (x^2 + p x + q).
: _denominator ( base:any m:int var:str -- list )
  base var _exact-poly :> c
  c len 2 < [ { } ] [
    c c len 1 - nth :> lc
    c [ lc rat:ratio ] map var _linear-factors :> lf
    lf 1 nth :> left
    lf 0 nth [ :> r { "lin" r m } ] map :> lins
    {
      [ left len 1 = ] [ { lins lc m pow } ]
      [ left len 3 = ] [ { lins { "quad" left 1 nth left 0 nth m } append lc m pow } ]
      [ { } ]
    } cond
  ] if ;

\ Adds a factor to a list, adding the multiplicity to one that is there.
: _merge-factor ( acc:list f:list -- list )
  f len 1 - :> top
  acc [ :> g g len f len = [ g 0 top slice f 0 top slice = ] [ false ] if ] find :> at
  at 0 < [ acc f append ] [
    acc at nth :> g
    acc at g top g top nth f top nth + set-nth set-nth
  ] if ;

\ The basis of the partial fractions of 1/q for a monic q: a list of { polynomial, term }.
: _basis ( q:any factors:list var:str -- list )
  var sym:var :> vx
  factors [ :> f
    f 0 nth "lin" = [
      vx f 1 nth - :> l
      1 f 2 nth 1 + range [ :> k { q l k pow var sym:poly-divmod drop { "lin" f 1 nth k } } ] map
    ] [
      vx vx * f 1 nth vx * + f 2 nth + :> qd
      1 f 3 nth 1 + range [ :> k
        q qd k pow var sym:poly-divmod drop :> co
        { { co vx * { "quad-x" f 1 nth f 2 nth k } } { co { "quad-1" f 1 nth f 2 nth k } } }
      ] map { } [ cat ] reduce
    ] if
  ] map { } [ cat ] reduce ;

: _pad-to ( c:list n:int -- list )
  c len n < [ c 0 n c len - range [ drop 0 ] map cat ] [ c ] if ;

\ An antiderivative of dx/(x^2 + p x + r) for a quadratic with no rational root.
: _quad-integral ( p:any r:any var:str -- any )
  var sym:var p 2 rat:ratio + :> centre
  p p * 4 rat:ratio r - :> disc
  disc 0 < [
    -1 disc * sym:>sym sqrt _fold :> h
    centre h / atan h /
  ] [
    disc sym:>sym sqrt _fold :> h
    centre h - ln centre h + ln - 2 h * /
  ] if ;

\ An antiderivative of dx/(x^2 + p x + r)^k, by the reduction formula: with u = x + p/2, K = r - p^2/4 (not 0) and
\ Q = u^2 + K, I(k) = u/(2 K (k-1) Q^(k-1)) + (2k-3)/(2 K (k-1)) I(k-1).
: _quad-power ( p:any r:any k:int var:str -- any )
  k 1 = [ p r var _quad-integral ] [
    var sym:var :> vx
    r p p * 4 rat:ratio - :> kk
    kk 2 * k 1 - * :> d
    vx p 2 rat:ratio + 1 d rat:ratio * vx vx * p vx * + r + 1 k - pow *
    2 k * 3 - d rat:ratio p r k 1 - var recurse * +
  ] if ;

\ The antiderivative of c/l^k for l linear with slope 1.
: _pole-integral ( c:any l:any k:int -- any )
  k 1 = [ c l ln * ] [ c 1 k - rat:ratio l 1 k - pow * ] if ;

\ The antiderivative of c x/(x^2 + p x + r)^k.
: _quad-x-integral ( c:any p:any r:any k:int var:str -- any )
  var sym:var :> vx
  vx vx * p vx * + r + :> qd
  k 1 = [ c 2 rat:ratio qd ln * ] [ c 2 2 k * - rat:ratio qd 1 k - pow * ] if
  c p * -2 rat:ratio p r k var _quad-power * + ;

\ The antiderivative of one partial fraction c/(x - a)^k, or of one of the two parts of a quadratic.
: _pf-term ( c:any t:list var:str -- any )
  var sym:var :> vx
  {
    [ c 0 = ] [ 0 ]
    [ t 0 nth "lin" = ] [ c vx t 1 nth - t 2 nth _pole-integral ]
    [ t 0 nth "quad-x" = ] [
      c t 1 nth t 2 nth t 3 nth var _quad-x-integral
    ]
    [ c t 1 nth t 2 nth t 3 nth var _quad-power * ]
  } cond ;

\ top/dens by partial fractions: dens a list of { base, m }. A list holding the antiderivative, or an empty list. The
\ degree of the denominator is at most 12, so a quadratic stands at most to the power 6.
: _partial ( top:any dens:list var:str -- list )
  dens [ :> d d 0 nth d 1 nth var _denominator ] map :> parts
  parts [ len 0 = ] any? top var _exact-poly len 0 = top _zero? not and or [ { } ] [
    parts [ 0 nth ] map { } [ cat ] reduce { } [ _merge-factor ] reduce :> factors
    parts 1 [ 1 nth * ] reduce :> lc
    factors [ :> f f 0 nth "lin" = [ f 2 nth ] [ f 3 nth 2 * ] if ] map sum :> n
    n 12 > [ { } ] [
      var sym:var :> vx
      factors 1 [
        :> f :> acc
        f 0 nth "lin" = [ vx f 1 nth - f 2 nth pow ] [ vx vx * f 1 nth vx * + f 2 nth + f 3 nth pow ] if acc *
      ] reduce :> q
      top q var sym:poly-divmod :> rest :> quo
      q factors var _basis :> basis
      basis [ 0 nth var sym:coeffs n _pad-to ] map :> cols
      0 n range [ :> i cols [ i nth ] map ] map matrix:from-list :> mat
      rest var sym:coeffs n _pad-to [ lc rat:ratio ] map matrix:from-list :> rhs
      mat rhs matrix:solve matrix:to-list :> cs
      quo var sym:coeffs [ :> k :> c vx k 1 + pow c sym:>sym k 1 + lc * / * ] mapi _sum-list :> polypart
      cs [ :> i :> c c basis i nth 1 nth var _pf-term ] mapi _sum-list :> fracs
      { polypart fracs + }
    ] if
  ] if ;

\ g as a rational function of var: a product of polynomials and of negative integer powers of polynomials.
: _rational ( g:any var:str -- list )
  g _factors [ _base-exp ] map :> bs
  bs [ :> b b 1 nth 0 < [ b 0 nth var _exact-poly len 1 > ] [ false ] if ] filter :> dens
  dens len 0 = [ { } ] [
    bs [ :> b dens b contains? not ] filter [ :> b b 0 nth b 1 nth pow ] map _product sym:>sym
    dens [ :> b { b 0 nth -1 b 1 nth * } ] map var _partial
  ] if ;

\ ---- private: antiderivative, one over a square root ----

\ The argument q, as a list, when g is 1/sqrt(q) or q^(-1/2), else an empty list.
: _root-argument ( g:any -- list )
  g _shape :> s
  s 0 nth "pow" = [ s 2 nth _head "num" = ] [ false ] if [
    s 2 nth _fold :> k
    s 1 nth _shape :> b
    {
      [ k -1 2 rat:make = ] [ { s 1 nth } ]
      [ k -1 = b 0 nth "fn" = and ] [ b 1 nth "sqrt" = [ { b 2 nth } ] [ { } ] if ]
      [ { } ]
    } cond
  ] [ { } ] if ;

: _surd ( r:any -- any ) r sym:>sym sqrt _fold ;

\ An antiderivative of dx/sqrt(a x^2 + b x + c), for exact numbers: with u = x + b/(2a) and K = c - b^2/(4a), an
\ inverse hyperbolic sine, a logarithm or an inverse sine of u. Empty when K is 0 or the square root is never real.
: _quadratic-root ( q:any c:list var:str -- list )
  c 0 nth :> c0
  c 1 nth :> b
  c 2 nth :> a
  c0 b b * 4 a * rat:ratio - :> kk
  var sym:var b 2 a * rat:ratio + :> u
  {
    [ kk 0 = ] [ { } ]
    [ a 0 > kk 0 > and ] [ { "asinh(t)" sym:parse { } >record "t" u a kk rat:ratio _surd * put sym:where a _surd / } ]
    [ a 0 > ] [ { a _surd 2 * q sym:>sym sqrt * 2 a * var sym:var * + b + ln a _surd / } ]
    [ kk 0 > ] [ { u -1 a * kk rat:ratio _surd * asin -1 a * _surd / } ]
    [ { } ]
  } cond ;

: _inverse-root ( g:any var:str -- list )
  g _root-argument :> r
  r len 0 = [ { } ] [
    r 0 nth var _exact-poly :> c
    c len 3 = [ r 0 nth c var _quadratic-root ] [ { } ] if
  ] if ;

\ ---- private: antiderivative, by parts ----

\ An antiderivative of a polynomial in var (coefficients free of var), or an empty list.
: _poly-int ( p:any var:str -- list )
  p var _coeffs :> c
  c len 0 = [ { } ] [
    var sym:var :> vx
    c [ :> k :> a vx k 1 + pow a sym:>sym k 1 + / * ] mapi _sum-list :> big
    { big }
  ] if ;

\ Tabular integration of p g: g is exp, sin, cos, sinh, cosh or a power of a constant, of a linear argument.
: _tabular ( p:any g:any var:str rules:ext{symlib} -- list )
  p _zero? [ { 0 } ] [
    g var rules _table-c :> big
    big len 0 = [ { } ] [
      p var rules _d1 big 0 nth var rules recurse :> more
      more len 0 = [ { } ] [
        more 0 nth _terms [ -1 swap * ] map _sum-list p big 0 nth * + _simp :> total
        { total }
      ] if
    ] if
  ] if ;

\ { kind, argument } of a factor: an elementary function, "expb" for a constant base raised to an argument, else "".
: _kind ( g:any var:str -- list )
  g _shape :> s
  {
    [ s 0 nth "fn" = ] [ { s 1 nth s 2 nth } ]
    [ s 0 nth "pow" = ] [ s 1 nth var _free? [ { "expb" s 2 nth } ] [ { "" g } ] if ]
    [ { "" g } ]
  } cond ;

: _expo? ( name:str -- bool ) { "exp" "expb" } name contains? ;

\ exp(u) sin(v) and exp(u) cos(v) for u and v linear.
: _exp-trig ( ex:any tr:any var:str rules:ext{symlib} -- list )
  ex var _kind :> ke
  tr var _kind :> kt
  ke 0 nth _expo? { "sin" "cos" } kt 0 nth contains? and [
    ex var rules _d1 ex / _simp :> a
    kt 1 nth var rules _d1 :> b
    a var _free? b var _free? and [
      kt 0 nth "sin" = [ a kt 1 nth sin * b kt 1 nth cos * - ] [ a kt 1 nth cos * b kt 1 nth sin * + ] if :> mix
      { ex mix * a a * b b * + _simp / }
    ] [ { } ] if
  ] [ { } ] if ;

\ p h for h the logarithm or the arc tangent of a linear argument: V h - integral of V h', V the integral of p.
: _by-log ( p:any h:any arg:any kind:str var:str rules:ext{symlib} -- list )
  p var _poly-int :> pv
  arg var rules _d1 :> du
  pv len 0 = du var _free? not or [ { } ] [
    pv 0 nth :> big
    kind "ln" = [ arg ] [ 1 arg arg * + ] if :> below
    big du * below -1 pow * var _rational :> rest
    rest len 0 = [ { } ] [
      rest 0 nth _terms [ -1 swap * ] map _sum-list big h * + :> total
      { total }
    ] if
  ] if ;

: _parts-pair ( p:any hs:list var:str rules:ext{symlib} -- list )
  hs 0 nth var _kind 0 nth _expo? [ hs ] [ { hs 1 nth hs 0 nth } ] if :> pair
  pair 0 nth pair 1 nth var rules _exp-trig :> r
  r len 0 = [ { } ] [ { p r 0 nth * } ] if ;

: _parts-single ( p:any h:any var:str rules:ext{symlib} -- list )
  h var _kind :> k
  k 0 nth :> name
  { "exp" "expb" "sin" "cos" "sinh" "cosh" } name contains? p var _coeffs len 33 <= and [ p h var rules _tabular ] [
    name "ln" = name "atan" = or [ p h k 1 nth name var rules _by-log ] [ { } ] if
  ] if ;

: _parts ( g:any var:str rules:ext{symlib} -- list )
  g _factors :> fs
  fs [ var _coeffs len 0 > ] filter _product sym:>sym :> p
  fs [ var _coeffs len 0 = ] filter :> hs
  hs len 2 = p var _free? and [ p hs var rules _parts-pair ] [
    hs len 1 = p var _free? not and [ p hs 0 nth var rules _parts-single ] [ { } ] if
  ] if ;

\ ---- private: antiderivative, driver ----

: _other-forms ( g:any var:str rules:ext{symlib} -- list )
  g var _inverse-root :> s
  s len 0 > [ s ] [
    g var _rational :> r
    r len 0 > [ r ] [ g var rules _parts ] if
  ] if ;

\ A term with a constant factor taken out, by the table, one over a square root, partial fractions and by parts.
: _basic ( f:any var:str rules:ext{symlib} -- list )
  f var _split-const :> p
  p 1 nth :> g
  g var _free? [ { p 0 nth g * var sym:var * } ] [
    g var rules _table :> t
    t len 0 > [ t ] [ g var rules _other-forms ] if :> found
    found len 0 = [ { } ] [ { p 0 nth found 0 nth * } ] if
  ] if ;

\ A list of antiderivatives, one for each term, or an empty list when any term has none.
: _all-terms ( terms:list var:str rules:ext{symlib} -- list )
  terms { true { } } [
    :> t :> acc
    acc 0 nth [
      t var rules _basic :> r
      r len 0 = [ { false { } } ] [ { true acc 1 nth r 0 nth append } ] if
    ] [ acc ] if
  ] reduce :> out
  out 0 nth [ { out 1 nth _sum-list } ] [ { } ] if ;

: _expanded ( e:any -- any ) e sym:expand sym:collect ;

: _term ( f:any var:str rules:ext{symlib} -- list )
  f var rules _basic :> r
  r len 0 > [ r ] [
    f _expanded :> x
    x sym:>str f sym:>str = [ { } ] [ x _terms var rules _all-terms ] if
  ] if ;

\ The unknowns of the expressions other than var.
: _others ( es:list var:str -- list )
  es [ sym:>sym ] map 0 [ + ] reduce _vars [ var = not ] filter ;

\ What to try when there is no antiderivative; numeric integration is no help while there are other unknowns.
: _advice ( others:list var:str -- str )
  others len 0 = [ "use numeric-integral" ] [
    "numeric-integral needs a value for every variable but " var cat ", and these have none: " cat others ", " join cat
  ] if ;

: _no-form ( f:any var:str -- )
  "no closed form found for " f sym:>str cat ": " cat { f } var _others var _advice cat fail-range ;

\ An antiderivative of f, differentiated back and compared before it is returned; no constant is added.
: _integrate ( f:any var:str rules:ext{symlib} -- any )
  f _simp sym:>sym :> g
  g _terms [ :> t t var rules _term :> r r len 0 = [ g var _no-form 0 ] [ r 0 nth ] if ] map _sum-list _simp :> big
  big var _radians
  big g var rules _verified? [ big ] [
    "the antiderivative found could not be checked: " { g } var _others var _advice cat fail-range 0
  ] if ;

\ ---- private: numeric integration, Gauss-Kronrod G7/K15 ----

\ Nodes and weights of QUADPACK's dqk15; nodes 1, 3, 5 and 7 are the Gauss points of the 7-point rule.
: _xgk ( -- list )
  { 0.991455371120812639206854697526329 0.949107912342758524526189684047851 0.864864423359769072789712788640926
    0.741531185599394439863864773280788 0.586087235467691130294144845693013 0.405845151377397166906606412076961
    0.207784955007898467600689403773245 0.0 } ;

: _wgk ( -- list )
  { 0.022935322010529224963732008058970 0.063092092629978553290700663189204 0.104790010322250183839876322541518
    0.140653259715525918745189590510238 0.169004726639267902826583426598550 0.190350578064785409913256402421014
    0.204432940075298892414161999234649 0.209482141084727828012999174891714 } ;

: _wg ( -- list )
  { 0.129484966168869693270611432679082 0.279705391489276667901467771423780 0.381830050505118944950369775488975
    0.417959183673469387755102040816327 } ;

: _f-at ( f:any var:str t:num -- num )
  f var t _env1 _num-at :> v
  v type "num" = [ v ] [ "the integrand is not a real number at a point of the interval" fail-range 0.0 ] if ;

\ { a, b, K15, |K15 - G7| } of one interval.
: _gk15 ( f:any var:str a:num b:num -- list )
  a b + 2.0 / :> mid
  b a - 2.0 / :> half
  f var mid _f-at :> fm
  0 7 range [
    :> i
    half _xgk i nth * :> h
    f var mid h - _f-at f var mid h + _f-at +
  ] map :> pairs
  0 7 range [ :> i _wgk i nth pairs i nth * ] map 0.0 [ + ] reduce _wgk 7 nth fm * + :> k
  0 3 range [ :> i _wg i nth pairs 2 i * 1 + nth * ] map 0.0 [ + ] reduce _wg 3 nth fm * + :> g
  { a b k half * k g - half * abs } ;

: _totals ( parts:list -- list )
  { parts [ 2 nth ] map 0.0 [ + ] reduce parts [ 3 nth ] map 0.0 [ + ] reduce } ;

: _converged? ( parts:list -- bool )
  parts _totals :> t
  t 1 nth 0.0000000001 0.0000000001 t 0 nth abs * max <= ;

: _bisect-worst ( parts:list f:any var:str -- list )
  parts [ 3 nth ] map :> errs
  errs errs 0 nth [ max ] reduce :> top
  errs [ top = ] find :> at
  parts at nth :> w
  w 0 nth w 1 nth + 2.0 / :> m
  parts at f var w 0 nth m _gk15 set-nth f var m w 1 nth _gk15 append ;

\ { value, error estimate }, from at most 200 intervals.
: _quadrature ( f:any var:str a:num b:num -- list )
  a b = [ { 0.0 0.0 } ] [
    { f var a b _gk15 }
    [ dup _converged? not over len 200 < and ]
    [ f var _bisect-worst ]
    while
    :> parts
    parts _converged? [ parts _totals ] [
      "the numeric integral did not converge in 200 intervals (the integrand may be singular or oscillate): estimate "
      parts _totals 0 nth value:to-text cat " with error " cat parts _totals 1 nth value:to-text cat fail-range { }
    ] if
  ] if ;

: _infinity? ( v:any -- bool ) v sym:>sym _vars [ { "inf" "infinity" "oo" } swap contains? ] any? ;

: _limit ( t:any var:str -- any )
  t _fold :> v
  v _infinity? [ "infinite limits are not supported" fail-range ] when
  v var _free? [ v ] [ "a limit or point cannot hold the variable" fail-range 0 ] if ;

: _check-integrand ( f:any var:str -- )
  f _vars [ var = not ] filter :> other
  other len 0 = [ ] [ "numeric integration needs values for every variable but " var cat ": " cat other ", " join cat
    fail-range ] if ;

: _numeric ( f:any var:str lo:any hi:any -- list )
  f var _check-integrand
  lo "the lower limit" _real-num :> a
  hi "the upper limit" _real-num :> b
  f var a b _quadrature ;

\ ---- private: certifying continuity on an interval ----

\ The distinct roots of the polynomial with exact coefficients c strictly inside (lo, hi), by Sturm's theorem.
: _strip-root ( c:list at:any var:str -- list )
  c len 1 > c at _horner 0 = and [ c at var _deflate at var recurse ] [ c ] if ;

: _sturm-next ( a:any b:any var:str -- any )
  a b var sym:poly-divmod nip -1 swap * _fold ;

: _sign-changes ( seq:list at:any var:str -- int )
  seq [ :> p p var sym:coeffs at _horner ] map [ 0 = not ] filter :> vs
  1 vs len range [ :> i vs i 1 - nth 0 < vs i nth 0 < = not ] filter len ;

: _sturm-count ( c:list lo:any hi:any var:str -- int )
  c len 1 <= [ 0 ] [
    c var sym:from-coeffs :> p0
    c [ :> k :> a a k * ] mapi 1 c len slice var sym:from-coeffs :> p1
    { p0 p1 }
    [ dup dup len 1 - nth var sym:coeffs { 0 } = not ]
    [ :> s s s s len 2 - nth s s len 1 - nth var _sturm-next append ]
    while
    :> full
    full 0 full len 1 - slice :> seq
    seq lo var _sign-changes seq hi var _sign-changes -
  ] if ;

: _roots-inside ( c:list lo:any hi:any var:str -- int )
  c lo var _strip-root hi var _strip-root lo hi var _sturm-count ;

\ A point or a bound as an exact number: exact ones as they are, others rounded outward to a multiple of 2^-40.
: _bound ( v:any up:bool -- any )
  v _exact-number? [ v ] [
    v "a limit" _real-num 1099511627776.0 * :> s
    up [ s ceil 1 + ] [ s floor 1 - ] if 1099511627776 rat:make
  ] if ;

: _at-num ( e:any var:str t:num -- num ) e var t _env1 _num-at "a value on the interval" _real-num ;

: _mid-num ( lo:any hi:any -- num ) lo hi + 1 2 rat:make * math:>num ;

\ No zero of cos(u) or sin(u) for u linear: the interval of u/pi holds no k + shift.
: _no-wave-zero ( u:any name:str var:str lo:any hi:any -- bool )
  u var lo math:>num _at-num 3.141592653589793 / :> p
  u var hi math:>num _at-num 3.141592653589793 / :> r
  name "cos" = [ 0.5 ] [ 0.0 ] if :> shift
  p r min shift - 0.000000001 - ceil int>num shift + p r max 0.000000001 + > ;

\ No zero of the linear q = a x + b with constant coefficients that may be irrational, such as x - sqrt(2): q has the
\ same sign at both bounds, and is not within rounding of 0 at either.
: _linear-nozero ( q:any var:str lo:any hi:any -- bool )
  q var _coeffs :> c
  c len 2 = [ c [ _vars len 0 = ] all? ] [ false ] if [
    q var lo math:>num _at-num :> p
    q var hi math:>num _at-num :> r
    p abs r abs + 1.0 + 0.000000001 * :> margin
    p abs margin > r abs margin > and p r * 0.0 > and
  ] [ false ] if ;

\ No zero of q on [lo, hi]; false when that cannot be shown.
: _nozero ( q:any var:str lo:any hi:any -- bool )
  q var _free? [ q _zero? not ] [
    q var _exact-poly :> c
    c len 0 > [ c lo _horner 0 = not c hi _horner 0 = not and c lo hi var _roots-inside 0 = and ] [
      q var lo hi _linear-nozero [ true ] [
        q _shape :> s
        s 0 nth :> tag
        tag "mul" = [ s 1 nth var lo hi recurse s 2 nth var lo hi recurse and ] [
          tag "pow" = [ s 1 nth var _free? [ s 1 nth _zero? not ] [ s 1 nth var lo hi recurse ] if ] [
            tag "fn" = [
              s 1 nth :> name
              s 2 nth :> u
              name "exp" = name "cosh" = or [ true ] [
                name "sqrt" = name "sinh" = or [ u var lo hi recurse ] [
                  u var _exact-poly len 2 = name "cos" = name "sin" = or and
                  [ u name var lo hi _no-wave-zero ] [ false ] if
                ] if
              ] if
            ] [ false ] if
          ] if
        ] if
      ] if
    ] if
  ] if ;

: _positive ( q:any var:str lo:any hi:any -- bool )
  q var lo hi _nozero [ q var lo hi _mid-num _at-num 0.0 > ] [ false ] if ;

\ q >= 0 on [lo, hi] (zeros allowed at the end points only).
: _nonneg ( q:any var:str lo:any hi:any -- bool )
  q var _exact-poly :> c
  c len 0 > [ c lo hi var _roots-inside 0 = [ q var lo hi _mid-num _at-num 0.0 >= ] [ false ] if ]
  [ q var lo hi _positive ] if ;

\ The condition on the argument u of a function: "none" (continuous wherever u is), "nonneg", "positive" or "nozero" of
\ the expression given, or "no" when the function is not one that is handled.
: _fn-condition ( name:str u:any -- list )
  {
    [ { "sin" "cos" "exp" "sinh" "cosh" "tanh" "atan" "abs" "asinh" "sech" } name contains? ] [ { "none" u } ]
    [ name "sqrt" = ] [ { "nonneg" u } ]
    [ name "ln" = name "log10" = or ] [ { "positive" u } ]
    [ name "tan" = name "sec" = or ] [ { "nozero" u sym:>sym cos } ]
    [ name "csc" = name "cot" = or ] [ { "nozero" u sym:>sym sin } ]
    [ name "coth" = name "csch" = or ] [ { "nozero" u } ]
    [ name "asin" = name "acos" = or ] [ { "nonneg" 1 u u * - } ]
    [ name "acosh" = ] [ { "nonneg" u 1 - } ]
    [ name "atanh" = ] [ { "positive" 1 u u * - } ]
    [ { "no" u } ]
  } cond ;

: _holds ( need:list var:str lo:any hi:any -- bool )
  need 0 nth :> kind
  need 1 nth :> q
  {
    [ kind "none" = ] [ true ]
    [ kind "nonneg" = ] [ q var lo hi _nonneg ]
    [ kind "positive" = ] [ q var lo hi _positive ]
    [ kind "nozero" = ] [ q var lo hi _nozero ]
    [ false ]
  } cond ;

\ What a power b^k with a numeric exponent k needs of its base beyond continuity.
: _power-condition ( base:any k:any -- list )
  {
    [ k type "int" = ] [ k 0 >= [ { "none" base } ] [ { "nozero" base } ] if ]
    [ k 0 > ] [ { "nonneg" base } ]
    [ { "positive" base } ]
  } cond ;

\ Whether a^u is continuous for the base a, free of var: a positive number, or an expression with parameters, which
\ is generic (not 0).
: _fixed-base ( base:any var:str lo:any hi:any -- bool )
  base _vars len 0 = [ base var lo hi _positive ] [ base _zero? not ] if ;

\ Whether f is continuous on [lo, hi], by structure; false when that cannot be shown.
: _continuous ( f:any var:str lo:any hi:any -- bool )
  f var _free? [ true ] [
    f _shape :> s
    s 0 nth :> tag
    tag "add" = tag "mul" = or [ s 1 nth var lo hi recurse s 2 nth var lo hi recurse and ] [
      tag "pow" = [
        s 1 nth :> base
        s 2 nth :> ex
        ex var _free? [
          base var lo hi recurse
          [ ex _head "num" = [ base ex _fold _power-condition ] [ { "positive" base } ] if var lo hi _holds ]
          [ false ] if
        ] [
          base var _free? [ base var lo hi _fixed-base ex var lo hi recurse and ] [ false ] if
        ] if
      ] [
        tag "fn" = [
          s 2 nth var lo hi recurse [ s 1 nth s 2 nth _fn-condition var lo hi _holds ] [ false ] if
        ] [ f sym:>str var = ] if
      ] if
    ] if
  ] if ;

\ The arguments of the logarithms of an expression that depend on var.
: _log-args ( e:any var:str -- list )
  e var _free? [ { } ] [
    e _shape :> s
    s 0 nth :> tag
    {
      [ tag "add" = tag "mul" = or tag "pow" = or ] [ s 1 nth var recurse s 2 nth var recurse cat ]
      [ tag "fn" = ] [ s 2 nth var recurse s 1 nth "ln" = [ s 2 nth append ] when ]
      [ { } ]
    } cond
  ] if ;

\ e with ln(u) written as ln(-u).
: _negate-log ( e:any u:any -- any )
  e "[s]\nln(" u sym:>str cat ") -> ln(" cat -1 u * sym:>str cat ")" cat symlib:parse "s" sym:rewrite-down ;

\ { L, s, q } when u is L + s sqrt(q), with var in q and s a number, else an empty list.
: _surd-sum ( u:any var:str -- list )
  u _expanded _terms :> ts
  ts [ _factors [ var _surd-factor? ] any? ] filter :> with
  with len 1 = [
    with 0 nth _factors :> fs
    fs [ var _surd-factor? ] filter :> roots
    fs [ var _surd-factor? not ] filter _product sym:>sym :> k
    roots len 1 = k _vars len 0 = and [
      { ts [ _factors [ var _surd-factor? ] any? not ] filter _sum-list sym:>sym k roots 0 nth _shape 2 nth }
    ] [ { } ] if
  ] [ { } ] if ;

\ Whether u > 0 on [lo, hi] can be shown. For u = L + s sqrt(q) with d = L^2 - s^2 q a number other than 0, u has
\ the sign of L when d > 0 and that of s when d < 0; q is not negative where the integrand is continuous.
: _known-positive ( u:any var:str lo:any hi:any -- bool )
  u var _surd-sum :> p
  p len 0 = [ u var lo hi _positive ] [
    p 0 nth :> l
    p 1 nth :> k
    l l * k k * _simp p 2 nth * - _expanded _simp :> d
    d var _free? d sym:>sym _vars len 0 = and [
      d math:>num :> dn
      {
        [ dn 0.0 > ] [ l var lo hi _positive ]
        [ dn 0.0 < ] [ k math:>num 0.0 > ]
        [ false ]
      } cond
    ] [ false ] if
  ] if ;

\ Whether a factor of a term of an expanded sum is not negative for real values of its letters: a positive number, or
\ a letter to an even power.
: _nonneg-factor? ( f:any -- bool )
  f _shape :> s
  s 0 nth "num" = [ f math:>num math:im math:>num 0.0 = [ f math:>num math:re math:>num 0.0 > ] [ false ] if ] [
    s 0 nth "pow" = [
      s 2 nth _head "num" = [ s 2 nth _fold dup type "int" = [ dup 0 > swap 2 mod 0 = and ] [ drop false ] if ]
      [ false ] if
      [ s 1 nth _shape 0 nth "atom" = ] [ false ] if
    ] [ false ] if
  ] if ;

\ Whether u > 0 for all real values of var and the parameters can be read off: a sum of products of such factors, one
\ of them a positive number.
: _sum-of-squares? ( u:any -- bool )
  u _expanded _terms :> ts
  ts [ _factors [ _nonneg-factor? ] all? ] all?
  [ ts [ _head "num" = ] any? ] [ false ] if ;

\ The conditions under which u > 0 on [lo, hi], as { true conditions }, or { false { } } when it cannot be shown.
\ Parameters must be real.
: _positive-if ( u:any var:str lo:any hi:any -- list )
  u _vars [ var = not ] filter :> others
  others len 0 = [ u var lo hi _known-positive { } ]
  [ u _sum-of-squares? others [ :> n "real(" n cat ")" cat ] map ] if :> conds :> ok
  { ok conds } ;

\ One logarithm: acc is { shown, expression, conditions }.
: _real-log ( acc:list u:any var:str lo:any hi:any -- list )
  u var lo hi _positive-if :> p
  p 0 nth [ { true acc 1 nth acc 2 nth p 1 nth cat } ] [
    -1 u * _simp var lo hi _positive-if :> m
    m 0 nth [ { true acc 1 nth u _negate-log acc 2 nth m 1 nth cat } ] [ { false 0 { } } ] if
  ] if ;

\ ln(u) replaced by ln(-u) for a u that is negative on the interval: both have the derivative u'/u. { expression
\ conditions }, or an empty list when the sign of some argument cannot be shown.
: _real-logs ( big:any var:str lo:any hi:any -- list )
  big var _log-args { true big { } } [
    :> u :> acc
    acc 0 nth [ acc u var lo hi _real-log ] [ acc ] if
  ] reduce :> out
  out 0 nth [ { out 1 nth out 2 nth } ] [ { } ] if ;

\ ---- private: definite integrals ----

: _close? ( a:num b:num -- bool ) a b - abs 0.000001 1.0 b abs + * <= ;

: _distinct ( xs:list -- list )
  xs { } [ :> x :> acc acc x contains? [ acc ] [ acc x append ] if ] reduce ;

\ The exact integral through the antiderivative as { value conditions }, or an empty list when it cannot be shown to be valid.
: _exact-definite ( f:any var:str a:any b:any rules:ext{symlib} -- list )
  [
    f _simp sym:>sym :> g
    g var rules _integrate :> big
    a _fold :> av
    b _fold :> bv
    av _vars len 0 = bv _vars len 0 = and :> numeric
    numeric [
      av math:>num bv math:>num <= [ av false _bound bv true _bound ] [ bv false _bound av true _bound ] if
    ] [ 0 0 ] if :> hi :> lo
    numeric [ g var lo hi _continuous ] [ g var _coeffs len 0 > ] if [
      numeric [ big var lo hi _real-logs ] [ { big { } } ] if :> fixed
      fixed len 0 = [ { } ] [
        fixed 0 nth :> anti
        fixed 1 nth :> conds
        anti var bv _env1 sym:eval anti var av _env1 sym:eval - _simp :> value
        numeric g _vars [ var = not ] filter len 0 = and [
          g var av math:>num bv math:>num _quadrature 0 nth
          value math:>num _close? [ { value conds } ] [ { } ] if
        ] [ { value conds _distinct } ] if
      ] if
    ] [ { } ] if
  ] [ drop { } ] try ;

\ The value of a definite integral and the conditions under which it holds.
: _definite ( f:any var:str a:any b:any rules:ext{symlib} -- any list )
  a var _limit :> av
  b var _limit :> bv
  f var av bv rules _exact-definite :> r
  { f av bv } var _others :> others
  {
    [ r len 0 > ] [ r 0 nth r 1 nth ]
    [ math:mode "approx" = ] [ f var av bv _numeric 0 nth { } ]
    [
      "no exact value: the antiderivative was not found or is not shown valid on the interval; "
      others var _advice cat others len 0 = [ " or set the option \"Exact or approximate\" (math.mode) to approx" cat ] when
      math:angle "deg" = [
        " (with the option \"Angle unit\" (math.angle) set to deg no antiderivative with a trig function is used: set it to rad for one)" cat
      ] when fail-range 0 { }
    ]
  } cond ;

\ ---- private: Taylor polynomials ----

: _natural? ( e:any -- bool )
  e _head "num" = [ e _fold dup type "int" = [ 0 >= ] [ drop false ] if ] [ false ] if ;

\ Whether zero stands under a negative or non-integer power somewhere in e.
: _bad-zero-power? ( e:any -- bool )
  e _shape :> s
  s 0 nth :> tag
  {
    [ tag "pow" = ] [
      s 1 nth _zero? s 2 nth _natural? not and s 1 nth recurse or s 2 nth recurse or
    ]
    [ tag "add" = tag "mul" = or ] [ s 1 nth recurse s 2 nth recurse or ]
    [ tag "fn" = ] [ s 2 nth recurse ]
    [ false ]
  } cond ;

\ The value of a derivative at the point. Zero to a positive power is 0; a derivative that needs zero to a negative
\ power (or to one of unknown sign) has no value there.
: _value-at ( g:any var:str a:any -- any )
  g var a _env1 sym:eval sym:>sym
  "[s]\n0^?p -> 0 if gt(?p, 0)\n" symlib:parse "s" sym:rewrite _fold :> c
  c _bad-zero-power? [ "a zero to a power with no value" fail-range ] when
  c ;

: _taylor ( f:any var:str at:any order:int rules:ext{symlib} -- any )
  at var _limit :> a
  var sym:var a - :> step
  0 order 1 + range { f sym:>sym 1 0 } [
    :> k :> st
    st 0 nth :> g
    k 0 = [ st 1 nth ] [ st 1 nth k * ] if :> fact
    [ g var a _value-at ] [ drop "the function is not analytic at that point" fail-range 0 ] try :> c
    c _zero? [ st 2 nth ] [ st 2 nth c sym:>sym fact / step k pow * + ] if :> total
    { k order < [ g var rules _d1 ] [ g ] if fact total }
  ] reduce 2 nth sym:collect ;

\ ---- private: sums ----

: _binomial ( n:int k:int -- int )
  0 k range 1 [ :> j :> acc acc n j - * j 1 + div ] reduce ;

\ Bernoulli numbers 0 to m with B1 = +1/2.
: _bernoulli ( m:int -- list )
  1 m 1 + range { 1 } [
    :> n :> bs
    bs [ :> j :> b n 1 + j _binomial b * ] mapi 0 [ + ] reduce :> total
    bs total -1 n 1 + rat:make * rat:norm append
  ] reduce :> bs
  m 0 > [ bs 1 1 2 rat:make set-nth ] [ bs ] if ;

\ The sum of k^p for k from 1 to n, a polynomial in n (Faulhaber).
: _power-sum ( p:int n:any -- any )
  p _bernoulli :> bs
  0 p 1 + range [ :> j p 1 + j _binomial bs j nth * n sym:>sym p 1 + j - pow * ] map _sum-list
  1 p 1 + rat:make * ;

: _poly-sum ( c:list lo:any hi:any -- any )
  c [ :> p :> a a 0 = [ 0 ] [ p hi _power-sum p lo sym:>sym 1 - _fold _power-sum - a * ] if ] mapi _sum-list ;

\ { base, exponent } of (b^u)^n for b free of var and an integer n, or an empty list.
: _nested-exponential ( base:any n:any var:str -- list )
  base _shape :> s
  s 0 nth "pow" = n _head "num" = and [
    s 1 nth var _free? n _fold type "int" = and [ { s 1 nth s 2 nth n * } ] [ { } ] if
  ] [ { } ] if ;

\ { base, exponent } of a factor whose exponent depends on var and whose base does not, or an empty list.
: _exponential ( h:any var:str -- list )
  h _shape :> s
  {
    [ s 0 nth "pow" = ] [ s 1 nth var _free? [ { s 1 nth s 2 nth } ] [ s 1 nth s 2 nth var _nested-exponential ] if ]
    [ s 0 nth "fn" = ] [ s 1 nth "exp" = [ { "e" sym:parse s 2 nth } ] [ { } ] if ]
    [ { } ]
  } cond ;

\ { ratio, constant } of the product of exponential factors with exponents linear in var, or an empty list.
: _geometric ( hs:list var:str -- list )
  hs { true 1 1 } [
    :> h :> acc
    h var _exponential :> be
    be len 0 = [ { } ] [ be 1 nth var _coeffs ] if :> c
    acc 0 nth c len 2 = and [
      { true acc 1 nth be 0 nth c 1 nth pow * _fold acc 2 nth be 0 nth c 0 nth pow * _fold }
    ] [ { false 1 1 } ] if
  ] reduce :> out
  out 0 nth [ { out 1 nth out 2 nth } ] [ { } ] if ;

\ The closed form of p = { constant, product of exponentials }.
: _exponential-term ( p:list var:str lo:any hi:any -- list )
    p 1 nth _factors :> hs
    hs var _geometric :> g
    g len 0 = [ true ] [
      lo type "int" = hi type "int" = and g 0 nth sym:>sym _vars len 0 > and
    ] if [ { } ] [
      g 0 nth :> ratio
      ratio 1 = [ hi sym:>sym lo - 1 + ] [
        ratio sym:>sym :> r
        r hi sym:>sym 1 + pow r lo sym:>sym pow - r 1 - sym:>sym /
      ] if :> series
      { p 0 nth g 1 nth * series * }
    ] if ;

\ The sum of 0^(c k + d) for k from lo, c > 0 and d numbers: as a list, or empty when h is not such a power. A term is
\ 1 where c k + d is 0 and 0 where it is positive; a negative one has no value. 1 - 0^(hi-lo+1) is 0 for an empty sum.
: _zero-power-sum ( h:any var:str lo:any hi:any -- list )
  h var _exponential :> be
  be len 0 = [ false ] [ be 0 nth _zero? lo type "int" = and ] if [
    be 1 nth var _coeffs :> c
    c len 2 = [ c [ _exact-number? ] all? ] [ false ] if [ c 1 nth 0 > ] [ false ] if [
      c 1 nth lo * c 0 nth + :> first
      first 0 < [ "a term of the sum is 0 to a negative power" fail-range ] when
      first 0 = [ { 1 0 sym:>sym hi sym:>sym lo - 1 + pow - } ] [ { 0 } ] if
    ] [ { } ] if
  ] [ { } ] if ;

\ One term of the summand: a list holding the closed form, or an empty list.
: _sum-term ( t:any var:str lo:any hi:any -- list )
  t var _coeffs :> whole
  whole len 0 > [ { whole lo hi _poly-sum } ] [
    t var _split-const :> p
    p 1 nth var lo hi _zero-power-sum :> z
    z len 0 > [ { p 0 nth z 0 nth * } ] [ p var lo hi _exponential-term ] if
  ] if ;

\ A term as a list of closed forms: of the term, or else of the terms of its expansion; an empty list inside stands for
\ one with none.
: _sum-expanded ( t:any var:str lo:any hi:any -- list )
  t var lo hi _sum-term :> r
  r len 0 > [ { r } ] [
    t _expanded :> x
    x sym:>str t sym:>str = [ { r } ] [ x _terms [ :> u u var lo hi _sum-term ] map ] if
  ] if ;

: _explicit-sum ( f:any var:str lo:int hi:int -- any )
  lo hi 1 + range 0 [ :> k :> acc f var k _env1 sym:eval acc + ] reduce ;

: _sum-bound ( t:any var:str -- any )
  t _fold :> v
  v var _free? [ v ] [ "a bound cannot hold the summation variable" fail-range 0 ] if ;

: _sum ( f:any var:str from:any to:any -- any )
  from var _sum-bound :> lo
  to var _sum-bound :> hi
  lo type "int" = hi type "int" = and :> numeric
  lo _exact-number? lo type "int" = not and hi _exact-number? hi type "int" = not and or lo type "num" = or
  hi type "num" = or [ "the bounds of a sum are integers" fail-range ] when
  numeric [ hi lo < ] [ false ] if [ 0 ] [
    f _simp sym:>sym :> g
    g _terms [ :> t t var lo hi _sum-expanded ] map { } [ cat ] reduce :> closed
    closed [ len 0 = ] any? [
      numeric [ hi lo - 1000 <= ] [ false ] if [ g var lo hi _explicit-sum ] [
        "no closed form for this sum: it has one for polynomial and geometric terms; otherwise give integer bounds "
        "at most 1000 apart" cat fail-range 0
      ] if
    ] [
      closed [ 0 nth ] map _sum-list :> total
      total _expanded
    ] if
  ] if ;

\ ---- words on expressions ----

\ Whether ln(0) stands somewhere in e.
: _ln-zero? ( e:any -- bool )
  e _shape :> s
  s 0 nth :> tag
  {
    [ tag "add" = tag "mul" = or tag "pow" = or ] [ s 1 nth recurse s 2 nth recurse or ]
    [ tag "fn" = ] [ s 1 nth "ln" = [ s 2 nth _zero? ] [ false ] if s 2 nth recurse or ]
    [ false ]
  } cond ;

\ The derivative of a power of 0 with var in its exponent comes out with ln(0): there is none.
: _check-derivative ( d:any -- any )
  d sym:>sym _ln-zero? [
    "no derivative: it would hold ln(0), which has no value (a power of 0 whose exponent depends on the variable is "
    "0 where the exponent is positive, 1 where it is 0 and has no value where it is negative)" cat fail-range
  ] when
  d ;

: deriv-with ( e:any var:str rules:ext{symlib} -- any )
  "The derivative of the expression e with respect to var, by the section d of the given library (merge calculus:lib with symlib:base and your own rules), then simplified with the base rules. A function the library does not know stays as d(f(x),x)." doc
  "Calculus" category
  e _check-expr var _check-var :> v :> x
  x v _radians
  x v rules _d1 _check-derivative :> out
  out v _radians
  out ;

META: deriv-with
  helper ;
;

: deriv ( e:any var:str order:int[0..32] -- any )
  "The derivative of order order of the expression e with respect to var; order 0 is e itself. Every other variable is independent of var. The derivative of abs(u) is u*u'/abs(u), which holds for real u only. asin and acos have no derivative on their cuts (real arguments beyond -1 and 1): the usual formula given has there the sign of the other side of the cut. A function that has no rule stays as d(f(x),x)." doc
  "Calculus" category
  e _check-expr var _check-var :> v :> x
  x v _radians
  x v order calculus:lib _d order 0 > [ _check-derivative ] when ;

META: deriv
  helper ;
;

: taylor-of ( e:any var:str point:any order:int[0..32] -- any )
  "The Taylor polynomial of e about var = point up to the power order: the sum of f^(k)(point)/k! (var - point)^k. The coefficients are exact where the derivatives have exact values. A function that is not analytic at the point is E_RANGE." doc
  "Calculus" category
  e _check-expr var _check-var :> v :> x
  x v _radians
  x v point order calculus:lib _taylor ;

META: taylor-of
  helper ;
;

: sum-of ( e:any var:str from:any to:any -- any )
  "The sum of e for var from from to to, both included. Polynomial and geometric terms have closed forms (with symbolic bounds these assume to >= from - 1, and a ratio other than 1); otherwise integer bounds at most 1000 apart are added term by term. A numeric to below from gives 0." doc
  "Calculus" category
  e _check-expr var _check-var :> v :> x
  x v _radians
  x v from to _sum ;

META: sum-of
  helper ;
;

: integrate-with ( e:any var:str rules:ext{symlib} -- any )
  "An antiderivative of e with respect to var, without a constant, using the sections int and d of the given library. None found is E_RANGE." doc
  "Calculus" category
  e _check-expr var _check-var :> v :> x
  x v _radians
  x v rules _integrate ;

META: integrate-with
  helper ;
;

: integrate ( e:any var:str -- any )
  "An antiderivative of e with respect to var, without a constant of integration: the table with linear substitution, polynomials, rational functions whose denominator splits into rational linear factors and at most quadratics, one over the square root of a quadratic, and bounded patterns by parts. It is differentiated back and compared with e before it is returned; none found is E_RANGE. Parameters are taken to be generic: x^n gives x^(n+1)/(n+1), for n other than -1, and a^x gives a^x/ln(a), for a other than 0 and 1. Logarithms are the complex logarithm: ln(x) is an antiderivative of 1/x for x > 0, and for x < 0 up to a constant." doc
  "Calculus" category
  e _check-expr var _check-var :> v :> x
  x v _radians
  x v calculus:lib _integrate ;

META: integrate
  helper ;
;

: _integrate-def ( e:any var:str from:any to:any -- any list )
  e _check-expr var _check-var :> v :> x
  x v _radians
  x v from to calculus:lib _definite ;

: integrate-def ( e:any var:str from:any to:any -- any )
  "The integral of e for var from from to to through an antiderivative, returned only when e is shown continuous on the interval. Otherwise E_RANGE, or a num from numeric integration when the option \"Exact or approximate\" (math.mode) is set to approx. A value that holds only for real parameters is E_RANGE too: the op definite-integral states that condition." doc
  "Calculus" category
  e var from to _integrate-def :> conds :> value
  conds len 0 > [ "the value holds only if " conds " and " join cat ": calculus:definite-integral states the condition" cat fail-range ] when
  value ;

META: integrate-def
  helper ;
;

: integrate-num ( e:any var:str from:any to:any -- any any )
  "The integral of e for var from from to to by adaptive Gauss-Kronrod G7/K15: the value and an estimate of its error, both num. It stops at an absolute or relative error of 1e-10, and is E_RANGE after 200 intervals." doc
  "Calculus" category
  e _check-expr var _check-var :> v :> x
  x v _radians
  x v from v _limit to v _limit _numeric :> r
  r 0 nth r 1 nth ;

META: integrate-num
  helper ;
;

\ ---- text ops ----

: _trim ( t:str -- str )
  t [ space? ] trim-start [ space? ] trim-end ;
: _in ( t:str -- any ) t _trim sym:parse ;
: _var-in ( t:str -- str ) t _trim _check-var ;

: derivative ( x:str var:str="x" order:int[0..32]=1 -- str )
  "Differentiate an expression with respect to a variable, once or order times: x^3 gives 3*x^2 and sin(x^2) gives 2*x*cos(x^2). Every other letter is a constant. A power of 0 with the variable in its exponent (0^x) has no derivative: E_RANGE. The derivative of abs(u) holds for real u only. asin and acos have no derivative on their cuts (real arguments beyond -1 and 1): the usual formula given has there the sign of the other side of the cut. A function with no rule stays as d(f(x),x). The text is an expression such as x^2*sin(x); no implicit multiplication. A bad text is E_COERCE; an equation is E_RANGE; an expression that grows past the limits is E_LIMIT_VALUE or E_LIMIT_STEPS. With the option \"Angle unit\" (math.angle) set to deg, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad." doc
  "Calculus" category
  x _in var _var-in order calculus:deriv sym:>str ;

META: derivative
  use-when "You have a function such as x^2*sin(x) and want its derivative, or a higher derivative, as a formula." ;
  param var "The variable to differentiate with respect to." ;
  param order "How many times to differentiate." ;
  expects "An expression such as x^2*sin(x) (use * for products)" ;
  see-also antiderivative taylor ;
;

: taylor ( x:str var:str="x" point:ext{sym}="0" order:int[0..32]=6 -- str )
  "The Taylor polynomial of an expression about a point, up to the given power: exp(x) about 0 to order 3 gives 1+x+x^2/2+x^3/6. Coefficients are exact where the derivatives are. The point is a number or an expression without the variable. A function that is not analytic at the point (ln(x) at 0) is E_RANGE; a bad text is E_COERCE; high orders of large expressions may pass the limits. With the option \"Angle unit\" (math.angle) set to deg, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad." doc
  "Calculus" category
  x _in var _var-in point order calculus:taylor-of sym:>str ;

META: taylor
  use-when "You want a polynomial that approximates a function such as exp(x) or sin(x) near a point." ;
  param var "The variable of the expansion." ;
  param point "The point to expand about, such as 0, 1 or pi/2." ;
  param order "The highest power kept." ;
  expects "An expression such as exp(x)" ;
  see-also derivative ;
;

: summation ( x:str var:str="k" from:ext{sym}="1" to:ext{sym}="n" -- str )
  "The sum of an expression for a variable from one bound to another, both included: k from 1 to n gives n/2+n^2/2. Polynomial and geometric terms have closed forms, which with a symbolic bound assume to >= from - 1 and a common ratio other than 1 (a symbolic ratio with integer bounds is added term by term instead); other summands need integer bounds at most 1000 apart and are added term by term. A numeric to below from is 0. No closed form, or a bound that is not an integer, is E_RANGE; a bad text is E_COERCE. With the option \"Angle unit\" (math.angle) set to deg, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad." doc
  "Calculus" category
  x _in var _var-in from to calculus:sum-of sym:>str ;

META: summation
  use-when "You want a formula for a sum such as 1^2 + 2^2 + ... + n^2, or for a geometric series." ;
  param var "The summation variable." ;
  param from "The first value, an integer or an expression." ;
  param to "The last value, an integer or an expression such as n." ;
  expects "A summand such as k^2 or 2^k" ;
  see-also antiderivative ;
;

: antiderivative ( x:str var:str="x" -- str )
  "An antiderivative (indefinite integral, without the constant) of an expression: x*cos(x) gives cos(x)+x*sin(x). Covered: a table of elementary functions with a linear argument, one over the square root of a quadratic with number coefficients, polynomials, rational functions whose denominator splits into rational linear factors and quadratics (of degree at most 12, so a quadratic to a power of at most 6), polynomial times exp, sin, cos, sinh or cosh, polynomial times ln or atan, and exp times sin or cos. The result is checked by differentiating it. Parameters are taken to be generic: 1/(a*x+b) gives ln(a*x+b)/a, for a other than 0; x^n gives x^(n+1)/(n+1), for n other than -1; a^x gives a^x/ln(a), for a other than 0 and 1. Logarithms are complex: ln(x) stands for ln(abs(x)) up to a constant when x < 0. Nothing found is E_RANGE; a bad text is E_COERCE. With the option \"Angle unit\" (math.angle) set to deg, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad. So is an expression whose antiderivative has one, such as 1/(1+x^2)." doc
  "Calculus" category
  x _in var _var-in calculus:integrate sym:>str ;

META: antiderivative
  use-when "You want the indefinite integral of a function such as x*cos(x) or 1/(x^2-1) as a formula." ;
  param var "The variable of integration." ;
  expects "An expression such as x*cos(x) (use * for products)" ;
  see-also definite-integral derivative ;
;

: definite-integral ( x:str var:str="x" from:ext{sym}="0" to:ext{sym}="1" -- str )
  "The exact integral of an expression between two limits, through an antiderivative: x^2 from 0 to 1 gives 1/3. It is returned only when the expression is shown to be continuous on the whole interval, so 1/x from -1 to 1 is refused. Parameters are taken to be generic (a divisor such as a is not 0). Where the antiderivative is continuous only for real parameters, the value is followed by the condition: x+atan(x*a) gives a result ending in if real(a). Without an exact value the result is E_RANGE in exact mode, and the numeric value in approx mode. Infinite limits are not supported. With the option \"Angle unit\" (math.angle) set to deg, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad. In degrees an exact value is not taken from an antiderivative with such a function (1/(1+x^2)); approx mode gives the numeric value." doc
  "Calculus" category
  x _in var _var-in from to _integrate-def :> conds :> value
  value sym:>str conds len 0 > [ "  if " conds " and " join cat cat ] when ;

META: definite-integral
  use-when "You want the exact area under a function between two limits, such as sin(x) from 0 to pi." ;
  param var "The variable of integration." ;
  param from "The lower limit, a number or an expression such as pi/2." ;
  param to "The upper limit." ;
  expects "An expression such as x^2 (use * for products)" ;
  see-also numeric-integral antiderivative ;
;

: numeric-integral ( x:str var:str="x" from:ext{sym}="0" to:ext{sym}="1" -- str )
  "The integral of an expression between two limits as a decimal, by adaptive Gauss-Kronrod G7/K15 quadrature: the value on the first line and an estimate of its absolute error on the second. It works where there is no closed form, such as exp(-x^2). The estimate is not a bound: a narrow spike between the sample points can be missed. Every other variable must be absent. A divergent or wild integrand (not converged in 200 intervals) is E_RANGE, as is a value that is not real; 1/x at its zero may be E_DIV_ZERO. With the option \"Angle unit\" (math.angle) set to deg, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad." doc
  "Calculus" category
  x _in var _var-in from to calculus:integrate-num :> err :> value
  value sym:>str "\n" cat err sym:>str cat ;

META: numeric-integral
  use-when "You want a decimal value of an integral that may have no closed form, such as exp(-x^2) from 0 to 1." ;
  param var "The variable of integration." ;
  param from "The lower limit, a number or an expression such as pi/2." ;
  param to "The upper limit." ;
  expects "An expression such as exp(-x^2) (use * for products)" ;
  see-also definite-integral ;
;
