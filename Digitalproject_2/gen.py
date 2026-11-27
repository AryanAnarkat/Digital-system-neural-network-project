import argparse
import random


def write_matrix(path, mat):
    rows, cols = len(mat), len(mat[0])
    with open(path, "w") as f:
        f.write(f"{rows} {cols}\n")
        for row in mat:
            f.write(" ".join(str(v) for v in row) + "\n")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("-m", type=int, default=4, help="rows of A")
    p.add_argument("-k", type=int, default=4, help="cols of A / rows of B")
    p.add_argument("-n", type=int, default=4, help="cols of B")
    p.add_argument("--lo", type=int, default=-128, help="min value (signed 8-bit)")
    p.add_argument("--hi", type=int, default=127, help="max value (signed 8-bit)")
    p.add_argument("--seed", type=int, default=None, help="seed for reproducibility")
    p.add_argument("--a-file", default="A.txt")
    p.add_argument("--b-file", default="B.txt")
    args = p.parse_args()

    if not (-128 <= args.lo <= args.hi <= 127):
        raise SystemExit("values must lie in the signed 8-bit range [-128, 127]")

    rng = random.Random(args.seed)
    A = [[rng.randint(args.lo, args.hi) for _ in range(args.k)] for _ in range(args.m)]
    B = [[rng.randint(args.lo, args.hi) for _ in range(args.n)] for _ in range(args.k)]

    write_matrix(args.a_file, A)
    write_matrix(args.b_file, B)
    print(f"wrote {args.a_file} ({args.m}x{args.k}) and {args.b_file} ({args.k}x{args.n})"
          f"  seed={args.seed}")


if __name__ == "__main__":
    main()