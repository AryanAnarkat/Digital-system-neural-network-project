"""Part C (ii), step 3: accuracy of the systolic-array simulation.
Reads layer4_out.txt written by tb_layer.v (lines: img row col hex32)
Usage: python check_accuracy.py [path/to/layer4_out.txt]
"""
import os
import sys
import numpy as np
from quantize import load_params, infer_int
from tensorflow import keras

DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data')
fn = sys.argv[1] if len(sys.argv) > 1 else '../hw_out/layer4_out.txt'

labels = np.load(os.path.join(DATA, 'labels.npy'))
idx = np.load(os.path.join(DATA, 'idx.npy'))
NIMG = len(labels)

S = np.zeros((NIMG, 10), dtype=np.int64)
for line in open(fn):
    im, r, c, h = line.split()
    im, r, c = int(im), int(r), int(c)
    if r == 0 and c < 10:                       # row 0 = the real output row
        v = int(h, 16)
        S[im, c] = v - (1 << 32) if v >= (1 << 31) else v
pred_hw = S.argmax(axis=1)

# compare with the pure-python integer model on the same images
params = load_params('params.npz')
(_, _), (x_test, _) = keras.datasets.mnist.load_data()
pred_py = np.array([infer_int(x_test[i], params)[0] for i in idx])

print(f'systolic-array accuracy on {NIMG} images: {(pred_hw == labels).mean():.3f}')
print(f'python integer-model accuracy          : {(pred_py == labels).mean():.3f}')
print(f'hardware vs python predictions agree on {(pred_hw == pred_py).sum()}/{NIMG} images')
print('per-digit correct (10 images each):',
      [int(((pred_hw == labels) & (labels == d)).sum()) for d in range(10)])
