# mmul_cupy.py
import cupy as cp
from timeit import default_timer as timer

SZ = 8192

A = cp.ones((SZ,SZ), dtype=cp.float32)
B = cp.ones((SZ,SZ), dtype=cp.float32)

start = timer()
C = cp.matmul(A,B)
dt = timer() - start
print("cp.matmul: %f sec" % dt)
print("cp.matmul: %f TFLOP/s" % (float(SZ)**3*2.0/dt/1e12))