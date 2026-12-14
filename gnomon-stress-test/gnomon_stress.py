"""Gnomon stress test: small T1/T2 models. All parameters are ASSUMPTIONS, flagged in the doc."""
import numpy as np
from math import comb, log, sqrt, erf, ceil

rng = np.random.default_rng(20261214)

def binom_tail(n, k, p):
    return sum(comb(n, i) * p**i * (1-p)**(n-i) for i in range(k, n+1))

def norm_sf(z):
    return 0.5 * (1 - erf(z / sqrt(2)))

print("== SIM 1: council compromise per year, P(>=7 of 9) ==")
for p in (0.01, 0.02, 0.05):
    print(f" independent, per-signer p={p:.0%}: {binom_tail(9,7,p):.2e}")
for q in (0.001, 0.01, 0.05):
    for s in (0.6, 0.8, 0.95):
        mono = q * binom_tail(9, 7, s)
        print(f" shared signing stack: event q={q:.1%}/yr, blind-sign s={s:.0%}: {mono:.2e}")
# diversified: 3 stacks x 3 signers; one stack event hits 3 signers -> need 4 more from independent p
p = 0.02
for q in (0.01,):
    for s in (0.8,):
        # stack event (any of 3 stacks, each q/3... keep total q): affected 3 signers each sign w.p. s; other 6 independent p
        tot = 0.0
        for a in range(0, 4):
            pa = comb(3, a) * s**a * (1-s)**(3-a)
            need = 7 - a
            tot += pa * binom_tail(6, need, p) if need <= 6 else 0.0
        print(f" 3 stacks x 3 signers: q={q:.0%}, s={s:.0%}, indep p={p:.0%}: {q*tot:.2e}")

print("\n== SIM 2: time to k-th signature (Monte Carlo, 200k incidents) ==")
N = 200_000
offsets = np.array([-8, -5, -3, 0, 1, 3, 5.5, 8, 9])  # UTC offsets of 9 signers

def simulate(offsets, pager=0.6, n=N):
    t0 = rng.uniform(0, 168, size=n)              # incident time, hours into week (UTC), 0 = Monday 00:00
    weekend = (t0 % 168) >= 120
    res = np.zeros((n, len(offsets)))
    for j, off in enumerate(offsets):
        local = (t0 + off) % 24
        asleep = (local >= 23) | (local < 7)
        # hours until 07:00 local
        until_wake = np.where(local >= 23, 31 - local, np.where(local < 7, 7 - local, 0.0))
        awake_resp = rng.lognormal(mean=log(0.25), sigma=0.9, size=n)     # median 15 min
        away_p = np.where(weekend, 0.20, 0.10)
        away = rng.random(n) < away_p
        away_delay = rng.lognormal(mean=log(6.0), sigma=0.8, size=n)      # median 6 h
        paged = rng.random(n) < pager
        page_delay = rng.lognormal(mean=log(1/3), sigma=0.7, size=n)      # median 20 min to wake
        sleep_delay = np.where(asleep, np.where(paged, page_delay, until_wake), 0.0)
        res[:, j] = sleep_delay + awake_resp + np.where(away, away_delay, 0.0)
    res.sort(axis=1)
    return res

def report(label, res):
    print(f" {label}")
    for k in (2, 3, 5, 7):
        t = res[:, k-1]
        print(f"   k={k}: median {np.median(t)*60:6.0f} min | p90 {np.percentile(t,90):5.2f} h | "
              f"P(<=15min) {np.mean(t<=0.25):5.1%} | P(<=1h) {np.mean(t<=1):5.1%} | P(<=4h) {np.mean(t<=4):5.1%}")

r_global = simulate(offsets)
report("9 signers spread over time zones, pager wakes 60%", r_global)
report("same, no pager (signers act only when awake)", simulate(offsets, pager=0.0))
report("all 9 in one time zone, pager wakes 60%", simulate(np.zeros(9)))
# awake count
t = rng.uniform(0, 24, size=N)
awake = np.zeros(N)
for off in offsets:
    local = (t + off) % 24
    awake += ~((local >= 23) | (local < 7))
print(f" spread council: mean awake {awake.mean():.2f} of 9; P(>=7 awake) {np.mean(awake>=7):.1%}; P(>=3 awake) {np.mean(awake>=3):.1%}")

print("\n== SIM 3: exit window budget (hours) ==")
window = 7*24
for label, parts in (
    ("plain user, honest sequencer", {"detect": 48, "proof+L1": 2}),
    ("plain user, censoring sequencer", {"detect": 48, "forced inclusion": 24, "proof+L1": 2}),
    ("vault user (72h), censoring sequencer", {"detect": 48, "vault delay": 72, "forced inclusion": 24, "proof+L1": 2}),
    ("vault user + one 72h pause", {"detect": 48, "pause": 72, "vault delay": 72, "forced inclusion": 24, "proof+L1": 2}),
    ("plain user + two chained pauses", {"detect": 48, "pause x2": 144, "forced inclusion": 24, "proof+L1": 2}),
):
    used = sum(parts.values())
    print(f" {label}: used {used} h, slack {window-used} h  {parts}")
print(f" pauses needed to cover the whole window: {ceil(window/72)}")

print("\n== SIM 4: vault cancel race, P(theft completes) ==")
med, sig = 6.0, 1.0   # owner detection latency lognormal, median 6h
def p_detect_later_than(h):
    if h <= 0: return 1.0
    return norm_sf((log(h) - log(med)) / sig)
for V in (24, 48, 72):
    honest = p_detect_later_than(V)
    cens = p_detect_later_than(V - 24)
    print(f" vault delay {V} h: honest sequencer {honest:.1%} | censoring sequencer (forced inclusion 24 h) {cens:.1%}")

print("\n== SIM 5: backlog after sequencer outage (scheduled share s, live share rho) ==")
for D in (3, 9, 14, 24):
    for s, rho in ((0.1, 0.6), (0.2, 0.6), (0.3, 0.6)):
        spare = 1 - rho - s
        clear = s * D / spare
        print(f" outage {D:2d} h, scheduled {s:.0%}, live {rho:.0%}: backlog = {s*D:4.1f} capacity-hours, saturated for {clear:5.1f} h after restart")

print("\n== SIM 6: forced-exit capacity over L1 ==")
gas_limit, blocks_day = 60e6, 7200
sig_bytes = 2420 + 64 + 1312
for share in (0.10, 0.25):
    for label, gas in (("classical forced tx (~100k gas)", 100e3),
                       ("hybrid PQ sig in calldata @16 gas/byte", 100e3 + sig_bytes*16),
                       ("hybrid PQ sig in calldata @40 gas/byte floor", 100e3 + sig_bytes*40)):
        per_day = gas_limit * blocks_day * share / gas
        print(f" L1 share {share:.0%}, {label}: {gas/1e3:5.0f}k gas -> {per_day/1e3:6.0f}k exits/day, 1M users in {1e6/per_day:4.1f} days")
print(f" auth bytes per hybrid forced tx: {sig_bytes}")

print("\n== SIM 7: bridge outflow limiter: loss bound = r * time_to_pause ==")
t7 = r_global[:, 6]; t3 = r_global[:, 2]
for r in (0.10, 0.15, 0.25):
    print(f" r={r:.0%}/day: need exit window >= {1/r:.1f} d | loss bound p90: k=7 -> {r*np.percentile(t7,90)/24:.2%} of TVL, k=3 -> {r*np.percentile(t3,90)/24:.2%}")
print(" no limiter: loss bound = 100% of TVL at any pause latency > 1 block")

print("\n== SIM 8: governance attack cost as share of market cap ==")
for L, w, tau in ((0.4, 0.5, 0.3), (0.4, 0.5, 0.6), (0.6, 0.75, 0.5)):
    cost = L * w * tau
    print(f" locked {L:.0%}, avg weight {w}, turnout {tau:.0%}: buy+max-lock {cost:.1%} of market cap to out-vote everyone")
print(" attack pays if  f_stuck * TVL > cost  ->  TVL/MarketCap > cost / f_stuck")
for cost in (0.06, 0.12, 0.225):
    for f in (0.1, 0.3):
        print(f"   cost {cost:.1%}, stuck share {f:.0%}: break-even TVL/MC = {cost/f:.2f}")

print("\n== SIM 9: break-even load and security budget ==")
eth_usd, l1_gwei = 3000.0, 0.5            # ASSUMPTIONS
verify_gas, proofs_day = 5e6, 24
settle = verify_gas * l1_gwei * 1e-9 * eth_usd * proofs_day
ops_day = 1_000_000 / 365
for margin_tx in (0.0005, 0.002, 0.01):
    be = (settle + ops_day) / margin_tx
    print(f" margin/tx ${margin_tx}: fixed ${settle+ops_day:,.0f}/day -> break-even {be/1e6:.2f}M tx/day = {be/86400:.1f} TPS")
for tps in (0.1, 1, 10, 100):
    m = tps*86400*0.002 - (settle + ops_day)
    print(f" at {tps:>5} TPS (margin $0.002/tx): margin ${m*365/1e6:7.2f}M/yr -> 20% security budget ${max(m,0)*0.2*365/1e6:5.2f}M/yr")
