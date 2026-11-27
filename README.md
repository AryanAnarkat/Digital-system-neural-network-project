# CNN Inference on a Systolic Array (EE 224 Digital Systems Project)

Verilog implementation of a MAC processing element and a 4×4 systolic array, used to run inference of an MNIST convolutional neural network by turning every layer into matrix multiplications.

Course project, EE 224 Digital Systems, Semester 1, 2026–2027.

## Project overview

| Part | What it does |
|---|---|
| **A** | Verilog MAC processing element (PE) with a self-checking testbench |
| **B** | 4×4 systolic array built structurally from 16 PEs; matrix multiplication with skewed inputs (4×4 by 4×4 and 4×8 by 8×4) and minimum clock-cycle count |
| **C** | CNN trained on MNIST in Python, quantised to 8-bit integers, converted to matrix multiplications (im2col), tiled onto the 4×4 array and simulated in Verilog |

## Key results

- Minimum clock cycles for the 4×4 array: **K + M + N − 2** (K+6 for 4×4), so **10 cycles** for 4×4 by 4×4 and **14 cycles** for 4×8 by 8×4.
- CNN: conv(5, 3×3) → maxpool → conv(10, 3×3) → maxpool → dense(128) → dense(10), no biases so each layer is a pure matrix multiplication.
- Hardware accuracy on 100 test images (10 per digit): _fill in_

## Repository structure

Adjust this to match your folders.

```
.
├── PE.v                    # MAC processing element (Part A)
├── testbench.v             # PE testbench
├── systolic_array.v        # M x N structural systolic array (Part B)
├── tb_systolic.v           # array testbench (set K = 4 or K = 8)
├── tb_trace.v              # optional: multiply matrices read from text files
├── tb_layer.v              # Part C: streams one CNN layer through the array
├── cnn.py                  # train the CNN, plot accuracy vs epoch
├── quantize.py             # quantise weights, im2col, integer model
├── export.py               # export test images and weights as hex files
├── ceck_accuray.py         # accuracy from the hardware simulation output
├── gen_matrices.py         # random matrices in trace format (Part B)
└── report/                 # final PDF report
```

## Requirements

- A Verilog simulator (Vivado XSim, ModelSim, Quartus or similar)
- Python 3.11 or 3.12
- Python packages:

```
pip install tensorflow numpy matplotlib
```

## How to run

### Part A: processing element
1. Add `PE.v` as a design source and `testbench.v` as a simulation source.
2. Run the behavioural simulation. The console should end with `PASS`.

### Part B: systolic array
1. Add `PE.v` and `systolic_array.v` as design sources, and `tb_systolic.v` as the simulation top.
2. Run with `K = 4` (expected 10 cycles), then with `K = 8` (expected 14 cycles). `M` and `N` stay at 4.

Optional, with your own matrices:
```
python gen_matrices.py 4 8 4 -8 8        # M K N low high -> A.txt, B.txt, C_expected.txt
```
Run `tb_trace.v` in the simulator, then:
```
python gen_matrices.py check
```

### Part C: CNN on the array
Run the Python scripts from the same folder, in this order:

```
python cnn.py            # trains, saves cnn1.keras and accuracy_vs_epoch.png
python quantize.py       # saves params.npz, prints float vs integer accuracy
python export.py         # writes layerN_A.hex, layerN_B.hex, layerN_C.hex, labels.npy
```

Then simulate each layer with `tb_layer.v` (design sources `PE.v`, `systolic_array.v`). Set the parameters and file names for each layer:

| Layer | RP | KK | CP |
|---|---|---|---|
| 1 (conv1)  | 676 | 9   | 8   |
| 2 (conv2)  | 124 | 45  | 12  |
| 3 (dense1) | 4   | 250 | 128 |
| 4 (dense2) | 4   | 128 | 12  |

Each run should end with `PASS` and 0 mismatches. Finally:

```
python ceck_accuray.py path/to/layer4_out.txt
```

## How the mapping works

- **Quantisation:** weights are scaled to signed 8-bit (largest weight → 127); input pixels are halved to fit 0–127; activations are brought back to 8 bits with a per-layer right shift.
- **im2col:** each convolution becomes (patch matrix) × (kernel matrix): conv1 is (676×9)×(9×5), conv2 is (121×45)×(45×10); the dense layers are (1×250)×(250×128) and (1×128)×(128×10).
- **Tiling:** matrices are zero-padded to multiples of 4 and split into 4×4 tiles. Each tile streams for K+6 cycles through the output-stationary array.
- **Outside the array:** ReLU, the rescaling shift, max-pooling and argmax.

## Authors
- Aryan Anarkat
- Advay Sangrulkar