#!/usr/bin/env python3
"""Scenario-only CI cost and capacity calculator."""
import argparse
import json
import math
from pathlib import Path


def calculate(days, hours, interval, jobs, job_minutes, config):
    if not all(math.isfinite(v) and v > 0 for v in (days, hours, interval, jobs, job_minutes)):
        raise ValueError("Workload values must be finite and positive")
    if days > 31 or hours > 24 or int(days) != days or int(jobs) != jobs:
        raise ValueError("Invalid days, hours or job count")
    workflows = days * math.floor(hours * 60 / interval)
    demand = workflows * jobs
    window_minutes = days * hours * 60
    rows = []
    for provider in config["providers"]:
        duration = job_minutes * provider["duration_multiplier"]
        slots = provider["slots"]
        if not math.isfinite(duration) or duration <= 0 or int(slots) != slots or slots <= 0:
            raise ValueError("Duration and integer slots must be positive")
        # Fluid approximation; arrivals, dependencies and startup are not simulated.
        capacity = math.floor(window_minutes * slots / duration)
        completed = min(demand, capacity)
        kind = provider["kind"]
        billed = None
        if kind == "managed":
            increment = provider["increment_minutes"]
            if increment <= 0:
                raise ValueError("Billing increment must be positive")
            billed = completed * math.ceil(duration / increment) * increment
            cost = max(0, billed * provider["rate"] - provider["credit"])
        elif kind == "fixed":
            cost = provider["monthly_eur"] * config["eur_usd"]
        elif kind == "home":
            cost = (provider["average_watts"] / 1000 * days * hours
                    * config["electricity_uah_kwh"] / config["usd_uah"])
        else:
            raise ValueError("Unknown provider kind")
        rows.append({
            "provider": provider["name"], "slots": slots,
            "duration_minutes": duration, "demand_jobs": demand,
            "capacity_jobs": capacity, "completed_jobs_estimate": completed,
            "backlog_jobs_estimate": demand - completed,
            "offered_load_ratio": demand * duration / (window_minutes * slots),
            "billed_minutes_estimate": billed,
            "monthly_compute_usd": round(cost, 4),
            "usd_per_1000_completed_jobs": round(cost * 1000 / completed, 4) if completed else None,
            "can_fit_working_window": completed == demand,
        })
    return {"workflows": workflows, "jobs": demand, "working_window_minutes": window_minutes,
            "reference_job_minutes": job_minutes, "providers": rows,
            "assumptions": config}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--days", type=int, default=22)
    parser.add_argument("--hours", type=float, default=10)
    parser.add_argument("--interval", type=float, default=10)
    parser.add_argument("--jobs", type=int, default=5)
    parser.add_argument("--job-minutes", type=float, default=3)
    parser.add_argument("--config", type=Path, default=Path(__file__).with_name("providers.json"))
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    result = calculate(args.days, args.hours, args.interval, args.jobs,
                       args.job_minutes, json.loads(args.config.read_text()))
    output = json.dumps(result, indent=2, allow_nan=False) + "\n"
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(output)
    print(output, end="")


if __name__ == "__main__":
    main()
