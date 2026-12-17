class SimulationRunner:

    def __init__(self, data_provider, controller, model):
        self.data_provider = data_provider
        self.controller = controller
        self.model = model
        self.results = []

    def setup(self):
        print("Loading dataset...", flush=True)
        self.data_provider.load_data()

        network = self.data_provider.get_network_config()
        print("Loading Modelica model...", flush=True)
        self.model.setup(network)

    def run(self, limit=None):
        samples = self.data_provider.get_all_data()[:limit]
        decisions = [self.controller.allocate_heat(sample, None) for sample in samples]
        outputs = self.model.simulate(samples, decisions)
        self.results = [
            {"timestamp": sample.timestamp, "result": result}
            for sample, result in zip(samples, outputs, strict=True)
        ]
        return self.results
