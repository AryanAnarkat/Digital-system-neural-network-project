"""Part C (ii), step 2: pick 100 test images (10 per digit), run the integer model while
recording every matrix multiplication, and write padded hex files for tb_layer.v.

Needs params.npz from quantize_and_model.py.  Output goes to ../data/
  layerN_A.hex : stacked, row-padded input matrices   (NIMG * RP * KK values, int8)
  layerN_B.hex : column-padded weight matrix          (KK * CP values, int8)
  layerN_C.hex : golden outputs from Python           (NIMG * RP * CP values, int32)
"""
import os
import numpy as np
from tensorflow import keras
from quantize import infer_int, load_params

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data')
os.makedirs(DATA, exist_ok=True)

params = load_params('params.npz')
(_, _), (x_test, y_test) = keras.datasets.mnist.load_data()

idx = np.concatenate([np.where(y_test == d)[0][:10] for d in range(10)])
labels = y_test[idx]
NIMG = len(idx)
np.save(os.path.join(DATA, 'labels.npy'), labels)
np.save(os.path.join(DATA, 'idx.npy'), idx)

# record (P, W, C) of the 4 matmuls for every image
records = [[] for _ in range(4)]
for i in idx:
    log = []

    def rec(P, Wm):
        C = P @ Wm
        log.append((P, Wm, C))
        return C

    infer_int(x_test[i], params, matmul=rec)
    for l in range(4):
        records[l].append(log[l])


def pad4(M, rows=False, cols=False):
    r = (-M.shape[0]) % 4 if rows else 0
    c = (-M.shape[1]) % 4 if cols else 0
    return np.pad(M, ((0, r), (0, c)))


def hex8(a):
    return '\n'.join(f'{int(v) & 0xFF:02x}' for v in a.flatten())


def hex32(a):
    return '\n'.join(f'{int(v) & 0xFFFFFFFF:08x}' for v in a.flatten())


for l in range(4):
    As = [pad4(P, rows=True) for (P, Wm, C) in records[l]]
    Bp = pad4(records[l][0][1], cols=True)
    Gs = [pad4(C, rows=True, cols=True) for (P, Wm, C) in records[l]]
    assert all(np.abs(a).max() <= 127 for a in As), 'activation exceeds int8'
    assert np.abs(Bp).max() <= 127, 'weight exceeds int8'
    n = l + 1
    open(os.path.join(DATA, f'layer{n}_A.hex'), 'w').write(hex8(np.stack(As)))
    open(os.path.join(DATA, f'layer{n}_B.hex'), 'w').write(hex8(Bp))
    open(os.path.join(DATA, f'layer{n}_C.hex'), 'w').write(hex32(np.stack(Gs)))
    print(f'layer{n}: RP={As[0].shape[0]} KK={As[0].shape[1]} CP={Bp.shape[1]} '
          f'NIMG={NIMG}  max|acc|={max(np.abs(g).max() for g in Gs)}')
print('files written to', os.path.abspath(DATA))