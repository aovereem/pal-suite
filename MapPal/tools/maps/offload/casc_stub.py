# stub: serves the files rec.py recorded on the device
import pickle, os
class Casc:
    def __init__(self, D, C): self.R = pickle.load(open(os.environ['REC_PKL'], 'rb'))
    def read_fdid(self, f): return self.R[f]
