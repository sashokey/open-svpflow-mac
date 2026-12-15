with open(1, "wb", closefd=False) as output, open(2, "wb", closefd=False) as diagnostics:
    output.write(b"a" * 1_100_000)
    diagnostics.write(b"b" * 1_100_000)
