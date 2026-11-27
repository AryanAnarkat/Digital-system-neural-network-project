#!/usr/bin/env python3
"""Compare the hardware result C_hw.txt against a Python A x B reference."""
import argparse


def read_matrix(path):
    with open(path) as f:
        tokens = f.read().split()
    rows, cols = int(tokens[0]), int(tokens[1])
    vals = [int(t) for t in tokens[2:2 + rows * cols]]
    if len(vals) != rows * cols:
        raise SystemExit(f"{path}: expected {rows*cols} values, found {len(vals)}")
    return [vals[r * cols:(r + 1) * cols] for r in range(rows)]


def matmul(A, B):
    K = len(B)
    return [[sum(A[i][k] * B[k][j] for k in range(K)) for j in range(len(B[0]))]
            for i in range(len(A))]


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--a-file", default="A.txt")
    p.add_argument("--b-file", default="B.txt")
    p.add_argument("--c-file", default="C_hw.txt")
    args = p.parse_args()

    A, B, C_hw = (read_matrix(f) for f in (args.a_file, args.b_file, args.c_file))
    C_ref = matmul(A, B)

    if len(A[0]) != len(B):
        raise SystemExit("inner dimensions of A and B differ")
    if (len(C_hw), len(C_hw[0])) != (len(C_ref), len(C_ref[0])):
        raise SystemExit("C_hw shape does not match A x B")

    bad = [(i, j, C_hw[i][j], C_ref[i][j])
           for i in range(len(C_ref)) for j in range(len(C_ref[0]))
           if C_hw[i][j] != C_ref[i][j]]

    print(f"A={len(A)}x{len(A[0])}  B={len(B)}x{len(B[0])}  C={len(C_ref)}x{len(C_ref[0])}")
    if not bad:
        print("PASS: hardware output matches Python reference")
    else:
        print(f"FAIL: {len(bad)} mismatches")
        for i, j, hw, ref in bad[:10]:
            print(f"  C[{i}][{j}]: hw={hw} ref={ref}")


if __name__ == "__main__":
    main()