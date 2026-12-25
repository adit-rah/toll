"""The folder everything is in, and small files that are written whole or not at all."""
import json
import os

PLACES = ("state", "slots", "tmp", "out", "logs", "tools", "home", "apps", "answers")


class Folder:
    def __init__(self, root):
        self.root = os.path.realpath(root)
        for name in PLACES:
            os.makedirs(self.at(name), exist_ok=True)

    def at(self, *parts):
        return os.path.join(self.root, *parts)

    def read(self, name, otherwise):
        try:
            with open(self.at("state", name)) as file:
                return json.load(file)
        except (FileNotFoundError, ValueError):
            return otherwise

    def write(self, name, value):
        # A full disk or a crash leaves the file as it was.
        path = self.at("state", name)
        fresh = path + ".new"
        try:
            with open(fresh, "w") as file:
                json.dump(value, file)
                file.flush()
                os.fsync(file.fileno())
            os.replace(fresh, path)
        except OSError:
            if os.path.exists(fresh):
                os.remove(fresh)
            raise
