# Shortest walk on a Blender walk graph between world points (nearest standing spot to each; swimming costs 3x).
# Usage: python3 route.py <walk.npz> x,y[,z] x,y[,z] [x,y ...] <out.npy>   (several points = legs in order)
import sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
w = np.load(sys.argv[1]); N, E = w['nodes'].astype(np.float64), w['edges']; X0, X1, Y0, Y1, C = w['area']
P = np.stack([X0 + (N[:, 0] + .5) * C, Y0 + (N[:, 1] + .5) * C, N[:, 2]], 1)
L = np.linalg.norm(P[E[:, 0]] - P[E[:, 1]], axis=1)
if N.shape[1] > 4: L = L * np.where((N[E[:, 0], 4] > 0) | (N[E[:, 1], 4] > 0), 3.0, 1.0)
G = coo_matrix((L, (E[:, 0], E[:, 1])), shape=(len(P), len(P))).tocsr()
cm = w['comp']; u_, c_ = np.unique(cm, return_counts=True); MAIN = cm == u_[np.argmax(c_)]
def near(s):   # nearest standing spot in the main walkable area
    v = list(map(float, s.split(','))); d2 = (P[:, 0] - v[0]) ** 2 + (P[:, 1] - v[1]) ** 2 + np.where(MAIN, 0, 1e12)
    if len(v) > 2: d2 = d2 + (P[:, 2] - v[2]) ** 2
    return int(np.argmin(d2))
pts = [near(s) for s in sys.argv[2:-1]]; full = []; total = 0
for a, b in zip(pts, pts[1:]):
    dist, pred = dijkstra(G, directed=False, indices=a, return_predecessors=True, limit=np.inf)
    if not np.isfinite(dist[b]): print('no way', sys.argv[2:-1]); sys.exit(1)
    path = [b]
    while path[-1] != a: path.append(pred[path[-1]])
    full += path[::-1]; total += dist[b]
full = np.array(full)
R = P[full]
np.save(sys.argv[-1], R[::3] if len(R) > 6 else R)
print('cost %.0f yd, %d spots, inside models %d%%, swimming %d%%' % (total, len(R), 100 * N[full, 3].mean(), 100 * (N[full, 4].mean() if N.shape[1] > 4 else 0)))
