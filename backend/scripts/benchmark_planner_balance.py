"""Compare first-solution and guided-search day balance on test fixtures."""
import argparse
import json
import sys
import time
from pathlib import Path

from ortools.constraint_solver import pywrapcp


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    backend = Path(__file__).resolve().parents[1]
    sys.path.insert(0, str(backend))
    sys.path.insert(0, str(backend / "tests"))
    from test_day_aware_planner import day, fixture, solve

    solve_original = pywrapcp.RoutingModel.SolveWithParameters

    def first_solution(model, parameters, *options):
        parameters.solution_limit = 1
        return solve_original(model, parameters, *options)

    results = []
    try:
        for mode, solve_method in (("first_solution", first_solution), ("guided_search", solve_original)):
            pywrapcp.RoutingModel.SolveWithParameters = solve_method
            for count in (5, 10, 15):
                for budget in (0.1, 1):
                    days = [day(n) for n in range(1, 6)]
                    places, saved = fixture(["park"] * count)
                    started = time.perf_counter()
                    result = solve(days, places, saved, seconds=budget)
                    results.append({
                        "mode": mode,
                        "count": count,
                        "budget_seconds": budget,
                        "loads": [sum(stop.day_number == d.day_number for stop in result.optimized_places)
                                  for d in days],
                        "elapsed_seconds": time.perf_counter() - started,
                    })
    finally:
        pywrapcp.RoutingModel.SolveWithParameters = solve_original
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with args.out.open("x", encoding="utf-8") as report:
        json.dump(results, report, indent=2)


if __name__ == "__main__":
    main()
