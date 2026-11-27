"""Part C (ii), step 1: quantize weights and build a pure-integer model of the CNN.

Every layer is a matrix multiply (im2col for the convs). ReLU, requantizing shift,
max-pool and argmax are done outside the systolic array.
Importable: export_data.py and check_accuracy.py reuse these functions.

Run directly:  python quantize_and_model.py   -> calibrates shifts, saves params.npz,
               prints float vs integer model accuracy.
"""
import json
import numpy as np

# ------------------------------------------------------------------ helpers
def quant_w(w):
    """symmetric int8: scale so max |w| -> 127"""
    scale = 127.0 / np.max(np.abs(w))
    return np.round(w * scale).astype(np.int32)


def im2col(img, k=3):
    """img (H,W,C) -> (num_patches, k*k*C); patch element order is (kh, kw, c),
    matching W.reshape(-1, cout) of a Keras kernel of shape (kh, kw, cin, cout)."""
    H, W, C = img.shape
    rows = []
    for i in range(H - k + 1):
        for j in range(W - k + 1):
            rows.append(img[i:i + k, j:j + k, :].reshape(-1))
    return np.array(rows, dtype=np.int32)


def maxpool2(x):
    """2x2 max-pool, stride 2, odd edge dropped (same as Keras 'valid')."""
    H, W, C = x.shape
    x = x[:H // 2 * 2, :W // 2 * 2, :]
    return x.reshape(H // 2, 2, W // 2, 2, C).max(axis=(1, 3))


def requant(x, shift):
    """int32 (already >= 0 after ReLU) -> 0..127 using a right shift"""
    return np.clip(x >> shift, 0, 127)


# ------------------------------------------------------------------ integer model
def infer_int(img28, params, matmul=np.matmul):
    """Integer inference for one 28x28 uint8 image.
    `matmul(P, W)` is a hook: export_data.py replaces it to record every
    matrix multiplication that would run on the systolic array."""
    W1, W2, D1, D2 = params['W1'], params['W2'], params['D1'], params['D2']
    s = params['shifts']

    x = (img28 // 2).astype(np.int32)[..., None]            # pixels 0..127

    y1 = matmul(im2col(x), W1)                              # (676, 5)
    y1 = requant(np.maximum(y1, 0), s[0]).reshape(26, 26, 5)
    y1 = maxpool2(y1)                                       # (13, 13, 5)

    y2 = matmul(im2col(y1), W2)                             # (121, 10)
    y2 = requant(np.maximum(y2, 0), s[1]).reshape(11, 11, 10)
    y2 = maxpool2(y2)                                       # (5, 5, 10)

    f = y2.reshape(1, -1)                                   # (1, 250), HWC flatten
    h = matmul(f, D1)                                       # (1, 128)
    h = requant(np.maximum(h, 0), s[2])

    out = matmul(h, D2)                                     # (1, 10) int32 scores
    return int(np.argmax(out)), out


def shift_for(peak):
    """smallest right shift that brings `peak` into 0..127"""
    s = 0
    while (int(peak) >> s) > 127:
        s += 1
    return s


def calibrate(images, params):
    """pick the 3 requantizing shifts from the largest activations seen"""
    W1, W2, D1 = params['W1'], params['W2'], params['D1']
    shifts = []
    # layer 1
    peak = max(np.maximum(im2col((im // 2).astype(np.int32)[..., None]) @ W1, 0).max()
               for im in images)
    shifts.append(shift_for(peak))
    # layer 2 (uses shift 1)
    peak = 0
    for im in images:
        x = (im // 2).astype(np.int32)[..., None]
        y1 = maxpool2(requant(np.maximum(im2col(x) @ W1, 0), shifts[0]).reshape(26, 26, 5))
        peak = max(peak, np.maximum(im2col(y1) @ W2, 0).max())
    shifts.append(shift_for(peak))
    # layer 3 (uses shifts 1, 2)
    peak = 0
    for im in images:
        x = (im // 2).astype(np.int32)[..., None]
        y1 = maxpool2(requant(np.maximum(im2col(x) @ W1, 0), shifts[0]).reshape(26, 26, 5))
        y2 = maxpool2(requant(np.maximum(im2col(y1) @ W2, 0), shifts[1]).reshape(11, 11, 10))
        peak = max(peak, np.maximum(y2.reshape(1, -1) @ D1, 0).max())
    shifts.append(shift_for(peak))
    return shifts


def load_params(path='params.npz'):
    d = np.load(path)
    return {'W1': d['W1'], 'W2': d['W2'], 'D1': d['D1'], 'D2': d['D2'],
            'shifts': [int(v) for v in d['shifts']]}


if __name__ == '__main__':
    from tensorflow import keras
    model = keras.models.load_model('cnn1.keras')
    (xtr, ytr), (xte, yte) = keras.datasets.mnist.load_data()

    W1f = model.get_layer('conv1').get_weights()[0]    # (3,3,1,5)
    W2f = model.get_layer('conv2').get_weights()[0]    # (3,3,5,10)
    D1f = model.get_layer('dense1').get_weights()[0]   # (250,128)
    D2f = model.get_layer('dense2').get_weights()[0]   # (128,10)
    params = {'W1': quant_w(W1f.reshape(-1, W1f.shape[-1])),    # (9, 5)
              'W2': quant_w(W2f.reshape(-1, W2f.shape[-1])),    # (45, 10)
              'D1': quant_w(D1f),
              'D2': quant_w(D2f)}
    for k, v in params.items():
        assert np.abs(v).max() <= 127, k

    params['shifts'] = calibrate(xtr[:300], params)
    print('shifts per layer:', params['shifts'])
    np.savez('params.npz', **{k: v for k, v in params.items() if k != 'shifts'},
             shifts=np.array(params['shifts']))

    N = 1000
    xf = (xte[:N].astype('float32') / 255.0)[..., None]
    float_acc = (model.predict(xf, verbose=0).argmax(1) == yte[:N]).mean()
    int_acc = np.mean([infer_int(xte[i], params)[0] == yte[i] for i in range(N)])
    print(f'float model accuracy   on {N} test images: {float_acc:.3f}')
    print(f'integer model accuracy on {N} test images: {int_acc:.3f}')
