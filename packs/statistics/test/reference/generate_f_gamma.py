# Copyright 2026 Darkcollective, LLC. Licensed under the Apache License, Version 2.0.
"""Reference values for the F distribution and the gamma function, computed with mpmath at 50 digits, independently of the
FL code under test: the F tails from the series with only positive terms of the incomplete beta function (FL uses a
continued fraction), the density from log-gamma, quantiles by bisection on ln x, and gamma from mpmath itself.

Run with `python3 -I generate_f_gamma.py > f-gamma.json` (mpmath 1.3 or later).
"""
import json
import random
import sys

import mpmath as mp

mp.mp.dps = 50
random.seed(20261228)


def lbeta(a, b):
    return mp.loggamma(a) + mp.loggamma(b) - mp.loggamma(a + b)


def direct(a, b, x, y):
    term = total = mp.mpf(1)
    k = 0
    while term > total * mp.mpf(10) ** -48:
        term *= (a + b + k) * x / (a + 1 + k)
        total += term
        k += 1
    return mp.exp(a * mp.log(x) + b * mp.log(y) - lbeta(a, b)) / a * total


def tails(x, m, n):
    x, m, n = mp.mpf(x), mp.mpf(m), mp.mpf(n)
    a, b = m / 2, n / 2
    p, q = m * x / (m * x + n), n / (m * x + n)
    if p < (a + 1) / (a + b + 2):
        low = direct(a, b, p, q)
        return low, 1 - low
    high = direct(b, a, q, p)
    return 1 - high, high


def density(x, m, n):
    x, m, n = mp.mpf(x), mp.mpf(m), mp.mpf(n)
    a, b = m / 2, n / 2
    return mp.exp(a * mp.log(m / n) + (a - 1) * mp.log(x) - (a + b) * mp.log(1 + m * x / n) - lbeta(a, b))


def quantile(p, m, n):
    p = mp.mpf(p)
    lo, hi = mp.mpf(-700), mp.mpf(700)
    for _ in range(130):
        mid = (lo + hi) / 2
        low, high = tails(mp.exp(mid), m, n)
        if (low < p) if p <= 0.5 else (high > 1 - p):
            lo = mid
        else:
            hi = mid
    return mp.exp(lo)


def number(lo, hi):
    return "%.4g" % 10 ** random.uniform(lo, hi)


rows = []


def add(family, op, value, params, expect):
    rows.append([family, op, value, params, mp.nstr(expect, 20)])


for i in range(90):
    top = 6 if i % 3 == 0 else 2
    size = "df > 100" if top == 6 else "df <= 100"
    m, n = number(-1, top), number(-1, top)
    m, n = (str(int(float(v))) if "e" in v else v for v in (m, n))
    spread = min(4, (1 / float(m) + 1 / float(n)) ** 0.5)
    x = "%.6g" % mp.exp(random.gauss(0, 2.5) * spread)
    x = str(mp.mpf(x)) if "e" in x else x
    df = {"df1": m, "df2": n}
    low, high = tails(x, m, n)
    add(f"F tail ({size})", "f-distribution", x, {"what": "cdf", **df}, low)
    add(f"F tail ({size})", "f-distribution", x, {"what": "sf", **df}, high)
    add(f"F pdf ({size})", "f-distribution", x, {"what": "pdf", **df}, density(x, m, n))
for i in range(30):
    m, n = number(-0.3, 2), number(-0.3, 2)
    p = random.choice(["0.001", "0.01", "0.05", "0.3", "0.5", "0.7", "0.95", "0.99", "0.999"])
    add("F quantile", "f-distribution", p, {"what": "quantile", "df1": m, "df2": n}, quantile(p, m, n))
for i in range(80):
    x = "%.3f" % random.uniform(*[(-5, 5), (0, 171), (-150, 0), (0, 20)][i % 4])
    if float(x) == int(float(x)):
        continue
    add("gamma", "gamma", x, {}, mp.gamma(mp.mpf(x)))
    add("ln gamma", "gamma", x, {"what": "log"}, mp.log(abs(mp.gamma(mp.mpf(x)))))
json.dump({"source": "generate_f_gamma.py: mpmath at 50 digits", "values": rows}, sys.stdout, indent=1)
