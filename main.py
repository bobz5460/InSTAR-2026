import argparse
from pathlib import Path

from simulation import SimulationRunner
from controller import Controller
from modelica_interface import ModelicaInterface
from data_provider import CsvDataProvider


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--limit", type=int, help="Run only the first N 15-minute samples")
    args = parser.parse_args()
    if args.limit is not None and args.limit < 1:
        parser.error("--limit must be positive")

    dataset = Path(__file__).resolve().parent / "datasets" / (
        "InSTAR_Combined_Virginia_HeatingDemand_Weather_NRELDataCenterHeat_2018_15min_SYNTHETIC_DC.csv"
    )
    print("Starting OpenModelica...", flush=True)
    simulation = SimulationRunner(CsvDataProvider(dataset), Controller(), ModelicaInterface())
    simulation.setup()
    results = simulation.run(args.limit)
    print(f"Simulated {len(results):,} samples.")
    print(results[-1])


if __name__ == "__main__":
    main()
