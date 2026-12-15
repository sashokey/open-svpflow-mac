import sys


extra = int(sys.argv[1])
with open(1, "wb", closefd=False) as output, open(2, "wb", closefd=False) as diagnostics:
    output.write(b"x" * 2_097_151)
    diagnostics.write(b"y" * (1 + extra))
