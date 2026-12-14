#!/usr/bin/env python3
"""Sum v1 security-budget simulator.

Research question: when can a data-demand-funded sovereign L1 pay for its own security?

Pure standard library. Run:  python3 sim.py            (writes results.csv, prints a summary)
                             python3 sim.py --k 40 --L 50   (override any parameter)

All dollar figures are illustrative assumptions for learning, not forecasts.
"""
from __future__ import annotations

import argparse
import csv
import json
from dataclasses import dataclass, asdict, replace
from pathlib import Path

YEARS = 10
M = 1_000_000  # one million


@dataclass(frozen=True)
class Params:
    # --- demand (USD per year spent on Data Credits) ---
    d0: float = 0.2 * M        # year-1 demand
    g: float = 0.50            # annual growth of demand
    # --- market valuation of the circulating supply ---
    k: float = 20.0            # revenue multiple: fundamental value = k * D
    p0: float = 20 * M         # speculative premium at launch (USD)
    half_life: float = 2.0     # years for the premium to halve
    # --- security ---
    s: float = 0.40            # share of circulating supply that is staked
    L: float = 20.0            # value of contracts relying on the data, as a multiple of D
    delta: float = 1.0         # share of the attacking stake's value the attacker loses (0..1)
    # --- validators ---
    n_validators: int = 25
    opex: float = 20_000.0     # USD per validator per year (assumption)
    take: float = 0.15         # share of staking rewards kept by operators (commission + self-stake)
    fee_share: float = 0.0     # share of Data Credit revenue paid to stakers instead of burned
    # --- supply (tokens) ---
    tge_float: float = 85 * M          # circulating at launch
    vest_total: float = 565 * M        # rest of the 650M non-emission allocation
    vest_years: int = 4                # unlocks linearly over this many years
    bme_first: float = 60 * M          # BME emission to sensor operators, year 1
    bme_last: float = 10 * M           # ... year 10 (linear; totals 350M)
    stake_first: float = 30 * M        # staking inflation, year 1
    stake_last: float = 20 * M         # ... year 10 (linear)


SCENARIOS = {
    "bear": dict(d0=0.05 * M, g=0.20),
    "base": dict(d0=0.2 * M, g=0.50),
    "bull": dict(d0=0.5 * M, g=0.80),
}


def linear(first: float, last: float, t: int) -> float:
    """Value in year t (1..YEARS) of a schedule moving linearly from first to last."""
    return first + (last - first) * (t - 1) / (YEARS - 1)


def simulate(p: Params) -> list[dict]:
    rows = []
    supply = p.tge_float
    for t in range(1, YEARS + 1):
        demand = p.d0 * (1 + p.g) ** (t - 1)
        premium = p.p0 * 0.5 ** ((t - 1) / p.half_life)
        mcap = p.k * demand + premium

        unlock = p.vest_total / p.vest_years if t <= p.vest_years else 0.0
        bme = linear(p.bme_first, p.bme_last, t)
        stake_infl = linear(p.stake_first, p.stake_last, t)
        gross = unlock + bme + stake_infl

        mid_supply = supply + 0.5 * gross          # average supply during the year
        price = mcap / mid_supply
        burn = (1 - p.fee_share) * demand / price  # tokens burned to mint Data Credits
        fee_to_stakers = p.fee_share * demand      # USD routed to stakers, not burned
        end_supply = supply + gross - burn

        staked_usd = p.s * mcap
        coc_halt = p.delta * staked_usd / 3        # stop the chain: 1/3 of voting power
        coc_false = p.delta * staked_usd * 2 / 3   # finalize a false judgment: 2/3
        pfc = p.L * demand
        margin = coc_false / pfc if pfc else float("inf")

        security_spend = stake_infl * price        # USD of dilution paid to stakers
        operator_income = p.take * (security_spend + fee_to_stakers)
        sustainable = int(operator_income // p.opex)

        rows.append({
            "year": t,
            "demand_usd": demand,
            "premium_usd": premium,
            "mcap_usd": mcap,
            "k_effective": mcap / demand,
            "price_usd": price,
            "supply_end": end_supply,
            "burn_tokens": burn,
            "burn_share": burn / mid_supply,                 # equals (1 - fee_share) * demand / mcap
            "emission_share": (bme + stake_infl) / mid_supply,
            "net_supply_change": (end_supply - supply) / supply,
            "net_ex_unlock": (bme + stake_infl - burn) / mid_supply,
            "staked_usd": staked_usd,
            "coc_halt_usd": coc_halt,
            "coc_false_usd": coc_false,
            "pfc_usd": pfc,
            "safety_margin": margin,                         # >= 1 means CoC >= PfC
            "max_safe_L": coc_false / demand,
            "security_spend_usd": security_spend,
            "security_cost_ratio": security_spend / demand,  # > 1: security costs more than revenue
            "validators_sustainable": sustainable,
            "validators_ok": sustainable >= p.n_validators,
        })
        supply = end_supply
    return rows


def first_year(rows: list[dict], test) -> int | None:
    """First year from which `test` holds for every remaining year."""
    for i, r in enumerate(rows):
        if all(test(x) for x in rows[i:]):
            return r["year"]
    return None


def summarize(rows: list[dict], p: Params) -> dict:
    return {
        "demand_y1": rows[0]["demand_usd"],
        "demand_y10": rows[-1]["demand_usd"],
        "mcap_y1": rows[0]["mcap_usd"],
        "mcap_min": min(r["mcap_usd"] for r in rows),
        "mcap_min_year": min(rows, key=lambda r: r["mcap_usd"])["year"],
        "mcap_y10": rows[-1]["mcap_usd"],
        "price_y1": rows[0]["price_usd"],
        "price_min": min(r["price_usd"] for r in rows),
        "price_y10": rows[-1]["price_usd"],
        "safe_from_year": first_year(rows, lambda r: r["safety_margin"] >= 1),
        "unsafe_years": [r["year"] for r in rows if r["safety_margin"] < 1],
        "deflation_from_year": first_year(rows, lambda r: r["net_ex_unlock"] < 0),
        "validators_ok_from_year": first_year(rows, lambda r: r["validators_ok"]),
        "validators_min": min(r["validators_sustainable"] for r in rows),
        "security_cost_ratio_y1": rows[0]["security_cost_ratio"],
        "security_cost_ratio_y10": rows[-1]["security_cost_ratio"],
        "cost_ratio_below_1_from_year": first_year(rows, lambda r: r["security_cost_ratio"] <= 1),
        "safe_L_ceiling_long_run": p.delta * (2 / 3) * p.s * p.k,
    }


def thresholds(p: Params, year: int = YEARS) -> dict:
    """Closed-form limits once the launch premium has faded (mcap ~= k * D)."""
    rows = simulate(p)
    r = rows[year - 1]
    mid_supply = r["burn_tokens"] / r["burn_share"]
    i = linear(p.stake_first, p.stake_last, year) / mid_supply      # staking inflation rate
    e = r["emission_share"]                                          # BME + staking emission rate
    return {
        "staking_inflation_rate": i,
        "emission_rate": e,
        # safety: delta * (2/3) * s * k >= L
        "L_ceiling": p.delta * (2 / 3) * p.s * p.k,
        # security spend <= revenue: i * k + fee_share <= 1
        "k_max_affordable": (1 - p.fee_share) / i if i else float("inf"),
        "L_ceiling_if_affordable": p.delta * (2 / 3) * p.s * (1 - p.fee_share) / i if i else float("inf"),
        # net deflation: (1 - fee_share) / k > e
        "k_max_deflation": (1 - p.fee_share) / e,
        # validators: take * i * mcap >= N * opex
        "mcap_min_validators": p.n_validators * p.opex / (p.take * i),
        "demand_min_validators": p.n_validators * p.opex / (p.take * (i * p.k + p.fee_share)),
    }


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    for name, default in asdict(Params()).items():
        if name in ("d0", "g"):
            continue  # set by scenario
        ap.add_argument(f"--{name}", type=type(default), default=None)
    ap.add_argument("--out", default=str(Path(__file__).with_name("results.csv")))
    args = ap.parse_args()
    overrides = {k: v for k, v in vars(args).items() if k != "out" and v is not None}

    all_rows, summary = [], {}
    for name, sc in SCENARIOS.items():
        p = replace(Params(), **sc, **overrides)
        rows = simulate(p)
        summary[name] = summarize(rows, p)
        summary[name]["thresholds_y10"] = thresholds(p)
        all_rows += [{"scenario": name, **r} for r in rows]

    with open(args.out, "w", newline="") as f:
        w = csv.DictWriter(f, fieldnames=list(all_rows[0]))
        w.writeheader()
        w.writerows(all_rows)
    Path(args.out).with_suffix(".summary.json").write_text(json.dumps(summary, indent=2))

    print(f"wrote {args.out}")
    for name, s in summary.items():
        print(f"\n[{name}]")
        for key, val in s.items():
            if isinstance(val, dict):
                print(f"  {key}:")
                for k2, v2 in val.items():
                    print(f"    {k2:28s} {v2:,.4f}")
            elif isinstance(val, float):
                print(f"  {key:30s} {val:,.3f}")
            else:
                print(f"  {key:30s} {val}")


if __name__ == "__main__":
    main()
