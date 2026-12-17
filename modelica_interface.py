import csv
import json
import os
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

from OMPython import OMCSessionLocal


class ModelicaInterface:
    def __init__(self, output_path=None):
        self.omc = OMCSessionLocal()
        self.output_path = output_path
        self.model = None
        self.model_name = ""
        self.network = None

    def setup(self, network):
        model_path = Path(__file__).resolve().parent / "models" / "DataCenterHeatReuse.mo"
        self.load_model(model_path)
        self.network = network

    def load_model(self, model_path):
        model_path = Path(model_path).resolve()
        modelica_path = json.dumps(model_path.as_posix(), ensure_ascii=False)
        if not self.omc.sendExpression(f"loadFile({modelica_path})"):
            error = self.omc.sendExpression("getErrorString()")
            raise RuntimeError(f"OpenModelica could not load {model_path}: {error}")

        self.model = model_path
        self.model_name = model_path.stem

    def simulate(self, samples, decisions):
        if self.model is None:
            raise ValueError("Model is not loaded.")
        if not samples:
            return []

        start = samples[0].timestamp
        times = [int((sample.timestamp - start).total_seconds()) for sample in samples]
        inputs = [self._inputs(sample, allocation) for sample, allocation in zip(samples, decisions, strict=True)]
        stop_time = times[-1] or 900
        intervals = max(1, len(samples) - 1)
        outputs = (
            r"heat_exchanger_heat_W|"
            r"(data_center_heat_extracted_W|recovered_heat_W|heat_pump_heat_W|"
            r"supply_pipe_heat_loss_W|return_pipe_heat_loss_W|backup_heat_W|"
            r"backup_input_power_W|heat_pump_power_W|circulation_power_W|"
            r"heat_pump_COP|district_supply_temperature_K)\[[1-4]\]"
        )

        with TemporaryDirectory(prefix="instar-") as directory:
            workdir = Path(directory)
            with (workdir / "inputs.csv").open("w", newline="", encoding="utf-8") as stream:
                writer = csv.writer(stream)
                writer.writerow(["time", *inputs[0]])
                writer.writerows([time, *values.values()] for time, values in zip(times, inputs))
                if len(samples) == 1:
                    writer.writerow([stop_time, *inputs[0].values()])

            original_directory = self.omc.sendExpression("cd()")
            self.omc.sendExpression(f"cd({json.dumps(workdir.as_posix())})")
            try:
                print("Building Modelica model...", flush=True)
                executable, _ = self.omc.sendExpression(
                    f"buildModel({self.model_name}, stopTime={stop_time}, numberOfIntervals={intervals}, "
                    f'outputFormat="csv", variableFilter={json.dumps(outputs)})'
                )
                if not executable:
                    error = self.omc.sendExpression("getErrorString()")
                    raise RuntimeError(f"OpenModelica build failed:\n{error}")
                executable = workdir / executable
                env = os.environ.copy()
                if os.name == "nt":
                    executable = executable.with_suffix(".exe")
                    om_bin = Path(self.omc.sendExpression("getInstallationDirectoryPath()")) / "bin"
                    env["PATH"] = str(om_bin) + os.pathsep + env.get("PATH", "")

                print(f"Simulating {len(samples):,} samples...", flush=True)
                subprocess.run(
                    [str(executable), "-csvInput=inputs.csv", "-noEventEmit", "-r=results.csv"],
                    cwd=workdir,
                    env=env,
                    check=True,
                )
                result_path = workdir / "results.csv"
                with result_path.open(newline="", encoding="utf-8") as stream:
                    results = {
                        round(float(row.pop("time"))): {name: float(value) for name, value in row.items()}
                        for row in csv.DictReader(stream)
                    }
            finally:
                self.omc.sendExpression(f"cd({json.dumps(original_directory)})")

        if any(time not in results for time in times):
            raise RuntimeError("OpenModelica did not return every requested sample time.")
        ordered_results = [results[time] for time in times]
        if self.output_path is not None:
            self._export(samples, times, ordered_results)
        return ordered_results

    def _export(self, samples, times, results):
        path = Path(self.output_path)
        with_inputs = path.with_name(f"{path.stem}-with-inputs.csv")
        columns = list(results[0])
        districts = [f"heating_demand_W[{i}]" for i in range(1, len(samples[0].districts) + 1)]
        data_columns = ["available_heat_W", *districts, *columns]

        with path.open("w", newline="", encoding="utf-8") as model_file, with_inputs.open(
            "w", newline="", encoding="utf-8"
        ) as combined_file:
            model_writer = csv.writer(model_file, quoting=csv.QUOTE_NONNUMERIC)
            combined_writer = csv.writer(combined_file)
            model_writer.writerow(["time", *data_columns])
            combined_writer.writerow(["time", "timestamp", *data_columns])
            for sample, time, result in zip(samples, times, results, strict=True):
                values = [
                    sample.data_center.available_heat_W,
                    *(district.heating_demand_W for district in sample.districts),
                    *(result[column] for column in columns),
                ]
                model_writer.writerow([time, *values])
                combined_writer.writerow([time, sample.timestamp.isoformat(sep=" "), *values])

    def _inputs(self, sample, allocation):
        values = {
            "coolant_return_temperature_K": sample.data_center.coolant_return_temperature_K,
            "coolant_mass_flow_kg_s": sample.data_center.coolant_mass_flow_kg_s,
            "ground_temperature_K": sample.weather.ground_temperature_K,
        }
        water_cp = 4184
        nominal_cop = 4
        for i, (district, config) in enumerate(zip(sample.districts, self.network.districts, strict=True), 1):
            capacity = config.design_peak_demand_W
            demand = district.heating_demand_W
            # Set commands from nominal COP. OpenModelica solves the actual heat flows.
            source_heat = min(allocation[district.district_id], demand * (1 - 1 / nominal_cop))
            heat_pump_heat = source_heat / (1 - 1 / nominal_cop)
            values[f"recovery_mass_flow_kg_s[{i}]"] = source_heat / (water_cp * 14)
            values[f"district_mass_flow_kg_s[{i}]"] = demand / (water_cp * 25)
            values[f"return_temperature_K[{i}]"] = district.return_temperature_K
            values[f"heat_pump_command[{i}]"] = heat_pump_heat / capacity
            values[f"backup_heat_command[{i}]"] = (demand - heat_pump_heat) / capacity
        return values
