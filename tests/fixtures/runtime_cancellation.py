import os
import sys
import time


with open(sys.argv[1], "x") as marker:
    marker.write(str(os.getpid()))
time.sleep(20)
