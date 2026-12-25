"""How long the last jobs took, and so how long the line is."""
USUAL = {"compile": 60, "test": 60, "render": 180}


class Took:
    def __init__(self, folder):
        self.folder = folder

    def add(self, kind, seconds):
        took = self.folder.read("took.json", {})
        took[kind] = (took.get(kind, []) + [seconds])[-20:]
        self.folder.write("took.json", took)

    def minutes(self, jobs):
        """Tests and compiles share one line, and pictures have the other beside it."""
        took = self.folder.read("took.json", {})
        usual = {kind: sum(took[kind]) / len(took[kind]) if took.get(kind) else otherwise
                 for kind, otherwise in USUAL.items()}
        building = sum(usual["test" if job["kind"] == "test" else "compile"] for job in jobs)
        drawing = usual["render"] * sum(job["kind"] == "render" for job in jobs)
        return round(max(building, drawing) / 60)
