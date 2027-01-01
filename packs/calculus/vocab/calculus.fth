\ Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
\ calculus: derivatives, limits, Taylor polynomials, sums, antiderivatives, definite integrals and ordinary differential
\ equations over the expressions of the symbolic pack (MATH.md sections 7 and 8, SYMBOLIC.md S.4 and S.5 for behaviour). FL only. The rules are data: the
\ library `calculus:lib` with the sections d (derivative rules) and int (antiderivative table). A variable is independent
\ of every other variable, so d y/d x is 0. Identities that hold for real arguments only are stated where they are used.
\
\ Public text ops (str in, str out):
\   calculus:derivative        ( x:str var order -- str )
\   calculus:taylor            ( x:str var point order -- str )            point: ext{sym}
\   calculus:limit             ( x:str var point side -- str )             point: ext{sym}, oo or -oo
\   calculus:summation         ( x:str var from to -- str )               from, to: ext{sym}, to may be oo
\   calculus:antiderivative    ( x:str var -- str )
\   calculus:definite-integral ( x:str var from to -- str )               from, to: ext{sym}
\   calculus:numeric-integral  ( x:str var from to -- str )       from, to: ext{sym}; value, then error estimate
\   calculus:differential-equation         ( x:str var start -- str )      a formula
\   calculus:numeric-differential-equation ( x:str var from to start rows method -- str )  the end values, then a table
\ Words on expressions (public, marked helper, so not ops): lib, deriv, deriv-with, taylor-of, sum-of, limit-of, integrate,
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
d(log2(?u), ?x) -> d(?u, ?x)/(?u*ln(2))            # [DLMF 4.7]
d(root(?u, ?n), ?x) -> root(?u, ?n)*d(?u, ?x)/(?n*?u) if free(?n, ?x)    # the real n-th root, u not 0; [DLMF 4.7]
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

\ The rules for trig and inverse trig functions hold in radians only: with math.angle deg or grad nothing is computed for them.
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
  math:half-turn 0 > [ e var _trig-of? ] [ false ] if [
    "calculus needs the option \"Angle unit\" (math.angle) set to rad: its rules for trig and inverse trig functions hold in radians only" fail-range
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
  c [ rat:number? ] all? [ c ] [ { } ] if ;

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

\ ---- private: values of an expression at a point ----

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

\ ---- private: limits ----
\
\ An expression in the letter t_, which goes to 0 from above, as a series that also holds logarithms and exponentials: a
\ list of groups { growth terms order }. A group is exp(growth) times the sum of c t_^k over its terms { k c }, k rising,
\ with an error of the size of t_^order. The growth is a list of such terms with k <= 0 that go to infinity. In a
\ coefficient l_ stands for ln(t_) and m_ for ln(-l_); one that still holds t_ is made of sines and cosines that oscillate.

1000000 CONSTANT _exact

: _pair ( a:any b:any -- list ) { a b } ;
: _triple ( a:any b:any c:any -- list ) { a b c } ;
: _group ( growth:list terms:list order:any -- list )
  order _exact 2 div > [ _exact ] [ order ] if :> o
  { growth terms o } ;
: _few ( -- ) "more terms are needed" fail-range ;
: _no-limit ( why:str -- ) "no limit was found: " why cat fail-range ;

: _tidy ( c:any -- any ) c rat:number? [ c rat:norm ] [ c _expanded _simp ] if ;
: _plus ( a:any b:any -- any )
  a rat:number? b rat:number? and [ a b + rat:norm ] [ a sym:>sym b + _tidy ] if ;
: _times ( a:any b:any -- any )
  a rat:number? b rat:number? and [ a b * rat:norm ] [ a sym:>sym b * _tidy ] if ;

: _plain? ( e:any -- bool ) e sym:>sym _vars len 0 = ;
: _number ( e:any -- any ) e _env0 _num-at ;

\ Whether a coefficient is 0: shown, or for a number to rounding.
: _null? ( c:any -- bool )
  c rat:number? [ c 0 = ] [
    [ c _zero? ] [ drop false ] try [ true ] [
      c _plain? [ [ c _number _magnitude 0.000000000001 < ] [ drop false ] try ] [ false ] if
    ] if
  ] if ;

\ Terms in rising order below the order o, one for each power, without those that are 0.
: _gather ( terms:list o:any -- list )
  terms [ first o < ] filter [ first math:>num ] sort-by { } [
    :> t :> acc
    acc len 0 = [ false ] [ acc last first t first = ] if [
      acc 0 acc len 1 - slice t first acc last second t second _plus _pair append
    ] [ acc t append ] if
  ] reduce [ second _null? not ] filter ;

: _scaled ( terms:list c:any -- list ) terms [ :> t t first t second c _times _pair ] map ;
: _less-growth ( a:list b:list -- list ) a b -1 _scaled cat _exact _gather ;

\ The lowest power that a group may hold.
: _low ( g:list -- any ) g second len 0 > [ g second first first ] [ g 2 nth ] if ;

: _times-group ( g:list h:list n:int -- list )
  g second :> a
  h second :> b
  g _low h _low + :> low
  g 2 nth h _low + h 2 nth g _low + min _exact min :> o
  a len 0 = b len 0 = or [ low ] [ a last first b last first + ] if low n + < [ o ] [ o low n + min ] if :> cut
  a [ :> p b [ :> q p first q first + rat:norm :> k k cut < [ k p second q second _times _pair ] [ { cut 0 } ] if ] map ]
  map { } [ cat ] reduce cut _gather :> terms
  g first h first cat _exact _gather terms cut _group ;

\ The sum of groups: those with the same growth together, and none that is exactly 0.
: _add-groups ( gs:list -- list )
  gs { } [
    :> g :> acc
    acc [ first g first _less-growth len 0 = ] find :> at
    at 0 < [ acc g append ] [
      acc at nth :> h
      g 2 nth h 2 nth min :> o
      acc at h first h second g second cat o _gather o _group set-nth
    ] if
  ] reduce [ :> g g second len 0 > g 2 nth _exact < or ] filter ;

: _times-series ( a:list b:list n:int -- list )
  a [ :> g b [ g swap n _times-group ] map ] map { } [ cat ] reduce _add-groups ;


: _one ( x:any -- list ) { x } ;
: _one-term ( k:any c:any -- list ) { } k c _pair _one _exact _group _one ;
: _constant-series ( c:any -- list ) c _null? [ { } ] [ 0 c _one-term ] if ;

\ A constant coefficient to a rational power.
: _raised ( c:any r:any -- any )
  r 1 2 rat:make = [ c sym:>sym sqrt _fold _simp ] [ c sym:>sym r sym:>sym pow _fold _simp ] if ;

\ ---- signs, as t_ goes to 0 ----

: _lead-power ( a:list k:any -- list ) a first k * rat:norm a second k _raised _pair ;

\ The highest part of a call f(u), from that of u, for a u that does not go to infinity.
: _lead-call ( name:str a:list -- list )
  a first 0 > [ "its order is not known" _no-limit ] when
  a first 0 = [ 0 name "(u_)" cat sym:parse "u_" a second _env1 sym:where _fold _simp _pair ] [
    name { "sin" [ a ] "exp" [ { 0 1 } ] "cos" [ { 0 1 } ] [ "its order is not known" _no-limit { 0 0 } ] } case
  ] if ;

\ The part of the highest power of the letter in a coefficient, as { power coefficient }.
: _lead ( c:any name:str -- list )
  c name _free? [ { 0 c } ] [
    c _terms [
      _factors { 0 1 } [
        :> f :> acc
        f _base-exp :> be
        {
          [ f name _free? ] [ { 0 f } ]
          [ be first sym:>str name = ] [ { be second 1 } ]
          [ be first _shape first "add" = ] [ be first name recurse be second _lead-power ]
          [ be first _shape first "fn" = ] [
            be first _shape second be first _shape 2 nth name recurse _lead-call be second _lead-power
          ]
          [ "its order is not known" _no-limit { 0 0 } ]
        } cond :> part
        acc first part first + acc second part second _times _pair
      ] reduce
    ] map :> parts
    parts parts first first [ first max ] reduce :> top
    parts [ first top = ] filter 0 [ second _plus ] reduce :> k
    k _null? [ "terms cancel" _no-limit ] when
    top k _pair
  ] if ;

: _number-sign ( c:any -- int )
  c _plain? [ c _number ] [ 0 ] if :> v
  c _plain? not [ "the sign of " c sym:>str cat " is not known" cat _no-limit ] when
  v type "num" = [ v 0.0 > [ 1 ] [ -1 ] if ] [ "a value is not real" _no-limit 0 ] if ;

\ The sign of a coefficient: l_ goes to minus infinity and m_ to plus infinity.
: _sign ( c:any -- int )
  c "t_" _free? not [ "a sine or cosine keeps oscillating" _no-limit ] when
  c "l_" _lead :> a
  a second "m_" _lead second _number-sign a first 2 mod 0 = [ ] [ neg ] if ;

\ 1 when the growth goes to infinity, -1 when to minus infinity.
: _growth-sign ( growth:list -- int ) growth len 0 = [ 0 ] [ growth first second _sign ] if ;

\ The same for the size of a whole group, with its lowest power.
: _size-sign ( g:list -- int )
  g first 0 g _low "l_" sym:var * _pair append _exact _gather _growth-sign ;

\ The position of the group that outgrows the others.
: _dominant ( gs:list -- int )
  0 gs len range 0 [
    :> i :> best
    i best = [ best ] [ gs i nth first gs best nth first _less-growth _growth-sign 0 > [ i ] [ best ] if ] if
  ] reduce ;

\ ---- functions of a series ----

\ { main rest }: the series is main (1 + rest), main one term of one group and rest going to 0.
: _unit ( gs:list n:int -- list )
  gs _dominant :> at
  gs at nth :> d
  d second len 0 = [ _few ] when
  d second first :> t
  t second "t_" _free? not [ "a sine or cosine keeps oscillating" _no-limit ] when
  d first t _one _exact _group :> main
  d first -1 _scaled t first neg t second sym:>sym -1 pow _tidy _pair _one _exact _group _one :> inverse
  gs [ :> i :> g i at = [ d first d second 1 d second len slice d 2 nth _group ] [ g ] if ] mapi _add-groups
  inverse n _times-series :> rest
  main rest _pair ;

\ The groups with their errors as one: the group without terms that outgrows the others of that kind.
: _merged-errors ( gs:list -- list )
  gs [ :> g g second len 0 = g first len 0 > and ] filter :> errors
  errors len 2 < [ gs ] [
    gs [ :> g g second len 0 > g first len 0 = or ] filter
    errors errors _dominant nth first { } errors errors first 2 nth [ 2 nth min ] reduce _group append
  ] if ;

\ The series f(0) + f'(0) rest + ..., its coefficients by the quotation, for a rest that goes to 0.
: _compose ( rest:list f:quot n:int -- list )
  rest [ _size-sign 0 >= ] any? [ _few ] when
  rest [ first len 0 = ] filter :> own
  own len 0 = [ 3 ] [ own first _low :> v n v / math:>num ceil num>int 1 max 40 min ] if :> count
  1 count 1 + range { 0 1 _one-term 0 f call _constant-series } [
    :> k :> st
    st first rest n _times-series _merged-errors :> p
    k f call :> c
    p c _null? [ st second ] [ st second p c _constant-series n _times-series cat _add-groups _merged-errors ] if _pair
  ] reduce :> st
  st first rest n _times-series [ :> g g first { } g _low _group ] map st second cat _add-groups _merged-errors ;

: _factorial ( k:int -- int ) 1 k 1 + range 1 [ * ] reduce ;

: _binomial-of ( r:any k:int -- any )
  0 k range 1 [ :> j :> acc acc r j - * j 1 + rat:ratio ] reduce ;

\ A power that is not a small positive integer, through the main term.
: _unit-power ( gs:list r:any n:int -- list )
  gs n _unit :> u
  u first second first :> t
  r type "int" = not [
    t second "l_" _free? not [ "a root of a logarithm" _no-limit ] when
    t second _plain? [ t second _sign 0 < [ "a root of a negative value is not real" _no-limit ] when ] when
  ] when
  u first first r _scaled t first r * rat:norm t second r _raised _pair _one _exact _group _one
  u second [ r swap _binomial-of ] n _compose n _times-series ;

\ A rational power of a series.
: _power-series ( gs:list r:any n:int -- list )
  {
    [ r 0 = ] [ 0 1 _one-term ]
    [ gs len 0 = ] [ r 0 < [ "0 stands under a negative power" _no-limit ] when { } ]
    [ r type "int" = [ r 0 > r 9 < and ] [ false ] if ] [ 1 r range gs [ drop gs n _times-series ] reduce ]
    [ gs r n _unit-power ]
  } cond ;

\ Whether a coefficient that holds t_ stays bounded: sums, products and powers of sines and cosines.
: _bounded? ( c:any -- bool )
  c "t_" _free? [ true ] [
    c _shape :> s
    s first :> tag
    {
      [ tag "add" = tag "mul" = or ] [ s second recurse s 2 nth recurse and ]
      [ tag "pow" = ] [ s 2 nth _natural? [ s second recurse ] [ false ] if ]
      [ tag "fn" = ] [ s second "sin" = s second "cos" = or ]
      [ false ]
    } cond
  ] if ;

\ The limit of the coefficient at t_^0, in which l_ and m_ may stand.
: _coefficient-limit ( c:any -- list )
  c "l_" _lead :> a
  a second "m_" _lead :> b
  a first 0 = [ b first ] [ a first ] if :> k
  {
    [ k 0 = ] [ "finite" b second _tidy _pair ]
    [ k 0 < ] [ { "finite" 0 } ]
    [ "infinite" c _sign _pair ]
  } cond ;

\ The limit of a group without growth.
: _own-limit ( g:list -- list )
  g _low :> k
  {
    [ g second len 0 = ] [ g 2 nth 0 <= [ _few ] when { "finite" 0 } ]
    [ k 0 > ] [ g second [ second _bounded? ] all? [ { "finite" 0 } ] [ { "none" 0 } ] if ]
    [ g second first second "t_" _free? not ] [ { "none" 0 } ]
    [ k 0 < ] [ "infinite" g second first second _sign _pair ]
    [ g second first second _coefficient-limit ]
  } cond ;

\ The coefficient at t_^0 of the group without growth, and what is left of the series.
: _at-zero ( gs:list -- list )
  gs [ first len 0 = ] find :> at
  at 0 < [ { 0 { } } ] [
    gs at nth :> g
    g 2 nth 0 <= [ _few ] when
    g second [ first 0 = ] filter :> here
    here len 0 = [ 0 ] [ here first second ] if :> c
    c gs at g first g second [ first 0 = not ] filter g 2 nth _group set-nth _add-groups _pair
  ] if ;

\ What the series goes to: { "finite" value }, { "infinite" sign } or, where it oscillates, { "none" 0 }.
: _goes-to ( gs:list -- list )
  gs [ :> g g first len 0 > [ g _size-sign 0 > ] [ false ] if ] filter :> grown
  grown len 0 > [
    grown grown _dominant nth :> d
    d second len 0 = [ _few ] when
    "infinite" d second first second _sign _pair
  ] [
    gs [ first len 0 = ] filter :> own
    own len 0 = [ { "finite" 0 } ] [ own first _own-limit ] if
  ] if ;

\ A coefficient at t_^0 of an exponent as { p q r }: p l_ with an exact number p, a part q that goes to infinity, and a
\ part r that does not.
: _parted ( c:any -- list )
  c "m_" _free? not [ "an exponent with a logarithm of a logarithm" _no-limit ] when
  c _terms { 0 0 0 } [
    :> f :> acc
    f "l_" _free? [ acc first acc second acc 2 nth f _plus _triple ] [
      f "l_" sym:var / _tidy :> k
      {
        [ k rat:number? ] [ acc first k _plus acc second acc 2 nth _triple ]
        [ f "l_" _lead first 0 > ] [ acc first acc second f _plus acc 2 nth _triple ]
        [ acc first acc second acc 2 nth f _plus _triple ]
      } cond
    ] if
  ] reduce ;

: _exp-series ( gs:list n:int -- list )
  gs [ :> g g first len 0 > [ g _size-sign 0 > ] [ false ] if ] any? [ "an exponential of an exponential" _no-limit ] when
  gs _at-zero :> z
  z first _parted :> p
  z second [ first len 0 = ] filter :> own
  own len 0 = [ { } ] [ own first second [ first 0 < ] filter ] if :> high
  high [ second "t_" _free? not ] any? [ "a sine or cosine keeps oscillating" _no-limit ] when
  z second [ :> g g first len 0 = [ g first g second [ first 0 > ] filter g 2 nth _group ] [ g ] if ] map _add-groups :> rest
  high p second _null? [ ] [ 0 p second _pair append ] if
  p first p 2 nth sym:>sym exp _tidy _pair _one _exact _group _one
  rest [ _factorial :> f 1 f rat:ratio ] n _compose n _times-series ;

\ The logarithm of a coefficient c > 0, which holds l_ only as a power of it.
: _log-coefficient ( c:any -- any )
  c "l_" _free? [ c sym:>sym ln _fold _simp ] [
    c "l_" _lead :> a
    c a second "l_" sym:var a first pow * - _null? not a second "l_" _free? not or
    c "m_" _free? not or [ "a logarithm of a sum with logarithms" _no-limit ] when
    a second a first 2 mod 0 = [ ] [ -1 _times ] if sym:>sym ln _fold _simp a first "m_" sym:var * +
  ] if ;

: _ln-series ( gs:list n:int -- list )
  gs len 0 = [ "ln(0) has no value" _no-limit ] when
  gs n _unit :> u
  u first second first :> t
  t second _plain? [ t second _sign 0 < [ "a logarithm of a negative value is not real" _no-limit ] when ] when
  { }
  u first first 0 t first "l_" sym:var * t second _log-coefficient _plus _pair append _exact _gather
  _exact _group _one _add-groups
  u second [ :> k k 0 = [ 0 ] [ k 2 mod 0 = [ -1 ] [ 1 ] if k rat:ratio ] if ] n _compose cat _add-groups ;

\ The coefficient of u^k in atan(u), asin(u) and asinh(u) about 0.
: _odd-coefficient ( name:str k:int -- any )
  k 2 mod 0 = [ 0 ] [
    k 2 div :> j
    j 2 mod 0 = [ 1 ] [ -1 ] if :> alternate
    0 j range 1 [ :> i :> acc acc 2 i * 1 + 2 i * 2 + rat:ratio * ] reduce k rat:ratio :> c
    name { "atan" [ alternate k rat:ratio ] "asin" [ c ] [ c alternate * rat:norm ] } case
  ] if ;

\ f at a finite value c: its Taylor series there, by the derivative rules.
: _analytic ( name:str c:any rest:list n:int -- list )
  name "(u_)" cat sym:parse :> f
  rest len 0 = [ { } ] [ rest [ first len 0 = ] filter ] if :> own
  own len 0 = [ 4 ] [ own first _low :> v n v / math:>num ceil num>int 1 max 12 min ] if :> count
  0 count 2 + range { } [ drop :> acc acc acc len 0 = [ f ] [ acc last "u_" calculus:lib _d1 ] if append ] reduce :> ds
  rest [ :> k ds k ds len 1 - min nth "u_" c _value-at k _factorial sym:>sym / _tidy ] n _compose ;

\ sin and cos at a finite value c.
: _wave ( name:str c:any rest:list n:int -- list )
  c sym:>sym sin _fold _simp :> s
  c sym:>sym cos _fold _simp :> k
  name "sin" = [ s k ] [ k -1 s _times ] if :> b :> a
  rest [
    :> j
    j 2 mod 0 = [ a ] [ b ] if j 4 mod 2 < [ ] [ -1 _times ] if j _factorial sym:>sym / _tidy
  ] n _compose ;

\ Functions written with others.
: _rewritten ( name:str -- str )
  name {
    "tan" [ "sin(u_)/cos(u_)" ]
    "cot" [ "cos(u_)/sin(u_)" ]
    "sec" [ "1/cos(u_)" ]
    "csc" [ "1/sin(u_)" ]
    "sinh" [ "(exp(u_)-exp(-u_))/2" ]
    "cosh" [ "(exp(u_)+exp(-u_))/2" ]
    "tanh" [ "(exp(u_)-exp(-u_))/(exp(u_)+exp(-u_))" ]
    "coth" [ "(exp(u_)+exp(-u_))/(exp(u_)-exp(-u_))" ]
    "sech" [ "2/(exp(u_)+exp(-u_))" ]
    "csch" [ "2/(exp(u_)-exp(-u_))" ]
    "acosh" [ "ln(u_+sqrt(u_^2-1))" ]
    "atanh" [ "ln((1+u_)/(1-u_))/2" ]
    "log10" [ "ln(u_)/ln(10)" ]
    "sqrt" [ "u_^(1/2)" ]
    [ "" ]
  } case ;

: _put ( text:str u:any -- any ) text sym:parse "u_" u _env1 sym:where ;

\ An inverse function whose argument goes to infinity or to an end of its domain, written with others, or "".
: _at-edge ( name:str goes:list -- str )
  goes second :> v
  { [ v 1 = ] [ "+" ] [ v -1 = ] [ "-" ] [ v 0 = ] [ "0" ] [ "" ] } cond :> sign
  name " " cat goes first cat sign cat {
    "atan infinite+" [ "pi/2-atan(1/u_)" ]
    "atan infinite-" [ "-pi/2-atan(1/u_)" ]
    "asinh infinite+" [ "ln(u_+sqrt(u_^2+1))" ]
    "asinh infinite-" [ "-ln(sqrt(u_^2+1)-u_)" ]
    "acos finite0" [ "pi/2-asin(u_)" ]
    "acos finite+" [ "2*asin(sqrt((1-u_)/2))" ]
    "acos finite-" [ "pi-2*asin(sqrt((1+u_)/2))" ]
    "asin finite+" [ "pi/2-2*asin(sqrt((1-u_)/2))" ]
    "asin finite-" [ "2*asin(sqrt((1+u_)/2))-pi/2" ]
    [ "" ]
  } case ;

: _absolute ( gs:list -- list )
  gs len 0 = [ gs ] [
    gs gs _dominant nth :> d
    d second len 0 = [ _few ] when
    d second first second _sign 0 > [ gs ] [ gs [ :> g g first g second -1 _scaled g 2 nth _group ] map ] if
  ] if ;

\ u^k; `rec` gives the series of an expression.
: _series-of-power ( u:any k:any n:int rec:quot -- list )
  k _simp :> k2
  k2 rat:number? [ u rec call k2 rat:norm n _power-series ] [
    k2 rec call u _simp rec call n _ln-series n _times-series n _exp-series
  ] if ;

\ A function that has no other form, of the series gs of its argument; e is the whole call.
: _series-of-value ( name:str e:any u:any gs:list n:int rec:quot -- list )
  gs _goes-to :> goes
  goes first "none" = [ "a sine or cosine keeps oscillating" _no-limit ] when
  name "sin" = name "cos" = or :> wave
  name goes _at-edge :> edge
  {
    [ wave goes first "infinite" = and ] [ 0 e _one-term ]
    [ edge len 0 > ] [ edge u _put rec call ]
    [ goes first "infinite" = ] [ name " of a value without bound" cat _no-limit { } ]
    [ wave ] [ name gs _at-zero first gs _at-zero second n _wave ]
    [ gs _at-zero first _null? { "atan" "asin" "asinh" } name contains? and ] [ gs [ name swap _odd-coefficient ] n _compose ]
    [ name gs _at-zero first gs _at-zero second n _analytic ]
  } cond ;

: _series-of-call ( name:str e:any u:any n:int rec:quot -- list )
  name _rewritten :> other
  other len 0 > [ other u _put rec call ] [
    u rec call :> gs
    {
      [ name "exp" = ] [ gs n _exp-series ]
      [ name "ln" = ] [ gs n _ln-series ]
      [ name "abs" = ] [ gs _absolute ]
      [ name e u gs n rec _series-of-value ]
    } cond
  ] if ;

\ The series of an expression in t_, to n powers beyond the lowest one.
: _series ( e:any n:int -- list )
  e "t_" _free? [ e _tidy _constant-series ] [
    e _shape :> s
    s first :> tag
    [ n recurse ] :> rec
    {
      [ tag "add" = ] [ e _terms [ rec call ] map { } [ cat ] reduce _add-groups ]
      [ tag "mul" = ] [ e _factors [ rec call ] map 0 1 _one-term [ n _times-series ] reduce ]
      [ tag "pow" = ] [ s second s 2 nth n rec _series-of-power ]
      [ tag "fn" = ] [ s second e s 2 nth n rec _series-of-call ]
      [ e sym:>str "t_" = ] [ 1 1 _one-term ]
      [ e sym:>str " has no series" cat _no-limit { } ]
    } cond
  ] if ;

\ The limit of e as t_ goes to 0 from above, with more and more terms.
: _limit-of ( e:any -- list )
  { 3 7 13 } { } [
    :> n :> got
    got len 0 > [ got ] [
      [ e n _series _goes-to ] [
        "message" get :> why
        why "more terms are needed" index-of 0 < n 13 = or [ why fail-range ] when { }
      ] try
    ] if
  ] reduce ;

\ ---- the limit at a point ----

\ 1 for oo, inf or infinity, -1 for the same with a minus sign, else 0.
: _infinite-sign ( v:any -- int )
  { "oo" "inf" "infinity" } :> names
  v sym:>str :> t
  {
    [ names t contains? ] [ 1 ]
    [ t "-" starts-with? [ names t 1 t len slice contains? ] [ false ] if ] [ -1 ]
    [ 0 ]
  } cond ;

\ The point of a one-sided limit in terms of t_; dir is 1 from above and -1 from below.
: _approach ( at:any dir:int -- any )
  "t_" sym:var :> t
  at _infinite-sign :> s
  s 0 = [ at sym:>sym t dir * + ] [ s sym:>sym t / ] if ;

\ Whether the values of e near the limit speak for it, as far as they can be computed: a finite limit is met or
\ approached, and values without bound grow with the right sign.
: _plausible? ( e:any goes:list -- bool )
  { 0.01 0.001 0.0001 0.00001 0.000001 } [ :> t [ e "t_" t _env1 _num-at ] [ drop false ] try ] map
  [ type "num" = ] filter :> vs
  vs len 2 < [ true ] [
    goes first "finite" = [
      goes second _number :> v
      vs [ v - _magnitude ] map :> errs
      errs last errs first <= errs [ 0.001 1.0 v _magnitude + * < ] any? or
    ] [
      vs last abs vs first abs >= vs last goes second int>num * 0.0 > and
    ] if
  ] if ;

: _one-sided ( f:any var:str at:any dir:int -- list )
  f var at dir _approach _env1 sym:where _simp sym:>sym :> e
  e _limit-of :> goes
  goes first "none" = [ "the expression keeps oscillating" _no-limit ] when
  goes first "finite" = [ goes second _plain? ] [ true ] if e _vars [ "t_" = ] all? and
  [ e goes _plausible? not [ "the values near the point do not agree with the one found" _no-limit ] when ] when
  goes first "finite" = [ "finite" goes second _tidy _pair ] [ goes ] if ;

: _goes-text ( goes:list -- str )
  goes first "finite" = [ goes second sym:>str ] [ goes second 0 > [ "oo" ] [ "-oo" ] if ] if ;

\ { limit "" }, or { { } reason }.
: _side-result ( f:any var:str at:any dir:int -- list )
  [ f var at dir _one-sided "" _pair ] [ "message" get :> why { } why _pair ] try ;

: _same-limit? ( a:list b:list -- bool )
  {
    [ a first b first = not ] [ false ]
    [ a first "finite" = ] [ a second sym:>sym b second - _null? ]
    [ a second b second = ]
  } cond ;

\ The limit from both sides. A side on which the expression is not real does not count.
: _two-sided ( f:any var:str at:any -- list )
  f var at 1 _side-result :> above
  f var at -1 _side-result :> below
  above first len 0 > :> a?
  below first len 0 > :> b?
  {
    [ a? b? and ] [
      above first below first _same-limit? not [
        "the two sides differ: " below first _goes-text cat " from the left and " cat above first _goes-text cat
        " from the right" cat fail-range
      ] when
      above first
    ]
    [ a? [ below second "not real" index-of 0 >= ] [ false ] if ] [ above first ]
    [ b? [ above second "not real" index-of 0 >= ] [ false ] if ] [ below first ]
    [ a? [ below ] [ above ] if second fail-range { } ]
  } cond ;

: _limit-at ( f:any var:str at:any side:str -- list )
  at var _free? not [ "the point cannot hold the variable" fail-range ] when
  f _simp sym:>sym :> g
  {
    [ at _infinite-sign 0 = not ] [ g var at 1 _one-sided ]
    [ side "both" = ] [ g var at _two-sided ]
    [ g var at side "left" = [ -1 ] [ 1 ] if _one-sided ]
  } cond ;

\ The real part of a value that is real to rounding, else false.
: _real ( v:any -- any )
  v type "num" = [ v ] [ v math:im math:>num abs 0.000000000001 < [ v math:re math:>num ] [ false ] if ] if ;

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

\ { value, error estimate }, from the intervals given and at most 200 more.
: _refine ( first:list f:any var:str -- list )
    first
    [ dup _converged? not over len first len 199 + < and ]
    [ f var _bisect-worst ]
    while
    :> parts
    parts _converged? [ parts _totals ] [
      "the numeric integral did not converge in 200 intervals (the integrand may be singular or oscillate): estimate "
      parts _totals 0 nth value:to-text cat " with error " cat parts _totals 1 nth value:to-text cat fail-range { }
    ] if ;

\ Where a function whose argument is u, a polynomial of degree 1 or 2, may have a narrow peak: { centre width } pairs.
: _peaks-of ( u:any var:str -- list )
  u var _coeffs [ :> x [ x _number _real ] [ drop false ] try ] map :> c
  c [ type "num" = ] all? c len 2 = c len 3 = or and [
    c last abs :> a
    c len 2 = [ { c first neg c second / 1.0 a / } _one ] [
      c second neg 2.0 c 2 nth * / :> v
      { v 1.0 a sqrt / } _one
      c first c second c second * 4.0 c 2 nth * / - abs c 2 nth abs / sqrt :> w
      w 0.0 > [ { v w } append ] when
    ] if
  ] [ { } ] if ;

: _peaks ( e:any var:str -- list )
  e var _free? [ { } ] [
    e _shape :> s
    s first :> tag
    {
      [ tag "add" = tag "mul" = or ] [ s second var recurse s 2 nth var recurse cat ]
      [ tag "pow" = ] [
        s second var _peaks-of s 2 nth var _peaks-of cat s second var recurse s 2 nth var recurse cat cat
      ]
      [ tag "fn" = ] [ s 2 nth var _peaks-of s 2 nth var recurse cat ]
      [ { } ]
    } cond
  ] if ;

\ The points at which [a, b] is cut to look for peaks: about the centres, at powers of 10 and at even steps.
: _cuts ( f:any var:str a:num b:num -- list )
  f var _peaks :> ps
  ps 0 ps len 4 min slice [
    :> p { 0.0 1.0 -1.0 4.0 -4.0 15.0 -15.0 60.0 -60.0 } [ p second * p first + ] map
  ] map { } [ cat ] reduce
  { 0.0 0.1 1.0 10.0 100.0 1000.0 10000.0 -0.1 -1.0 -10.0 -100.0 -1000.0 -10000.0 } cat
  1 8 range [ int>num 8.0 / b a - * a + ] map cat
  a b min :> lo
  a b max :> hi
  hi lo - 0.000000000001 * :> gap
  [ :> x x lo - gap > hi x - gap > and ] filter [ ] sort-by
  { } [ :> x :> acc acc len 0 = [ true ] [ x acc last - gap > ] if [ acc x append ] [ acc ] if ] reduce ;

\ The integral over [a, b], checked against one pass over many small intervals: where the two disagree a peak was
\ missed, and the small intervals are refined instead.
: _quadrature ( f:any var:str a:num b:num -- list )
  a b = [ { 0.0 0.0 } ] [
    { f var a b _gk15 } f var _refine :> whole
    { a } f var a b _cuts a b > [ rev ] when cat b append :> xs
    [ 1 xs len range [ :> i f var xs i 1 - nth xs i nth _gk15 ] map ] [ drop { } ] try :> parts
    parts len 0 = [ whole ] [
      parts _totals :> t
      t first whole first - abs t second whole second + 0.0000001 t first abs * + 0.000000000001 + <= [ whole ] [
        parts f var _refine
      ] if
    ] if
  ] if ;

: _infinity? ( v:any -- bool ) v sym:>sym _vars [ { "inf" "infinity" "oo" } swap contains? ] any? ;

\ A bound of an integral: an expression, or oo or -oo.
: _bound-of ( t:any var:str -- any )
  t _fold :> v
  v _infinity? v _infinite-sign 0 = and [ "write an infinite limit as oo or -oo" fail-range ] when
  v var _free? [ v ] [ "a limit or point cannot hold the variable" fail-range 0 ] if ;

: _limit ( t:any var:str -- any )
  t _fold :> v
  v _infinity? [ "a point at infinity is not supported here" fail-range ] when
  v var _free? [ v ] [ "a limit or point cannot hold the variable" fail-range 0 ] if ;

: _check-integrand ( f:any var:str -- )
  f _vars [ var = not ] filter :> other
  other len 0 = [ ] [ "numeric integration needs values for every variable but " var cat ": " cat other ", " join cat
    fail-range ] if ;

\ The least power 2^-k, down to 2^-60, before the first at which g has no value because a part of it overflows.
: _reach ( g:any var:str -- num )
  { 1.0 false }
  [
    :> st
    st first 2.0 / :> t
    st second t 0.000000000000000001 < or [ st false ] [
      [ g var t _f-at drop true ] [ drop false ] try [ { t false } true ] [ { st first true } true ] if
    ] if
  ] loop :> st
  st second [ st first ] [ 0.0 ] if ;

\ The part of an integral from far (a positive integer) to infinity on the side of the sign, with x = sign far/t. Where
\ exp overflows for a small t, the part below it is left out if it goes to 0 and is nothing beside rounding.
: _tail ( f:any var:str sign:int far:int -- list )
  var sym:var :> t
  f var sign far * t / _env1 sym:where far * t t * / :> g
  g var _reach :> from
  from 0.0 > [
    g var from _f-at abs from * 0.0000000000001 > [ true ] [
      [ g var 0 1 _one-sided ] [ drop { "none" 0 } ] try :> goes
      goes first "finite" = [ goes second _null? not ] [ true ] if
    ] if [ "the integrand grows past the largest number" fail-range ] when
  ] when
  g var from 1.0 _quadrature ;

\ A distance beyond the peaks and both bounds.
: _far ( f:any var:str bounds:list -- int )
  bounds [ _infinite-sign 0 = ] filter [ "a limit" _real-num abs 2.0 * ] map
  f var _peaks [ :> p p first abs p second 60.0 * + ] map cat
  10.0 [ max ] reduce 1000000000.0 min ceil num>int ;

: _add-parts ( a:list b:list -- list ) { a first b first + a second b second + } ;

: _improper ( f:any var:str lo:any hi:any -- list )
  f var lo hi _pair _far :> far
  lo _infinite-sign 0 = [ lo "the lower limit" _real-num ] [ far int>num neg ] if :> a
  hi _infinite-sign 0 = [ hi "the upper limit" _real-num ] [ far int>num ] if :> b
  f var a b _quadrature
  lo _infinite-sign 0 = [ ] [ f var -1 far _tail _add-parts ] if
  hi _infinite-sign 0 = [ ] [ f var 1 far _tail _add-parts ] if ;

\ Whether the bounds are infinite the wrong way round, as from oo to 0; equal infinite ones are refused.
: _backwards? ( lo:any hi:any -- bool )
  lo _infinite-sign :> p
  hi _infinite-sign :> q
  p q = p 0 = not and [ "both limits are the same infinity" fail-range ] when
  p 0 > q 0 < or ;

: _numeric ( f:any var:str lo:any hi:any -- list )
  f var _check-integrand
  {
    [ lo _infinite-sign 0 = hi _infinite-sign 0 = and ] [
      f var lo "the lower limit" _real-num hi "the upper limit" _real-num _quadrature
    ]
    [ lo hi _backwards? ] [ f var hi lo _improper dup first neg swap second _pair ]
    [ f var lo hi _improper ]
  } cond ;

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
  v rat:number? [ v ] [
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
        ] [ { value conds util:distinct } ] if
      ] if
    ] [ { } ] if
  ] [ drop { } ] try ;

\ ---- private: exact integrals to infinity ----

\ The exponent when f is exp(u) or e^u, as a list, else an empty list.
: _exponent-of ( f:any -- list )
  f _shape :> s
  {
    [ s first "fn" = ] [ s second "exp" = [ { s 2 nth } ] [ { } ] if ]
    [ s first "pow" = ] [ s second sym:>str "e" = [ { s 2 nth } ] [ { } ] if ]
    [ { } ]
  } cond ;

\ The integral of u^k exp(-a u^2) for a > 0: over the whole line, or from 0 to infinity when half is true.
: _moment ( k:int a:any half:bool -- any )
  k 2 mod 1 = [
    half [ k 2 div _factorial 2 a k 2 div 1 + pow * rat:ratio ] [ 0 ] if
  ] [
    0 k 2 div range 1 [ :> j :> acc acc 2 j * 1 + * 2 a * rat:ratio ] reduce half [ 2 rat:ratio ] when
    "pi" sym:parse a / sqrt *
  ] if ;

\ A polynomial times exp of a quadratic, over the whole line or from the centre outwards, as a list of the value.
: _gaussian ( f:any var:str lo:any hi:any -- list )
  f _simp sym:>sym _factors :> fs
  fs [ var _free? ] filter _product :> k
  fs [ var _free? not ] filter :> hs
  hs [ _exponent-of len 0 > ] filter :> es
  hs [ _exponent-of len 0 = ] filter _product sym:>sym var _exact-poly :> p
  es len 0 = [ { } ] [ es [ _exponent-of first ] map 0 [ + ] reduce sym:>sym var _exact-poly ] if :> q
  q len 3 = p len 0 > and [ q 2 nth 0 < ] [ false ] if [
    -1 q 2 nth * :> a
    q second 2 a * rat:ratio :> v
    q first q second q second * 4 a * rat:ratio + sym:>sym exp _fold k * :> scale
    p var sym:from-coeffs sym:>sym var var sym:var v + _env1 sym:where var _exact-poly :> c
    lo _infinite-sign 0 = [ lo sym:>sym v - _zero? ] [ false ] if :> right
    hi _infinite-sign 0 = [ hi sym:>sym v - _zero? ] [ false ] if :> left
    lo _infinite-sign 0 = hi _infinite-sign 0 = or :> half
    half right left or not and [ { } ] [
      c [ :> j :> x x 0 = [ 0 ] [ x j a half _moment * left j 2 mod 1 = and [ -1 * ] when ] if ] mapi _sum-list
      scale * _tidy _one
    ] if
  ] [ { } ] if ;

\ The value of an antiderivative at a bound: its limit there.
: _end-value ( big:any var:str at:any dir:int -- any )
  at _infinite-sign 0 = [ big var at _env1 sym:eval ] [
    big var at "both" _limit-at :> goes
    goes first "finite" = [ goes second ] [ "the integral diverges" fail-range 0 ] if
  ] if ;

\ An integral with an infinite limit through the antiderivative, as { value conditions } or an empty list. For a
\ function that must be shown continuous a million stands for infinity.
: _exact-improper ( f:any var:str lo:any hi:any rules:ext{symlib} -- list )
  f var lo hi _gaussian :> known
  known len 0 > [ { known first { } } ] [
    f _simp sym:>sym :> g
    lo _infinite-sign 0 = [ lo false _bound ] [ -1000000 ] if :> a
    hi _infinite-sign 0 = [ hi true _bound ] [ 1000000 ] if :> b
    g _vars [ var = not ] any? not [ g var a b _continuous ] [ false ] if [
      g var rules _integrate var a b _real-logs :> fixed
      fixed len 0 = [ { } ] [
        fixed first var hi 1 _end-value fixed first var lo -1 _end-value - _tidy :> value
        [ g var lo hi _improper first value math:>num _close? ] [ drop true ] try [ value { } _pair ] [ { } ] if
      ] if
    ] [ { } ] if
  ] if ;

\ The same with the bounds in order. "the integral diverges" is an answer; any other error means that no value was found.
: _improper-value ( f:any var:str lo:any hi:any rules:ext{symlib} -- list )
  lo hi _backwards? :> back
  back [ hi lo ] [ lo hi ] if :> q :> p
  [ f var p q rules _exact-improper ] [
    "message" get :> why
    why "diverges" index-of 0 >= [ why fail-range ] when { }
  ] try :> r
  back r len 0 > and [ r first -1 _times r second _pair ] [ r ] if ;

\ The value of a definite integral and the conditions under which it holds.
: _definite ( f:any var:str a:any b:any rules:ext{symlib} -- any list )
  a var _bound-of :> av
  b var _bound-of :> bv
  av _infinite-sign 0 = bv _infinite-sign 0 = and
  [ f var av bv rules _exact-definite ] [ f var av bv rules _improper-value ] if :> r
  { f av bv } var _others [ { "oo" "inf" "infinity" } swap contains? not ] filter :> others
  {
    [ r len 0 > ] [ r 0 nth r 1 nth ]
    [ math:mode "approx" = ] [ f var av bv _numeric 0 nth { } ]
    [
      "no exact value: the antiderivative was not found or is not shown valid on the interval; "
      others var _advice cat others len 0 = [ " or set the option \"Exact or approximate\" (math.mode) to approx" cat ] when
      math:half-turn 0 > [
        " (with the option \"Angle unit\" (math.angle) set to " math:angle cat " no antiderivative with a trig function is used: set it to rad for one)" cat cat
      ] when fail-range 0 { }
    ]
  } cond ;

\ ---- private: Taylor polynomials ----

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
    c len 2 = [ c [ rat:number? ] all? ] [ false ] if [ c 1 nth 0 > ] [ false ] if [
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

: _finite-sum ( f:any var:str lo:any hi:any -- any )
  lo type "int" = hi type "int" = and :> numeric
  lo rat:number? lo type "int" = not and hi rat:number? hi type "int" = not and or lo type "num" = or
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

\ A sum to infinity is the limit of its closed form.
: _infinite-sum ( f:any var:str lo:any -- any )
  f var lo "n_" sym:var _finite-sum "n_" "oo" sym:parse "both" _limit-at :> goes
  goes first "finite" = [ goes second ] [ "the sum diverges" fail-range 0 ] if ;

: _sum ( f:any var:str from:any to:any -- any )
  from var _sum-bound :> lo
  to var _sum-bound :> hi
  lo _infinity? [ "a sum starts at a finite number" fail-range ] when
  hi _infinite-sign 0 > [ f var lo _infinite-sum ] [
    hi _infinity? [ "write an infinite bound as oo" fail-range ] when
    f var lo hi _finite-sum
  ] if ;

\ ---- private: differential equations, reading ----

: _name-char? ( c:int -- bool )
  c 97 122 between? c 65 90 between? or c 48 57 between? or c 95 = or ;

\ The name at the end of a text.
: _last-name ( t:str -- str )
  t str>codes rev :> cs
  cs [ _name-char? not ] find :> at
  cs 0 at 0 < [ cs len ] [ at ] if slice rev codes>str ;

: _primes ( k:int -- str ) 0 k range "" [ drop "'" cat ] reduce ;
\ The letter for the derivative of order k of a function.
: _derived ( name:str k:int -- str ) k 0 = [ name ] [ "d" k int>str cat "_" cat name cat ] if ;
: _label ( name:str k:int -- str ) name k _primes cat ;

\ { text found }: name'' written as the letter d2_name, and { name order } of each.
: _unprimed ( t:str -- list )
  { 5 4 3 2 1 } t { } _pair [
    :> k :> acc
    acc first k _primes split :> parts
    parts len 1 = [ acc ] [
      0 parts len 1 - range [ parts swap nth _last-name ] map :> names
      names [ len 0 = ] any? [ "a ' must follow the name of a function, as in y'" fail-range ] when
      parts [
        :> i :> p
        i names len < [ names i nth :> n p 0 p len n len - slice n k _derived cat ] [ p ] if
      ] mapi "" [ cat ] reduce
      acc second names [ k _pair ] map cat _pair
    ] if
  ] reduce ;

: _sides ( t:str -- list )
  t "=" split [ util:trim-space ] map :> s
  s len 2 = s [ len 0 > ] all? and [ s ] [ "write each equation with one =, such as y' = x*y" fail-range { } ] if ;

: _over ( a:any b:any -- any )
  a _fold b _fold :> q :> p
  p rat:number? q rat:number? and [ p q rat:ratio ] [ p q / ] if ;

\ One equation: { name order right }, solved for its highest derivative, which must stand in it linearly.
: _equation-in ( t:str -- list )
  t "=" index-of 0 < t "'" index-of 0 < and [ "y' = " t cat ] [ t ] if _unprimed :> u
  u second :> ds
  ds len 0 = [ "there is no derivative in " t cat ": write one as y'" cat fail-range ] when
  ds ds first second [ second max ] reduce :> top
  ds [ second top = ] filter [ first ] map util:distinct :> names
  names len 1 > [ "an equation has two highest derivatives: solve it for one of them" fail-range ] when
  u first _sides [ sym:parse ] map :> s
  names first top _derived :> d
  s first s second - d _coeffs :> c
  c len 2 = [ c [ d _free? ] all? ] [ false ] if not [
    "the highest derivative " names first top _label cat " must stand in the equation as a plain factor" cat fail-range
  ] when
  names first top c first sym:>sym neg c second _over _simp sym:>sym _triple ;

: _number-in ( t:any what:str -- num ) t _env0 _num-at what _real-num ;

\ ---- private: differential equations, numeric ----

\ A decimal to 8 digits.
: _short ( x:num -- str )
  x 0.0 = [ "0" ] [
    7.0 x abs ln 2.302585092994046 / floor - :> k
    k abs 300.0 > [ x ] [ k 0.0 >= [ x 10.0 k fpow * round 10.0 k fpow / ] [ x 10.0 k neg fpow / round 10.0 k neg fpow * ] if ] if
    value:to-text :> t
    t ".0" ends-with? [ t 0 t len 2 - slice ] [ t ] if
  ] if ;

\ The components of the state: { name order } of each function and its derivatives below the highest.
: _components ( eqs:list -- list )
  eqs [ :> q 0 q second range [ :> k q first k _pair ] map ] map { } [ cat ] reduce ;

\ The values at the start, in the order of the components, or as name=value.
: _start-values ( t:str comps:list -- list )
  comps [ :> c c first c second _label ] map :> labels
  t "\n" split "," join ";" split "," join "," split [ util:trim-space ] map [ len 0 > ] filter :> items
  items len labels len = not [ "give " labels len int>str cat " start values: for " cat labels ", " join cat fail-range ] when
  items [
    :> i :> item
    item "=" index-of :> at
    at 0 < [ i item sym:parse labels i nth _number-in _pair ] [
      item 0 at slice "(" split first util:trim-space :> name
      labels [ name = ] find :> where
      where 0 < [ "there is no start value " name cat ": give " cat labels ", " join cat fail-range ] when
      where item at 1 + item len slice sym:parse name _number-in _pair
    ] if
  ] mapi [ first ] sort-by :> pairs
  pairs [ first ] map util:distinct len labels len = not [ "a start value is given twice" fail-range ] when
  pairs [ second ] map ;

\ The slopes of the state ys at t. eqs is as _equation-in gives it.
: _state-env ( names:list var:str t:num ys:list -- record )
  0 names len range { } >record var t put [ :> i :> acc acc names i nth ys i nth put ] reduce ;

: _slopes ( eqs:list names:list var:str t:num ys:list -- list )
  names var t ys _state-env :> env
  eqs [
    :> q
    1 q second range [ :> k env q first k _derived get ] map
    q 2 nth env _num-at :> v
    v type "num" = not [ "the right side is not real" fail-range ] when
    v append
  ] map { } [ cat ] reduce ;

\ The coefficients of Dormand and Prince's method of order 5 with an estimate of order 4: { node weights } of each stage,
\ and the weights of the error.
: _stages ( -- list )
  { { 0.2 { 0.2 } }
    { 0.3 { 0.075 0.225 } }
    { 0.8 { 0.9777777777777777 -3.7333333333333334 3.5555555555555554 } }
    { 0.8888888888888888 { 2.9525986892242035 -11.595793324188385 9.822892851699436 -0.2908093278463649 } }
    { 1.0 { 2.8462752525252526 -10.757575757575758 8.906422717743472 0.2784090909090909 -0.2735313036020583 } }
    { 1.0 { 0.09114583333333333 0.0 0.44923629829290207 0.6510416666666666 -0.322376179245283 0.13095238095238096 } } } ;

: _error-weights ( -- list )
  { 0.0012326388888888888 0.0 -0.0042527702905061394 0.03697916666666667 -0.05086379716981132 0.0419047619047619 -0.025 } ;

: _mix ( ks:list ws:list i:int -- num )
  0 ws len range 0.0 [ :> j :> acc acc ks j nth i nth ws j nth * + ] reduce ;

\ One step of size h from t with the slopes k1 there: { state slopes error }, the error relative to the tolerance.
: _step-ode ( f:quot t:num ys:list k1:list h:num -- list )
  _stages { ys { k1 } } [
    :> st :> acc
    acc second :> ks
    ys [ :> i :> y y h ks st second i _mix * + ] mapi :> at
    at ks t h st first * + at f call append _pair
  ] reduce :> out
  out first :> next
  out second :> ks
  ys [
    :> i :> y
    h ks _error-weights i _mix * abs 0.000000000001 0.0000000001 y abs next i nth abs max * + /
  ] mapi 0.0 [ max ] reduce :> err
  next ks last err _triple ;

\ The run is { t state slopes h count }. One accepted step towards the point goal, or a smaller step to try.
: _advance ( f:quot run:list goal:num -- list )
  run first :> t
  run 3 nth :> h
  goal t - :> left
  h abs left abs >= :> last?
  last? [ left ] [ h ] if :> step
  [ f t run second run 2 nth step _step-ode ] [ drop { { } { } 1000000.0 } ] try :> r
  r 2 nth :> err
  err 0.0 = [ 5.0 ] [ 0.9 err -0.2 fpow * 0.2 max 5.0 min ] if :> factor
  run 4 nth 1 + :> count
  err 1.0 <= [
    last? [ goal ] [ t step + ] if :> t2
    last? factor 1.0 >= and [ h ] [ step factor * ] if :> h2
    { t2 r first r second h2 count }
  ] [ { t run second run 2 nth step factor * count } ] if ;

: _stuck ( var:str t:num why:str -- )
  "the solution stopped at " var cat " = " cat t _short cat ": " cat why cat fail-range ;

: _to-point ( f:quot run:list goal:num var:str -- list )
  run [
    :> now
    now first goal = [ now false ] [
      now 4 nth 6000 >= [ var now first "too many steps, so it may be stiff (try the method stiff) or oscillate fast" _stuck ] when
      now 3 nth abs now first abs goal abs max 1.0e-6 max 1.0e-13 * < [
        var now first "it seems to grow without bound there, or the equation has no value" _stuck
      ] when
      f now goal _advance true
    ] if
  ] loop ;

\ ---- private: differential equations, numeric, stiff ----
\
\ Extrapolation of the linearly implicit Euler method (Deuflhard; Hairer and Wanner, Solving Ordinary Differential
\ Equations II, section IV.9). A step H is taken 8 times over, in 1, 2, ... 8 parts h = H/m, each part solving
\ (I - h J) (z2 - z) = h f(t2, z) with the Jacobian J of the start. The 8 results have an error that is a series in h, so
\ one weighted sum of them is of order 8, and the sum without the first, of order 7, gives the error.

: _weights-8 ( -- list )
  { -0.0001984126984126984 0.17777777777777778 -9.1125 113.77777777777777 -542.5347222222222 1166.4 -1143.8097222222223 416.1015873015873 } ;

: _weights-7 ( -- list )
  { 0.0 0.08888888888888889 -6.075 85.33333333333333 -434.02777777777777 972.0 -980.4083333333333 364.0888888888889 } ;

\ The rows of the Jacobian as formulas, or { } with angles in degrees. A function without a rule leaves a formula with no value.
: _jacobian ( eqs:list names:list -- list )
  math:half-turn 0 > [ { } ] [
    [
      eqs [
        :> q
        1 q second range [ :> k names [ q first k _derived = [ 1.0 ] [ 0.0 ] if ] map ] map
        names [ :> n q 2 nth n _free? [ 0.0 ] [ q 2 nth n calculus:lib _d1 ] if ] map append
      ] map { } [ cat ] reduce
    ] [ drop { } ] try
  ] if ;

: _real-cell ( v:any -- num ) v math:>num :> n n type "num" = [ n ] [ "the slope is not real" fail-range ] if ;

: _jacobian-at ( rows:list env:record -- any )
  rows [ [ :> e e type "num" = [ e ] [ e env _num-at _real-cell ] if ] map ] map matrix:from-list ;

\ The same by differences: each component moved a little in turn.
: _jacobian-near ( f:quot t:num ys:list slopes:list -- any )
  ys [
    :> i :> y
    y 1.0e-16 y abs 0.00001 max * sqrt + :> moved
    t ys i moved set-nth f call :> there
    there [ :> k :> s s slopes k nth - moved y - / ] mapi
  ] mapi matrix:from-list matrix:transpose ;

\ The slopes as _slopes gives them, from one formula for each component; in the inner loop every word counts.
: _formulas ( eqs:list -- list )
  eqs [ :> q 1 q second range [ :> k q first k _derived sym:var ] map q 2 nth append ] map { } [ cat ] reduce ;

: _quick-slopes ( formulas:list names:list var:str t:num ys:list -- list )
  ys [ { } swap names swap nth append swap append ] mapi >record var t put :> env
  formulas [ env sym:eval math:>num ] map ;

\ One of the 8 results: the step h from t in m parts.
: _implicit-euler ( f:quot t:num start:any eye:any jac:any h:num m:int -- list )
  h m int>num / :> part
  eye jac part * - matrix:inv part * :> g
  1 m 1 + range start [
    :> i :> z
    z g t i int>num part * + z matrix:to-list f call matrix:from-list * +
  ] reduce matrix:to-list ;

\ { state error }, the error relative to the tolerance.
: _stiff-step ( f:quot t:num ys:list jac:any h:num -- list )
  ys matrix:from-list :> start
  ys len matrix:identity :> eye
  1 9 range [ :> m f t start eye jac h m _implicit-euler ] map matrix:from-list matrix:transpose :> results
  results _weights-8 matrix:from-list * matrix:to-list :> next
  results _weights-7 matrix:from-list * matrix:to-list :> lower
  next [ type "num" = ] all? not [ "the solution is not real" fail-range ] when
  ys [
    :> i :> y
    next i nth :> z
    z lower i nth - abs 1.0e-12 1.0e-9 y abs z abs max * + /
  ] mapi 0.0 [ max ] reduce :> err
  next err _pair ;

\ The run is { t state jacobian h count }; the Jacobian is { } after a step, and kept after one that is tried again.
: _stiff-advance ( f:quot jac-at:quot run:list goal:num -- list )
  run first :> t
  run second :> ys
  run 2 nth :> kept
  kept type "list" = [ t ys jac-at call ] [ kept ] if :> jac
  goal t - :> left
  run 3 nth :> h
  h abs left abs >= :> last?
  last? [ left ] [ h ] if :> step
  [ f t ys jac step _stiff-step ] [ drop { } 1000000000.0 _pair ] try :> r
  r second :> err
  err 0.0 = [ 5.0 ] [ 0.85 err -0.125 fpow * 0.1 max 5.0 min ] if :> factor
  run 4 nth 1 + :> count
  err 1.0 <= [
    { last? [ goal ] [ t step + ] if r first { } last? factor 1.0 >= and [ h ] [ step factor * ] if count }
  ] [ { t ys jac step factor * count } ] if ;

: _stiff-to-point ( f:quot jac-at:quot run:list goal:num var:str -- list )
  run [
    :> now
    now first goal = [ now false ] [
      now 4 nth 3000 >= [ var now first "too many steps: the solution changes too fast" _stuck ] when
      now 3 nth abs now first abs 1.0e-13 * goal abs 1.0e-25 * max 1.0e-290 max < [
        var now first "it seems to grow without bound there, or the equation has no value" _stuck
      ] when
      f jac-at now goal _stiff-advance true
    ] if
  ] loop ;

\ The states at the ends of equal parts of [a, b], as { t state } rows from a to b.
: _solve-numeric ( eqs:list var:str a:num b:num ys:list parts:int stiff:bool -- list )
  eqs _components [ :> c c first c second _derived ] map :> names
  [ :> at :> t eqs names var t at _slopes ] :> f
  [ a ys f call ] [ "message" get "the equations have no value at the start: " swap cat fail-range { } ] try :> k1
  k1 0.0 [ abs max ] reduce :> top
  b a - 100.0 / :> h0
  stiff [ h0 abs 0.00000001 * ] [ 1.0e-6 ] if :> least
  top 0.0 = [ h0 ] [ h0 abs 0.01 top / min least max h0 0.0 < [ neg ] when ] if :> h
  eqs _formulas :> right
  [ :> at :> t right names var t at _quick-slopes ] :> quick
  stiff [ eqs names _jacobian ] [ { } ] if :> formulas
  [
    :> at :> t
    [ formulas len 0 = [ "no formulas" fail-range ] when formulas names var t at _state-env _jacobian-at ]
    [ drop f t at t at f call _jacobian-near ] try
  ] :> jac-at
  [ :> run :> goal stiff [ quick jac-at run goal var _stiff-to-point ] [ f run goal var _to-point ] if ] :> go
  { a ys stiff [ { } ] [ k1 ] if h 0 } a ys _pair _one _pair :> start
  1 parts 1 + range start [
    :> i :> acc
    i parts = [ b ] [ b a - i int>num * parts int>num / a + ] if acc first go call :> run
    { run first run second run 2 nth run 3 nth 0 } acc second run first run second _pair append _pair
  ] reduce second ;

: _table-text ( rows:list labels:list var:str -- str )
  { var } labels cat "\t" join
  rows [ :> r { r first _short } r second [ _short ] map cat "\t" join ] map "\n" join "\n" swap cat cat ;

: _numeric-equation ( x:str var:str a:num b:num start:str rows:int stiff:bool -- str )
  x util:lines :> lines
  lines len 0 = [ "write an equation such as y' = x*y" fail-range ] when
  lines [ _equation-in ] map :> eqs
  eqs [ first ] map :> fs
  fs util:distinct len fs len = not [ "two equations are for the same function" fail-range ] when
  a b = [ "the end is the same as the start" fail-range ] when
  eqs _components :> comps
  comps [ :> c c first c second _derived ] map { var } cat :> known
  eqs [ :> q q 2 nth dup var _radians _vars ] map { } [ cat ] reduce util:distinct [ known swap contains? not ] filter :> others
  others len 0 > [ "these letters have no value: " others ", " join cat fail-range ] when
  comps [ :> c c first c second _label ] map :> labels
  start comps _start-values :> ys
  eqs var a b ys rows stiff _solve-numeric :> table
  "at " var cat " = " cat b _short cat ": " cat
  labels [ :> i :> l l " = " cat table last second i nth _short cat ] mapi ", " join cat
  "\n\n" cat table labels var _table-text cat ;

\ ---- private: differential equations, exact ----
\
\ The equation is y^(n) = right, with d1_y for y'. A solution holds the constants C1, C2 and so on.

: _const-name ( k:int -- str ) "C" k int>str cat ;
: _with ( e:any name:str v:any -- any ) e name v _env1 sym:where ;
: _no-ode ( why:str -- ) "no formula was found: " why cat "; numeric-differential-equation gives decimals" cat fail-range ;

\ exp(r ln(u)) as u^r for a number r, on top of the rules of simplify.
MEMO: _power-rules ( -- ext{symlib} )
  "[s]\nexp(?n*ln(?u)) -> ?u^?n if num?(?n)\nexp(?a+?n*ln(?u)) -> exp(?a)*?u^?n if num?(?n)\nexp(?a+ln(?u)) -> exp(?a)*?u\n" symlib:parse ;
: _neat ( e:any -- any ) e _simp _power-rules "s" sym:rewrite _simp sym:>sym ;

\ The coefficients { c0 .. cn } and the free part of a right side that is linear in y and its derivatives, or an empty
\ list. n itself is not among them.
: _parts-of ( right:any y:str n:int -- list )
  0 n range [ y swap _derived ] map :> names
  names right [ :> w :> e e w 0 _with ] reduce _simp :> free
  names [ :> w names right [ :> v :> e e v v w = [ 1 ] [ 0 ] if _with ] reduce free - _expanded _simp ] map :> cs
  0 n range free sym:>sym [ :> k :> acc acc cs k nth names k nth sym:var * + ] reduce :> back
  [ right sym:>sym back - _tidy _null? ] [ drop false ] try cs [ :> c names [ :> w c sym:>sym w _free? ] all? ] all? and
  [ { cs free } ] [ { } ] if ;

\ The same, where a right side without a value at y = 0 is not linear.
: _linear-parts ( right:any y:str n:int -- list ) [ right y n _parts-of ] [ drop { } ] try ;

\ ---- constant coefficients ----

\ The square root of an exact number, with the squares taken out: 2*sqrt(3) for 12.
: _number-root ( v:any -- any )
  v abs :> a
  a rat:num a rat:den * :> n
  n 1000000000000 > [ v sym:>sym sqrt ] [
    { n 1 2 } [
      :> st
      st first :> m
      st 2 nth :> d
      d d * m > d 1000 > or [ st false ] [
        m d d * mod 0 = [ m d d * div st second d * d _triple ] [ m st second d 1 + _triple ] if true
      ] if
    ] loop :> st
    st second a rat:den rat:ratio st first 1 = [ ] [ st first sym:>sym sqrt * ] if v 0 < [ "i" sym:parse * ] when
  ] if ;

\ The square root of an expression with letters, with even powers taken out.
: _letter-root ( e:any -- any )
  e _simp _fold :> v
  v rat:number? [ v _number-root ] [
    v sym:>sym _factors :> fs
    fs [ _fold rat:number? ] filter 1 [ _fold _times ] reduce _number-root sym:>sym
    fs [ _fold rat:number? not ] filter :> letters
    letters [ _base-exp second 2 mod 0 = ] filter [ _base-exp :> be be first sym:>sym be second 2 div pow ] map _product *
    letters [ _base-exp second 2 mod 0 = not ] filter _product :> rest
    rest 1 = [ ] [ rest sym:>sym sqrt * ] if _simp
  ] if ;

\ The sign of the numbers in a product, or 0 for a sum: it decides only how a formula is written, as sin and exp of a
\ root whose square has either sign say the same.
: _written-sign ( x:any -- int )
  x _terms len 1 > [ 0 ] [
    x _factors [ _fold rat:number? ] filter 1 [ _fold _times ] reduce 0 < [ -1 ] [ 1 ] if
  ] if ;

\ 1 or -1 where the sign can be read off, taking letters as real and not 0, else 0.
: _known-sign ( e:any -- int )
  e _simp sym:>sym :> x
  {
    [ x _zero? ] [ 0 ]
    [ x _plain? ] [ x _number math:re math:>num 0.0 > [ 1 ] [ -1 ] if ]
    [ x _expanded _terms [ _factors [ _nonneg-factor? ] all? ] all? ] [ 1 ]
    [ x -1 * _expanded _terms [ _factors [ _nonneg-factor? ] all? ] all? ] [ -1 ]
    [ x _written-sign ]
  } cond ;

: _two-real ( h:any mid:any -- list )
  mid sym:>sym h + _simp :> a
  mid sym:>sym h - _simp :> b
  { { "real" a 1 } { "real" b 1 } } ;

\ The roots of r^2 + p r + q: { real r multiplicity } and { wave a b } for a +- b i.
: _quadratic-modes ( p:any q:any -- list )
  p sym:>sym 2 pow q 4 * - _tidy :> disc
  p -1 2 rat:make _times :> mid
  disc _known-sign :> s
  {
    [ disc _null? ] [ { { "real" mid 2 } } ]
    [ s -1 = ] [ { { "wave" mid disc sym:>sym neg _letter-root 1 2 rat:make * _tidy } } ]
    [ disc sym:>sym _letter-root 1 2 rat:make * _tidy mid _two-real ]
  } cond ;

\ The roots of the characteristic polynomial, constant term first with leading coefficient 1.
: _modes ( c:list -- list )
  c [ rat:number? ] all? [
    c "r_" _linear-factors :> lf
    lf first util:distinct [ :> r { "real" r lf first [ r = ] filter len } ] map :> reals
    lf second :> rest
    {
      [ rest len 1 = ] [ reals ]
      [ rest len 3 = ] [ reals rest second rest first _quadratic-modes cat ]
      [ "the roots of its characteristic polynomial have no simple form" _no-ode { } ]
    } cond
  ] [
    c len {
      2 [ { { "real" c first sym:>sym neg _simp 1 } } ]
      3 [ c second c first _quadratic-modes ]
      [ "coefficients with letters stand in an equation above the second order" _no-ode { } ]
    } case
  ] if ;

\ The solutions that belong to a root, as expressions in x.
: _mode-solutions ( m:list x:any -- list )
  m second sym:>sym x * sym:>sym exp _neat :> grow
  m first "real" = [ 0 m 2 nth range [ x swap pow grow * _simp ] map ] [
    m 2 nth sym:>sym x * sym:>sym :> w
    { } grow w cos * _simp append grow w sin * _simp append
  ] if ;

\ ---- a particular solution for polynomials times exp, sin and cos ----

\ p^(j)(at)/j! for a polynomial, constant term first.
: _shifted ( p:list at:any j:int -- any )
  j p len range [ :> k p k nth k j _binomial * ] map rev 0 [ :> a :> acc acc at * a + ] reduce ;

\ w with the sum of L_j w^(j) = given, where L_0 is not 0: from the highest power down.
: _operator-solve ( ls:list given:list -- list )
  given len :> n
  0 n range { } [
    :> i :> acc
    n 1 - i - :> k
    1 ls len n k - min range given k nth [
      :> j :> sum
      sum ls j nth acc j 1 - nth * k 1 + k j + 1 + range 1 [ * ] reduce * -
    ] reduce ls first _over :> w
    { w } acc cat
  ] reduce ;

\ The coefficients integrated m times.
: _raise ( c:list m:int -- list )
  0 m range c [ drop :> a { 0 } a [ :> i :> v v 1 i 1 + rat:make * ] mapi cat ] reduce ;

: _poly-from ( c:list x:any -- any ) c [ :> i :> v v 0 = [ 0 ] [ x i pow v * ] if ] mapi _sum-list ;

\ { polynomial-coefficients constant a b kind } of a term k p(x) exp(a x) cos(b x), kind cos or sin, for exact numbers a
\ and b, or an empty list.
: _forcing ( t:any var:str -- list )
  t var _split-const :> s
  s second sym:>sym _factors :> fs
  fs [ _exponent-of len 0 > ] filter :> es
  fs [ _exponent-of len 0 = ] filter :> others
  others [ var _kind first { "sin" "cos" } swap contains? ] filter :> waves
  others [ var _kind first { "sin" "cos" } swap contains? not ] filter _product sym:>sym var _exact-poly :> p
  es [ _exponent-of first ] map 0 [ + ] reduce sym:>sym var _exact-poly :> u
  waves len 0 = [ { 0 0 } ] [ waves first var _kind second var _exact-poly ] if :> v
  p len 0 > waves len 2 < and u len 3 < and u len 0 > and v len 2 = and [ v first 0 = ] [ false ] if [
    { p s first u first sym:>sym exp _fold * u len 2 = [ u second ] [ 0 ] if v second
      waves len 0 = [ "cos" ] [ waves first var _kind first ] if }
  ] [ { } ] if ;

: _part ( c:list f:quot -- list ) c [ :> z z f call rat:norm ] map ;

: _exact-zero? ( v:any -- bool ) v math:re 0 = v math:im 0 = and ;

: _particular ( char:list g:list x:any -- any )
  g 2 nth :> a
  g 3 nth :> b
  b 0 = [ a ] [ a b cplx:make ] if :> at
  0 char len range [ :> j char at j _shifted ] map :> ls
  ls [ _exact-zero? not ] find :> m
  ls m ls len slice g first _operator-solve m _raise :> q
  q [ math:re ] _part x _poly-from :> qr
  q [ math:im ] _part x _poly-from :> qi
  b sym:>sym x * sym:>sym :> w
  b 0 = [ qr ] [
    g 4 nth "cos" = [ qr w cos * qi w sin * - ] [ qr w sin * qi w cos * + ] if
  ] if a sym:>sym x * sym:>sym exp _simp * g second * ;

\ Variation of the constants for two solutions of y'' = ... + g.
: _variation ( ys:list g:any var:str -- any )
  ys len 2 = not [ "its right side is not a polynomial times exp, sin and cos" _no-ode ] when
  ys first :> p
  ys second :> q
  p q var calculus:lib _d1 * q p var calculus:lib _d1 * - _expanded _neat :> w
  q sym:>sym p g * w / _expanded _neat var calculus:lib _integrate *
  p sym:>sym q g * w / _expanded _neat var calculus:lib _integrate * - _simp ;

: _particular-for ( char:list ys:list g:any var:str -- any )
  g _null? [ 0 ] [
    g sym:>sym _terms [ var _forcing ] map :> plain
    plain [ len 0 = ] any? [ g _expanded sym:>sym _terms [ var _forcing ] map ] [ plain ] if :> fs
    fs [ len 0 = ] any? char [ rat:number? ] all? not or [ ys g var _variation ] [
      fs [ :> f char f var sym:var _particular ] map _sum-list sym:>sym sym:collect _simp
    ] if
  ] if ;

: _combined ( ys:list -- any ) ys [ :> i :> f f sym:>sym i 1 + _const-name sym:var * ] mapi _sum-list ;

: _constant-linear ( cs:list free:any var:str -- any )
  cs [ sym:>sym neg _fold ] map 1 append :> char
  char _modes [ var sym:var _mode-solutions ] map { } [ cat ] reduce :> ys
  ys _combined char ys free var _particular-for + ;

\ ---- other linear equations ----

\ y' = a(x) y + b(x), by the factor exp(-integral of a).
: _first-linear ( a:any b:any var:str -- any )
  a var calculus:lib _integrate :> big
  big sym:>sym exp _neat :> grow
  [ b sym:>sym a / _tidy ] [ drop var sym:var ] try :> ratio
  {
    [ b _null? ] [ 0 ]
    [ ratio sym:>sym var _free? ] [ ratio sym:>sym neg grow / ]
    [ big sym:>sym neg sym:>sym exp _neat b * _expanded _neat var calculus:lib _integrate ]
  } cond :> inner
  grow "C1" sym:var * grow inner * _tidy + ;

\ x^2 y'' = c1 x y' + c0 y: { c0 c1 } when the coefficients have that form, else an empty list.
: _euler-parts ( cs:list var:str -- list )
  cs len 2 = [
    var sym:var :> x
    { } cs first x x * * _neat append cs second x * _neat append :> k
    k [ sym:>sym var _free? ] all? [ k ] [ { } ] if
  ] [ { } ] if ;

: _euler ( k:list free:any var:str -- any )
  var sym:var :> x
  x ln :> l
  k second sym:>sym neg 1 - _fold k first sym:>sym neg _fold _quadratic-modes [ l _mode-solutions ] map { } [ cat ] reduce
  [ _neat ] map :> ys
  ys _combined free _null? [ 0 ] [ ys free var _variation ] if + ;

: _linear-solution ( cs:list free:any var:str -- any )
  cs [ sym:>sym var _free? ] all? cs len 1 > cs [ rat:number? ] all? or and [ cs free var _constant-linear ] [
    cs len 1 = [ cs first free var _first-linear ] [
      cs var _euler-parts :> k
      k len 0 = [ "a linear equation with coefficients of this kind" _no-ode 0 ] [ k free var _euler ] if
    ] if
  ] if ;

\ ---- nonlinear equations of the first order ----
\
\ `at` is an empty list, or { x0 y0 } of a starting condition. In the general solution a constant that stands only in
\ exp(C1 + ...) becomes a factor C1.

\ exp(right) where the other side is ln(u): with a condition the value of u there gives the constant.
: _exp-side ( u:any y:str right:any var:str at:list -- any )
  at len 0 = [ right "C1" 0 _with sym:>sym exp _neat "C1" sym:var * ] [
    right sym:>sym right sym:>sym var at first _with - _tidy sym:>sym exp _neat u y at second _with _fold *
  ] if ;

: _signs ( v:any -- list ) v sym:>sym neg :> w { v w } ;

\ u = the inverse of the function name at right: a list of { u right }.
: _undone ( name:str u:any y:str right:any var:str at:list -- list )
  right sym:>sym :> v
  name {
    "ln" [ { } u y right var at _exp-side append ]
    "exp" [ { } v ln append ]
    "atan" [ { } v tan append ]
    "tan" [ { } v atan append ]
    "asin" [ { } v sin append ]
    "asinh" [ { } v sinh append ]
    "atanh" [ { } v tanh append ]
    "sqrt" [ { } v 2 pow append ]
    [ { } ]
  } case [ u swap _pair ] map ;

\ k ln(u1) - k ln(u2) = right with u1 and u2 linear in y, as { k u1 u2 }, or an empty list.
: _log-pair ( ts:list y:str -- list )
  ts len 2 = [
    ts [
      _factors :> fs
      fs [ y _free? ] filter _product _tidy :> k
      fs [ y _free? not ] filter :> hs
      hs len 1 = [ hs first _shape ] [ { "" "" 0 } ] if :> h
      k h second "ln" = [ h 2 nth ] [ 0 ] if _pair
    ] map :> ps
    ps first :> a
    ps second :> b
    a second _null? b second _null? or [ { } ] [
      a first b first _plus _null? a second y _coeffs len 2 = and b second y _coeffs len 2 = and
      [ { a first a second b second } ] [ { } ] if
    ] if
  ] [ { } ] if ;

\ y from u1/u2 = t.
: _from-ratio ( p:list y:str t:any -- any )
  p second y _coeffs :> a
  p 2 nth y _coeffs :> b
  t b first * a first - a second t b second * - / _neat ;

\ u^k = right for a number k: { u value } for each root.
: _root-side ( u:any k:any right:any -- list )
  k _fold :> n
  n rat:number? not [ { } ] [
    right sym:>sym 1 n rat:ratio dup 1 2 rat:make = [ drop sqrt ] [ sym:>sym pow ] if _simp :> v
    n rat:num 2 mod 0 = [ v _signs ] [ { v } ] if [ u swap _pair ] map
  ] if ;

\ The solutions for y of left = right, or an empty list when y cannot be freed: one call or power is taken off after
\ another. The work is a list of { left right }.
: _freed ( left:any right:any y:str var:str at:list -- list )
  left sym:>str y = [ { } right append ] [
    left _terms :> ts
    ts [ y _free? not ] filter :> mine
    right ts [ y _free? ] filter _sum-list - :> r2
    mine y _log-pair :> pair
    pair len 0 > [
      pair second sym:>sym pair 2 nth / y r2 pair first / _simp var at _exp-side :> t
      { } pair y t _from-ratio append
    ] [
      mine len 1 = not [ { } ] [
        mine first _factors :> fs
        fs [ y _free? not ] filter :> hs
        hs len 1 = not [ { } ] [
          hs first :> h
          r2 fs [ y _free? ] filter _product / _simp :> r3
          h _shape :> s
          {
            [ s first "atom" = ] [ { h r3 } _one ]
            [ s first "fn" = ] [ s second s 2 nth y r3 var at _undone ]
            [ s first "pow" = ] [ s second s 2 nth r3 _root-side ]
            [ s first "add" = ] [ { h r3 } _one ]
            [ { } ]
          } cond [ :> next next first next second y var at recurse ] map { } [ cat ] reduce
        ] if
      ] if
    ] if
  ] if ;

\ 1/e, factor by factor.
: _reciprocal ( e:any -- any ) e sym:>sym _factors [ sym:>sym -1 pow _simp ] map _product _simp ;

: _split-at ( right:any var:str y:str at-x:any at-y:any -- list )
  right y at-y _with _fold _simp :> g
  right var at-x _with _fold _simp :> h
  g sym:>sym var at-x _with _fold _simp :> k
  k _null? [ { } ] [
    h sym:>sym k _reciprocal * _simp :> h2
    right sym:>sym g sym:>sym h2 * - _tidy _null? [ { g h2 } ] [ { } ] if
  ] if ;

\ { g h } when right = g(x) h(y), else an empty list: the values at a point of one letter give the part of the other.
: _separated ( right:any var:str y:str -- list )
  { { 1 0 } { 1 1 } { 1 2 } { 2 -1 } { 3 3 } { 1 -3 } } { } [
    :> p :> found
    found len 0 > [ found ] [ [ right var y p first p second _split-at ] [ drop { } ] try ] if
  ] reduce ;

: _implicit ( big-h:any big-g:any at:list var:str y:str -- str )
  big-h sym:>str " = " cat
  at len 0 = [ big-g sym:>sym "C1" sym:var + ] [
    big-g sym:>sym big-h sym:>sym y at second _with _fold + big-g sym:>sym var at first _with _fold - _simp
  ] if sym:>str cat ;

\ The integrals of both sides, as { solutions implicit-text }.
: _separable ( g:any h:any var:str y:str at:list -- list )
  h _reciprocal y calculus:lib _integrate :> big-h
  g var calculus:lib _integrate :> big-g
  at len 0 = [ "C1" sym:var ] [
    big-h sym:>sym y at second _with _fold big-g sym:>sym var at first _with _fold - _simp
  ] if :> c
  [ big-h big-g sym:>sym c + y var at _freed ] [ drop { } ] try [ _neat ] map
  big-h big-g at var y _implicit _pair ;

\ y' = a(x) y + b(x) y^2 with v = 1/y: v' = -a v - b.
: _quadratic-in-y ( right:any var:str y:str at:list -- list )
  right y _coeffs :> c
  c len 3 = [ c first _null? ] [ false ] if [
    c second sym:>sym neg _tidy c 2 nth sym:>sym neg _tidy var _first-linear :> v
    at len 0 = [ v ] [
      v var at first _with _fold _simp :> v0
      v0 "C1" _coeffs :> k
      v "C1" 1 at second sym:>sym / k first - k second / _simp _with
    ] if :> v2
    { } 1 v2 sym:>sym / _neat append
  ] [ { } ] if ;

\ ---- starting conditions ----

\ One condition such as y'(0)=1: { order x value }.
: _condition-in ( t:str y:str n:int -- list )
  t _sides :> s
  s first "(" split :> p
  p len 2 >= s first ")" ends-with? and not [
    "write each starting condition as " y "(0)=1" cat cat fail-range
  ] when
  p first util:trim-space :> name
  0 n range [ y swap _label name = ] find :> k
  k 0 < [ "a condition is for " y cat " or one of its derivatives below the order of the equation, not " cat name cat fail-range ] when
  1 p len range [ p swap nth ] map "(" join :> inner
  k inner 0 inner len 1 - slice sym:parse _fold s second sym:parse _fold _triple ;

: _conditions-in ( t:str y:str n:int -- list )
  t "\n" split "," join ";" split "," join "," split [ util:trim-space ] map [ len 0 > ] filter [ y n _condition-in ] map :> cs
  cs len 0 = cs len n = or not [
    "give " n int>str cat " starting conditions, such as " cat 0 n range [ y swap _label "(0)=1" cat ] map ", " join cat fail-range
  ] when
  cs ;

\ The names' values from linear equations { coefficients right }, by elimination.
: _eliminated ( rows:list n:int -- list )
  0 n range rows [
    :> i :> m
    m i n slice [ first i nth _null? not ] find :> at
    at 0 < [ "the starting conditions do not fix the constants" fail-range ] when
    m i at + nth :> p
    p first i nth :> lead
    p first [ lead _over _tidy ] map p second lead _over _tidy _pair :> q
    m i at + m i nth set-nth i q set-nth [
      :> j :> row
      j i = [ row ] [
        row first i nth -1 _times :> f
        row first [ :> k :> v v q first k nth f _times _plus ] mapi row second q second f _times _plus _pair
      ] if
    ] mapi
  ] reduce [ second ] map ;

\ e with every constant 0 but the one of the name one.
: _alone ( e:any names:list one:str -- any )
  names e sym:>sym [ :> w :> acc acc w w one = [ 1 ] [ 0 ] if _with sym:>sym ] reduce _fold ;

\ A solution that is linear in its constants, with those that meet the conditions put in.
: _fitted ( sol:any conditions:list var:str -- any )
  conditions len :> n
  0 n range [ 1 + _const-name ] map :> names
  conditions [
    :> c
    sol var c first calculus:lib _d var c second _with _fold :> at
    at names "" _alone :> base
    names [ :> w at names w _alone base -1 _times _plus ] map c 2 nth base -1 _times _plus _pair
  ] map n _eliminated :> values
  0 n range sol sym:>sym [ :> k :> acc acc names k nth values k nth _with sym:>sym ] reduce _simp ;

\ ---- a checked solution ----

\ Whether y = sol satisfies y^(n) = right, at sample values of x and of the constants.
: _satisfies? ( sol:any right:any var:str y:str n:int -- bool )
  [
    0 n range right sym:>sym [ :> k :> acc acc y k _derived sol var k calculus:lib _d _with sym:>sym ] reduce :> wanted
    sol var n calculus:lib _d :> found
    [ found sym:>sym wanted - _zero? ] [ drop false ] try [ true ] [ found wanted var _numeric-equal? ] if
  ] [ drop false ] try ;

: _starts-right? ( sol:any at:list var:str -- bool )
  at len 0 = [ true ] [
    [ sol sym:>sym var at first _with at second sym:>sym - _null? ] [ drop false ] try
  ] if ;

\ The solutions of an equation that is not linear, as lines of text.
: _nonlinear ( right:any var:str y:str at:list -- list )
  at len 0 = [ false ] [ [ right sym:>sym y at second _with _null? ] [ drop false ] try ] if [
    { } y " = " cat at second sym:>str cat append
  ] [
    right var y at _quadratic-in-y :> quick
    quick len 0 > [ quick "" _pair ] [
      right var y _separated :> gh
      gh len 0 = [ "it is neither linear nor separable" _no-ode ] when
      gh first gh second var y at _separable
    ] if :> found
    found first [ :> s s right var y 1 _satisfies? s at var _starts-right? and ] filter :> good
    good len 0 > [ good [ :> s y " = " cat s sym:>str cat ] map ] [
      found second len 0 = [ "the solution found could not be checked" _no-ode ] when
      { } found second append
    ] if
  ] if ;

: _exact-equation ( x:str var:str start:str -- str )
  x util:lines :> lines
  lines len 1 = not [ "write one equation; numeric-differential-equation takes a system" fail-range ] when
  lines first _equation-in :> q
  q first :> y
  q second :> n
  q 2 nth :> right
  right var _radians
  start y n _conditions-in :> conditions
  right y n _linear-parts :> p
  p len 0 > [
    p first p second var _linear-solution sym:>sym _simp :> general
    general right var y n _satisfies? not [ "the solution found could not be checked" _no-ode ] when
    conditions len 0 = [ general ] [ general conditions var _fitted ] if :> sol
    y " = " cat sol sym:>str cat
  ] [
    n 1 > [ "it is not linear, and above the first order" _no-ode ] when
    right var y conditions len 0 = [ { } ] [ conditions first 1 3 slice ] if _nonlinear "\n" join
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
  x v from v _bound-of to v _bound-of _numeric :> r
  r 0 nth r 1 nth ;

META: integrate-num
  helper ;
;

: limit-of ( e:any var:str point:any side:str -- list )
  "The limit of e as var goes to the point, oo or -oo, from the side both, left or right: { finite value } or { infinite sign }." doc
  "Calculus" category
  e _check-expr var _check-var :> v :> x
  x v _radians
  x v point _fold side _limit-at ;

META: limit-of
  helper ;
;

\ ---- text ops ----

: _in ( t:str -- any ) t util:trim-space sym:parse ;
: _var-in ( t:str -- str ) t util:trim-space _check-var ;

: derivative ( x:str var:str="x" order:int[0..32]=1 -- str )
  "Differentiate an expression with respect to a variable, once or order times: x^3 gives 3*x^2 and sin(x^2) gives 2*x*cos(x^2). Every other letter is a constant. A power of 0 with the variable in its exponent (0^x) has no derivative: E_RANGE. The derivative of abs(u) holds for real u only. asin and acos have no derivative on their cuts (real arguments beyond -1 and 1): the usual formula given has there the sign of the other side of the cut. A function with no rule stays as d(f(x),x). The text is an expression such as x^2*sin(x); no implicit multiplication. A bad text is E_COERCE; an equation is E_RANGE; an expression that grows past the limits is E_LIMIT_VALUE or E_LIMIT_STEPS. With the option \"Angle unit\" (math.angle) set to deg or grad, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad." doc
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
  "The Taylor polynomial of an expression about a point, up to the given power: exp(x) about 0 to order 3 gives 1+x+x^2/2+x^3/6. Coefficients are exact where the derivatives are. The point is a number or an expression without the variable. A function that is not analytic at the point (ln(x) at 0) is E_RANGE; a bad text is E_COERCE; high orders of large expressions may pass the limits. With the option \"Angle unit\" (math.angle) set to deg or grad, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad." doc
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

: differential-equation ( x:str var:str="x" start:str="" -- str )
  "The solution of a differential equation as a formula: y'' + y = 0 gives y = C1*cos(x)+C2*sin(x), and with the starting conditions y(0)=0, y'(0)=1 it gives y = sin(x). Write derivatives with '. Covered: linear equations with constant coefficients, up to the fifth order where the characteristic polynomial splits into rational roots and one quadratic; linear equations of the first order; x^2*y''+a*x*y'+b*y = f(x); y' = a(x)*y+b(x)*y^2; and y' = g(x)*h(y), whose solution stands as an equation between y and x where y cannot be freed. Every formula for y is put back into the equation before it is returned. C1, C2 and so on are constants; other letters are real and generic, so y''+w^2*y=0 has sines and cosines. Constant solutions of an equation that is not linear, where its right side is 0, are not listed unless the starting condition is on one, and a solution holds on an interval without a pole. Anything else is E_RANGE. With the option \"Angle unit\" (math.angle) set to deg or grad, a trig or inverse trig function of the variable is E_RANGE." doc
  "Calculus" category
  x var _var-in start _exact-equation ;

META: differential-equation
  use-when "You have a differential equation such as y''+y=0 or y'=x*y and want its solution as a formula." ;
  param var "The independent variable." ;
  param start "Starting conditions such as y(0)=1, y'(0)=0; empty for the general solution." ;
  expects "An equation such as y''+y=sin(x) (use * for products)" ;
  see-also numeric-differential-equation antiderivative ;
;

: numeric-differential-equation ( x:str var:str="x" from:ext{sym}="0" to:ext{sym}="1" start:str="1" rows:int[1..200]=10 method:choice{standard|stiff}=standard -- str )
  "The solution of a differential equation from a starting point, as decimals: y' = y from 0 to 1 with the start 1 gives y = 2.7182818 at 1. The first line has the values at the end; a table follows, with rows equal parts of the way, its columns separated by tabs. Write derivatives with ': y'' = -y has the start values of y and y'. An equation that is not solved for its highest derivative is solved for it, as in y''+y=0, and a right side alone stands for y'. For a system write one equation to a line, up to the fifth derivative of each function. Start values are separated by commas, in the order y, y' and so on, or written as y=1, y'=0. The standard method is Dormand and Prince's of order 5 with a step that adapts to a relative error of 1e-10 for each step. Choose stiff for an equation that mixes very fast and very slow changes, as in a chemical reaction, where the standard one needs too many steps: it is the linearly implicit Euler method, extrapolated to order 8, with a relative error of 1e-9 for each step. 8 digits are shown, which an unstable equation may not reach; a value far below 1 is good to about 1e-12 only. A solution that grows without bound before the end, one that needs too many steps (6000 for a row, 3000 with stiff) and a letter without a value are E_RANGE. With the option \"Angle unit\" (math.angle) set to deg or grad, a trig or inverse trig function of the variable is E_RANGE." doc
  "Calculus" category
  x var _var-in from "the start" _number-in to "the end" _number-in start rows method "stiff" = _numeric-equation ;

META: numeric-differential-equation
  use-when "You have a differential equation such as y' = x-y^2 with a starting value and want the values of its solution." ;
  param var "The independent variable." ;
  param from "Where the start values hold." ;
  param to "Where the solution ends; it may be below the start." ;
  param start "The start values: of y, then y' and so on, separated by commas." ;
  param rows "How many equal parts the table has." ;
  param method "standard for most equations; stiff where that one needs too many steps." ;
  expects "An equation such as y' = x*y; for a system one to a line" ;
  see-also numeric-integral ;
;

: limit ( x:str var:str="x" point:ext{sym}="0" side:choice{both|left|right}=both -- str )
  "The limit of an expression as a variable goes to a point: sin(x)/x at 0 gives 1, and (1+1/x)^x at oo gives e. The point is a number, an expression without the variable, oo or -oo; the result may be oo or -oo too. With side both, limits that differ from the left and the right are E_RANGE with both of them in the message; a side on which the expression is not real does not count. The limit is found from a series that holds powers, logarithms and exponentials, and compared with values near the point. Other letters are generic: (x^2-a^2)/(x-a) at a gives 2*a; where the answer depends on the sign of one it is E_RANGE. An expression that keeps oscillating, such as sin(1/x) at 0, an exponential of an exponential, and a function without a rule are E_RANGE. With the option \"Angle unit\" (math.angle) set to deg or grad, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad." doc
  "Calculus" category
  x _in var _var-in point side calculus:limit-of _goes-text ;

META: limit
  use-when "You want what an expression such as sin(x)/x goes to at a point where it has no value, or as x grows without bound." ;
  param var "The variable that goes to the point." ;
  param point "The point, such as 0, pi/2 or oo for infinity." ;
  param side "The side from which the variable comes." ;
  expects "An expression such as sin(x)/x (use * for products)" ;
  see-also taylor derivative ;
;

: summation ( x:str var:str="k" from:ext{sym}="1" to:ext{sym}="n" -- str )
  "The sum of an expression for a variable from one bound to another, both included: k from 1 to n gives n/2+n^2/2. Polynomial and geometric terms have closed forms, which with a symbolic bound assume to >= from - 1 and a common ratio other than 1 (a symbolic ratio with integer bounds is added term by term instead); other summands need integer bounds at most 1000 apart and are added term by term. A numeric to below from is 0. The bound to may be oo: 1/2^k from 0 to oo gives 2, and a sum that diverges is E_RANGE. No closed form, or a bound that is not an integer, is E_RANGE; a bad text is E_COERCE. With the option \"Angle unit\" (math.angle) set to deg or grad, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad." doc
  "Calculus" category
  x _in var _var-in from to calculus:sum-of sym:>str ;

META: summation
  use-when "You want a formula for a sum such as 1^2 + 2^2 + ... + n^2, or for a geometric series." ;
  param var "The summation variable." ;
  param from "The first value, an integer or an expression." ;
  param to "The last value, an integer, an expression such as n, or oo." ;
  expects "A summand such as k^2 or 2^k" ;
  see-also antiderivative ;
;

: antiderivative ( x:str var:str="x" -- str )
  "An antiderivative (indefinite integral, without the constant) of an expression: x*cos(x) gives cos(x)+x*sin(x). Covered: a table of elementary functions with a linear argument, one over the square root of a quadratic with number coefficients, polynomials, rational functions whose denominator splits into rational linear factors and quadratics (of degree at most 12, so a quadratic to a power of at most 6), polynomial times exp, sin, cos, sinh or cosh, polynomial times ln or atan, and exp times sin or cos. The result is checked by differentiating it. Parameters are taken to be generic: 1/(a*x+b) gives ln(a*x+b)/a, for a other than 0; x^n gives x^(n+1)/(n+1), for n other than -1; a^x gives a^x/ln(a), for a other than 0 and 1. Logarithms are complex: ln(x) stands for ln(abs(x)) up to a constant when x < 0. Nothing found is E_RANGE; a bad text is E_COERCE. With the option \"Angle unit\" (math.angle) set to deg or grad, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad. So is an expression whose antiderivative has one, such as 1/(1+x^2)." doc
  "Calculus" category
  x _in var _var-in calculus:integrate sym:>str ;

META: antiderivative
  use-when "You want the indefinite integral of a function such as x*cos(x) or 1/(x^2-1) as a formula." ;
  param var "The variable of integration." ;
  expects "An expression such as x*cos(x) (use * for products)" ;
  see-also definite-integral derivative ;
;

: definite-integral ( x:str var:str="x" from:ext{sym}="0" to:ext{sym}="1" -- str )
  "The exact integral of an expression between two limits, through an antiderivative: x^2 from 0 to 1 gives 1/3. It is returned only when the expression is shown to be continuous on the whole interval, so 1/x from -1 to 1 is refused. Parameters are taken to be generic (a divisor such as a is not 0). Where the antiderivative is continuous only for real parameters, the value is followed by the condition: x+atan(x*a) gives a result ending in if real(a). Without an exact value the result is E_RANGE in exact mode, and the numeric value in approx mode. A limit may be oo or -oo: exp(-x) from 0 to oo gives 1, a polynomial times exp of a quadratic such as exp(-x^2) has its value over the whole line or from its centre, and an integral that diverges is E_RANGE. With the option \"Angle unit\" (math.angle) set to deg or grad, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad. In degrees an exact value is not taken from an antiderivative with such a function (1/(1+x^2)); approx mode gives the numeric value." doc
  "Calculus" category
  x _in var _var-in from to _integrate-def :> conds :> value
  value sym:>str conds len 0 > [ "  if " conds " and " join cat cat ] when ;

META: definite-integral
  use-when "You want the exact area under a function between two limits, such as sin(x) from 0 to pi." ;
  param var "The variable of integration." ;
  param from "The lower limit, a number or an expression such as pi/2." ;
  param to "The upper limit; oo for infinity." ;
  expects "An expression such as x^2 (use * for products)" ;
  see-also numeric-integral antiderivative ;
;

: numeric-integral ( x:str var:str="x" from:ext{sym}="0" to:ext{sym}="1" -- str )
  "The integral of an expression between two limits as a decimal, by adaptive Gauss-Kronrod G7/K15 quadrature: the value on the first line and an estimate of its absolute error on the second. It works where there is no closed form, such as exp(-x^2). A limit may be oo or -oo. The value is checked against many small intervals, placed closely where a function has a linear or quadratic argument, so that a narrow peak is found; the estimate is still not a bound. Every other variable must be absent. A divergent or wild integrand (not converged in 200 intervals) is E_RANGE, as is a value that is not real; 1/x at its zero may be E_DIV_ZERO. With the option \"Angle unit\" (math.angle) set to deg or grad, a trig or inverse trig function of the variable is E_RANGE: calculus needs the option \"Angle unit\" (math.angle) set to rad." doc
  "Calculus" category
  x _in var _var-in from to calculus:integrate-num :> err :> value
  value sym:>str "\n" cat err sym:>str cat ;

META: numeric-integral
  use-when "You want a decimal value of an integral that may have no closed form, such as exp(-x^2) from 0 to 1." ;
  param var "The variable of integration." ;
  param from "The lower limit, a number or an expression such as pi/2." ;
  param to "The upper limit; oo for infinity." ;
  expects "An expression such as exp(-x^2) (use * for products)" ;
  see-also definite-integral ;
;
