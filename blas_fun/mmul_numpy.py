# mmul_numpy.py
import numpy as np
from timeit import default_timer as timer

SZ = 8192

A = np.ones((SZ,SZ), dtype=np.float32)
B = np.ones((SZ,SZ), dtype=np.float32)

start = timer()
C = np.matmul(A,B)
dt = timer() - start
print("np.matmul: %f sec" % dt)
print("np.matmul: %f TFLOP/s" % (float(SZ)**3*2.0/dt/1e12))