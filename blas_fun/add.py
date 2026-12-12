# add.py
import numpy as np
from numba import vectorize
from timeit import default_timer as timer

N = 100000

# target can be 'cpu' or 'cuda'
@vectorize(['float32(float32, float32)'], target='cuda')
def Add(a, b):
  return a + b

# Initialize arrays
A = np.ones(N, dtype=np.float32)
B = np.ones(A.shape, dtype=A.dtype)
C = np.empty_like(A, dtype=A.dtype)

start = timer()
C = Add(A, B)
dt = timer() - start
print("run time: %f sec" % dt)