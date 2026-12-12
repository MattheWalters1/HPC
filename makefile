CXX = g++
CXXFLAGS = -std=c++17 -Wall -Wextra -O2

NVCC = nvcc
NVCCFLAGS = -std=c++17 -O2 -arch=native -Xcompiler "-Wall -Wextra"

all: seq tsp

seq: tsp_sequential.cpp
	$(CXX) $(CXXFLAGS) tsp_sequential.cpp -o tsp_sequential

tsp: tsp_parallel.cu
	$(NVCC) $(NVCCFLAGS) tsp_parallel.cu -o tsp_parallel

run_seq: seq
	./tsp_sequential

run: tsp
	./tsp_parallel

clean:
	rm -f tsp_sequential tsp_parallel path.dat

.PHONY: all run run_seq clean