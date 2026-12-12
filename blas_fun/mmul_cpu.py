
# mmul_cpu.py
import numpy as np
from timeit import default_timer as timer

SZ = 256

def cpu_matmul(A,B):
  if  A.shape[1] == B.shape[0]:
    C = np.empty((A.shape[0],B.shape[1]), dtype=np.float32)
    for row in range(A.shape[0]):
      for col in range(B.shape[1]):
        for elt in range(B.shape[0]):
          C[row, col] += A[row, elt] * B[elt, col]
    return C

A = np.ones((SZ,SZ), dtype=np.float32)
B = np.ones((SZ,SZ), dtype=np.float32)

start = timer()
C = cpu_matmul(A,B)
dt = timer() - start
print("cpu_matmul: %f sec" % dt)
print("cpu_matmul: %f MFLOP/s" % (float(SZ)**3*2.0/dt/1e6))
