# rec.py OUT.pkl <plan.py args...>: run plan.py, saving every CASC file it reads (fdid -> bytes) so the heavy part can run elsewhere
import sys, os, pickle, atexit, runpy
T = os.path.expanduser('~/terrain'); sys.path.insert(0, T)
import casc
REC = {}; _o = casc.Casc.read_fdid
def rd(self, f):
    if f not in REC: REC[f] = _o(self, f)
    return REC[f]
casc.Casc.read_fdid = rd
out = sys.argv[1]
atexit.register(lambda: (pickle.dump(REC, open(out, 'wb')), print('saved', len(REC), 'files', sum(map(len, REC.values())), file=sys.stderr)))
sys.argv = [os.path.join(T, 'plan.py')] + sys.argv[2:]
runpy.run_path(sys.argv[0], run_name='__main__')
