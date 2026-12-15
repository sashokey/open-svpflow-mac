import os
import stat


assert all(stat.S_ISFIFO(os.fstat(fd).st_mode) for fd in (0, 1, 2))
with open(2, "wb", closefd=False) as diagnostics:
    diagnostics.write(b"e" * 262_144)
with open(0, "rb", closefd=False) as source, open(1, "wb", closefd=False) as output:
    output.write(source.read())
