# Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
"""Reference values for the distribution tests, computed with the Python standard library alone (`decimal` and
`fractions`), independently of the FL code under test:

  - log-gamma: Stirling's series with 20 Bernoulli terms after shifting the argument past 80;
  - the normal tail: the alternating Maclaurin series of erf at 700 digits (FL uses a positive series and Laplace's
    continued fraction);
  - the t tail for 1000 degrees of freedom and more: tanh-sinh quadrature of the density;
  - incomplete gamma and beta: their positive series at 60 to 150 digits (FL uses continued fractions over most of the range);
  - binomial and Poisson sums: term by term recurrences from exact or high precision first terms;
  - quantiles: bisection of the reference distribution function.

Run with `python3 -I generate.py > values.json`.
"""
import json
import sys
from decimal import Decimal as D, getcontext, localcontext
from fractions import Fraction
from math import comb

getcontext().prec = 60
getcontext().Emax = 10**9
getcontext().Emin = -(10**9)


def pi_at(prec):
    with localcontext() as c:
        c.prec = prec + 10
        a, b, t, p = D(1), D(1) / D(2).sqrt(), D(1) / D(4), D(1)
        for _ in range(12):
            an = (a + b) / 2
            b = (a * b).sqrt()
            t -= p * (a - an) ** 2
            a = an
            p *= 2
        return (a + b) ** 2 / (4 * t)


PI = pi_at(720)


def bernoulli(n):
    b = [Fraction(1)]
    for m in range(1, n + 1):
        b.append(-sum(comb(m + 1, k) * b[k] for k in range(m)) / (m + 1))
    return b


B = bernoulli(40)


def lgamma(z):
    z = D(z)
    shift = D(0)
    while z < 80:
        shift += z.ln()
        z += 1
    s = (z - D("0.5")) * z.ln() - z + (2 * PI).ln() / 2
    for k in range(1, 21):
        b = B[2 * k]
        s += D(b.numerator) / D(b.denominator) / (2 * k * (2 * k - 1) * z ** (2 * k - 1))
    return +s - shift


def normal_upper(z):
    """P(Z > z)."""
    with localcontext() as c:
        c.prec = 700
        x = D(z) / D(2).sqrt()
        x2 = x * x
        term = x
        total = x
        n = 0
        while abs(term) > D(10) ** -660 or n < x2:
            n += 1
            term *= -x2 / n
            total += term / (2 * n + 1)
        return +((1 - total * 2 / PI.sqrt()) / 2)


def normal_pdf(z):
    z = D(z)
    return (-z * z / 2).exp() / (2 * PI).sqrt()


def gamma_p(a, x):
    with localcontext() as c:
        c.prec = 150
        a, x = D(a), D(x)
        if x <= 0:
            return D(0)
        front = (a * x.ln() - x - lgamma(a + 1)).exp()
        term = total = D(1)
        n = 0
        while term > total * D(10) ** -140 or n + a < x:
            n += 1
            term = term * x / (a + n)
            total += term
        return front * total


def lbeta(a, b):
    return lgamma(a) + lgamma(b) - lgamma(a + b)


def beta_i(a, b, x, y):
    """I_x(a, b) with y = 1 - x."""
    with localcontext() as c:
        c.prec = 90
        a, b, x, y = D(a), D(b), D(x), D(y)
        if x <= 0:
            return D(0)
        if y <= 0:
            return D(1)

        def series(a, b, x, y):
            front = (a * x.ln() + b * y.ln() - a.ln() - lbeta(a, b)).exp()
            term = total = D(1)
            n = 0
            while term > total * D(10) ** -75 or (a + b + n) * x > (a + 1 + n):
                term = term * (a + b + n) * x / (a + 1 + n)
                total += term
                n += 1
            return front * total

        if x < (a + 1) / (a + b + 2):
            return series(a, b, x, y)
        return 1 - series(b, a, y, x)


def tanh_sinh_nodes(h=D(1) / 24, span=4):
    nodes = []
    k = -int(span / h)
    while k <= int(span / h):
        u = PI / 2 * ((k * h).exp() - (-k * h).exp()) / 2
        e = (2 * u).exp()
        x = (e - 1) / (e + 1)
        cosh_kh = ((k * h).exp() + (-k * h).exp()) / 2
        weight = h * PI / 2 * cosh_kh * 4 * e / (1 + e) ** 2
        nodes.append((x, weight))
        k += 1
    return nodes


with localcontext() as _c:
    _c.prec = 40
    NODES = tanh_sinh_nodes()


def t_upper_by_quadrature(t, v):
    """P(T > t) for large v: tanh-sinh quadrature of the density, whose series form converges too slowly here."""
    with localcontext() as c:
        c.prec = 40
        front = (lgamma((v + 1) / 2) - lgamma(v / 2) - (v * PI).ln() / 2).exp()
        total = D(0)
        # Three panels, narrow at the start where a far tail falls fastest.
        for a, b in [(t, t + 3), (t + 3, t + 12), (t + 12, t + 60)]:
            mid, half = (a + b) / 2, (b - a) / 2
            for x, w in NODES:
                s = mid + half * x
                total += w * half * (-(v + 1) / 2 * (1 + s * s / v).ln()).exp()
        return front * total


def t_upper(t, v):
    """P(T > t)."""
    with localcontext() as c:
        c.prec = 90
        t, v = D(t), D(v)
        if v >= 1000 and t >= 0:
            return t_upper_by_quadrature(t, v)
        tail = beta_i(v / 2, D("0.5"), v / (v + t * t), t * t / (v + t * t)) / 2
        return tail if t >= 0 else 1 - tail


def t_pdf(t, v):
    t, v = D(t), D(v)
    return (lgamma((v + 1) / 2) - lgamma(v / 2) - (v * PI).ln() / 2 - (v + 1) / 2 * (1 + t * t / v).ln()).exp()


def chi_cdf(x, k):
    return gamma_p(D(k) / 2, D(x) / 2)


def chi_pdf(x, k):
    x, a = D(x), D(k) / 2
    return ((a - 1) * x.ln() - x / 2 - a * D(2).ln() - lgamma(a)).exp()


def bisect(f, target, lo, hi, rising, rounds=110):
    lo, hi = D(lo), D(hi)
    target = D(target)
    for _ in range(rounds):
        # Bisect on the logarithm while the bracket spans orders of magnitude.
        mid = (lo * hi).sqrt() if lo > 0 and hi / lo > 4 else (lo + hi) / 2
        if (f(mid) < target) == rising:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


def z_quantile(p):
    p = D(p)
    with localcontext() as c:
        c.prec = 700
        q = min(p, 1 - p)
    z = bisect(normal_upper, q, 0, 40, False, 80)
    return -z if p < D("0.5") else z


def t_quantile(p, v):
    p = D(p)
    q = min(p, 1 - p)
    hi = D(1)
    while t_upper(hi, v) > q:
        hi *= 4
    t = bisect(lambda x: t_upper(x, v), q, 0, hi, False, 80)
    return -t if p < D("0.5") else t


def chi_quantile(p, k):
    hi = D(k)
    while chi_cdf(hi, k) < D(p):
        hi *= 2
    return bisect(lambda x: chi_cdf(x, k), p, D("1e-40"), hi, True, 80)


def pmf_binomial(k, n, p):
    p = D(p)
    return (lgamma(n + 1) - lgamma(k + 1) - lgamma(n - k + 1) + k * p.ln() + (n - k) * (1 - p).ln()).exp()


def sums(k, first_pmf, ratio_down, ratio_up, top):
    """(cdf, sf) at k: the terms from k downwards and from k + 1 upwards until they no longer matter."""
    low = D(0)
    term, i = first_pmf(k), k
    while i >= 0:
        low += term
        if term < low * D(10) ** -40:
            break
        term *= ratio_down(i)
        i -= 1
    high = D(0)
    if k < top:
        term, i = first_pmf(k + 1), k + 1
        while i <= top:
            high += term
            if term < high * D(10) ** -40 and ratio_up(i) < 1:
                break
            term *= ratio_up(i)
            i += 1
    return low, high


def binomial(k, n, p):
    q = 1 - D(p)
    p = D(p)
    return sums(
        k,
        lambda i: pmf_binomial(i, n, p),
        lambda i: D(i) / (n - i + 1) * q / p,
        lambda i: D(n - i) / (i + 1) * p / q,
        n,
    )


def pmf_poisson(k, m):
    m = D(m)
    return (k * m.ln() - m - lgamma(k + 1)).exp()


def poisson(k, m):
    return sums(k, lambda i: pmf_poisson(i, m), lambda i: D(i) / D(m), lambda i: D(m) / (i + 1), 10**9)


rows = []


def add(family, op, value, params, expect):
    # Values under 1e-300 are at the edge of the doubles and are not compared.
    if abs(expect) > D("1e-300"):
        rows.append([family, op, str(value), params, format(expect, ".20e")])


for z in ["-30", "-10", "-5", "-1", "-0.001", "0.001", "0.5", "1", "1.96", "2.12", "2.13", "3", "5", "10", "20", "30", "37"]:
    add("normal tail", "normal", z, {}, normal_upper(-D(z)))
    add("normal tail", "normal", z, {"what": "sf"}, normal_upper(z))
    add("normal pdf", "normal", z, {"what": "pdf"}, normal_pdf(z))

for p in ["1e-300", "1e-100", "1e-20", "0.000001", "0.001", "0.025", "0.1", "0.3", "0.4999", "0.7", "0.975", "0.999999", "0.999999999999"]:
    add("normal quantile", "normal", p, {"what": "quantile"}, z_quantile(p))

for v in ["0.1", "0.5", "1", "2", "3", "5", "10", "30", "100", "1000", "100000", "1000000"]:
    for t in ["0.001", "0.5", "1", "2", "5", "30", "1000"]:
        if D(v) >= 100000 and D(t) > 30:
            continue
        fam = "t tail (df <= 100)" if D(v) <= 100 else "t tail (df > 100)"
        add(fam, "student-t", t, {"df": v, "what": "sf"}, t_upper(t, v))
        add(fam, "student-t", "-" + t, {"df": v}, t_upper(t, v))
        add("t pdf", "student-t", t, {"df": v, "what": "pdf"}, t_pdf(t, v))
    print("t", v, file=sys.stderr)

for v in ["0.1", "1", "2", "5", "10", "30", "1000", "1000000"]:
    for p in ["0.0000000001", "0.001", "0.05", "0.4999", "0.975", "0.999999"]:
        if v == "0.1" and p in ("0.0000000001", "0.001", "0.999999"):
            continue
        add("t quantile", "student-t", p, {"df": v, "what": "quantile"}, t_quantile(p, v))
    print("tq", v, file=sys.stderr)

for k in ["0.1", "0.5", "1", "2", "3", "7.5", "10", "100", "1000", "100000", "1000000"]:
    dk = D(k)
    if dk <= 100:
        xs = [dk / 100, dk / 2, dk, dk * 3 / 2, dk * 3, D(30), D("0.001")]
        fam = "chi-square tail (df <= 100)"
    else:
        sd = (2 * dk).sqrt()
        xs = [(dk + c * sd).quantize(D("0.001")) for c in (-20, -3, 0, 1, 3, 20)]
        fam = "chi-square tail (df > 100)"
    for x in xs:
        x = format(x.normalize(), "f")
        c = chi_cdf(x, k)
        add(fam, "chi-square", x, {"df": k}, c)
        add(fam, "chi-square", x, {"df": k, "what": "sf"}, 1 - c)
        add("chi-square pdf", "chi-square", x, {"df": k, "what": "pdf"}, chi_pdf(x, k))
    print("chi", k, file=sys.stderr)

for k in ["0.5", "1", "2", "5", "10", "100", "1000"]:
    for p in ["0.001", "0.05", "0.5", "0.95", "0.999999"]:
        add("chi-square quantile", "chi-square", p, {"df": k, "what": "quantile"}, chi_quantile(p, k))
    print("chiq", k, file=sys.stderr)

for n, p in [(1001, "0.5"), (10000, "0.3"), (1000000, "0.5"), (1000000, "0.0001"), (100000, "0.999")]:
    mean = int(n * D(p))
    sd = max(1, int((n * D(p) * (1 - D(p))).sqrt()))
    for k in [mean - 6 * sd, mean - sd, mean, mean + 2 * sd, mean + 6 * sd]:
        if k < 0 or k > n:
            continue
        low, high = binomial(k, n, p)
        params = {"n": str(n), "p": p}
        add("binomial (n > 1000)", "binomial", k, params, pmf_binomial(k, n, p))
        add("binomial (n > 1000)", "binomial", k, {**params, "what": "cdf"}, low)
        add("binomial (n > 1000)", "binomial", k, {**params, "what": "sf"}, high)
    print("binom", n, file=sys.stderr)

for m in ["0.5", "2", "30", "1000", "1000000"]:
    mean = int(D(m))
    sd = max(1, int(D(m).sqrt()))
    for k in sorted({max(0, mean - 6 * sd), max(0, mean - sd), mean, mean + 2 * sd, mean + 6 * sd, mean + 20 * sd}):
        low, high = poisson(k, m)
        add("poisson", "poisson", k, {"mean": m}, pmf_poisson(k, m))
        add("poisson", "poisson", k, {"mean": m, "what": "cdf"}, low)
        add("poisson", "poisson", k, {"mean": m, "what": "sf"}, high)

# Confidence intervals: (input, params, lower, upper).
intervals = []


def interval(op, value, params, lo, hi):
    intervals.append([op, value, params, format(lo, ".20e"), format(hi, ".20e")])


for data, level in [("1 2 3 4 5", "0.95"), ("10.2 9.8 10.5 10.1 9.9 10.4 10", "0.99"), ("3 9", "0.5")]:
    xs = [D(s) for s in data.split()]
    n = len(xs)
    mean = sum(xs) / n
    var = sum((x - mean) ** 2 for x in xs) / (n - 1)
    half = t_quantile((1 + D(level)) / 2, n - 1) * (var / n).sqrt()
    interval("mean-interval", data, {"level": level}, mean - half, mean + half)
    half = z_quantile((1 + D(level)) / 2) * D(2) / D(n).sqrt()
    interval("mean-interval", data, {"level": level, "method": "z", "sigma": "2"}, mean - half, mean + half)

for k, n, level in [(15, 100, "0.95"), (0, 20, "0.95"), (20, 20, "0.9"), (1, 3, "0.99"), (480, 1000, "0.95"), (3, 1000, "0.95")]:
    z = z_quantile((1 + D(level)) / 2)
    p = D(k) / n
    d = 1 + z * z / n
    centre = (p + z * z / (2 * n)) / d
    half = z / d * (p * (1 - p) / n + z * z / (4 * n * n)).sqrt()
    interval(
        "proportion-interval", str(k), {"trials": str(n), "level": level},
        D(0) if k == 0 else centre - half, D(1) if k == n else centre + half,
    )
    tail = (1 - D(level)) / 2
    lo = D(0) if k == 0 else bisect(lambda x: beta_i(k, n - k + 1, x, 1 - x), tail, "1e-12", 1, True, 90)
    hi = D(1) if k == n else bisect(lambda x: beta_i(k + 1, n - k, x, 1 - x), 1 - tail, "1e-12", 1, True, 90)
    interval("proportion-interval", str(k), {"trials": str(n), "level": level, "method": "clopper-pearson"}, lo, hi)
    print("ci", k, n, file=sys.stderr)

json.dump({"source": "generate.py: Python standard library decimal at 60 to 700 digits", "values": rows, "intervals": intervals}, sys.stdout, indent=1)
print()
