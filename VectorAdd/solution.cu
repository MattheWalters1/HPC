#include "htk.h"

__global__ 
void vecAdd(float *in1, float *in2, float *out, int len) {
  //@@ Insert code to implement vector addition here

  int i = (blockIdx.x*blockDim.x) + threadIdx.x;
  if (i < len) out[i] = in1[i] + in2[i];
}
// Make run | grep NOT is very helpful for finding things wrong in the output.
// Also memory is always in Bytes (len*mem)

int main(int argc, char **argv) {
  htkArg_t args;
  int inputLength; //need this 
  float *hostInput1;
  float *hostInput2;
  float *hostOutput;
  float *deviceInput1;
  float *deviceInput2;
  float *deviceOutput;

  args = htkArg_read(argc, argv);
  printf("%i", args.inputCount);
  if (args.inputCount != 2) {htkLog(ERROR, "Missing input"); return 1;}


  htkTime_start(IO, "Importing data and creating memory on host");
  hostInput1 = (float *)htkImport(htkArg_getInputFile(args, 0), &inputLength);
  hostInput2 = (float *)htkImport(htkArg_getInputFile(args, 1), &inputLength);
  hostOutput = (float *)malloc(inputLength * sizeof(float));
  htkTime_stop(IO, "Importing data and creating memory on host");


  htkLog(TRACE, "The input length is ", inputLength);


  htkTime_start(GPU, "Allocating GPU memory.");
  //@@ Allocate GPU memory here
  int size = inputLength*sizeof(float);

  cudaError_t errA = cudaMalloc((void**)&deviceInput1, size);
  if (errA != cudaSuccess) {
    printf("%s in %s at line %d\n", cudaGetErrorString(errA), __FILE__, __LINE__);
    exit(EXIT_FAILURE);
  }
  cudaError_t errB = cudaMalloc((void**)&deviceInput2, size);
  if (errB != cudaSuccess) {
    printf("%s in %s at line %d\n", cudaGetErrorString(errB), __FILE__, __LINE__);
    exit(EXIT_FAILURE);
  }
  cudaError_t errC = cudaMalloc((void**)&deviceOutput, size); 
  if (errC != cudaSuccess) {
    printf("%s in %s at line %d\n", cudaGetErrorString(errC), __FILE__, __LINE__);
    exit(EXIT_FAILURE);
  }
  htkTime_stop(GPU, "Allocating GPU memory.");


  htkTime_start(Copy, "Copying input memory to the GPU.");
  //@@ Copy memory to the GPU here
  cudaMemcpy(deviceInput1, hostInput1, size, cudaMemcpyHostToDevice);
  cudaMemcpy(deviceInput2, hostInput2, size, cudaMemcpyHostToDevice);
  htkTime_stop(Copy, "Copying input memory to the GPU.");


  //@@ Initialize the grid and block dimensions here
  dim3 DimGrid(ceil(inputLength/256.0),1,1);
  dim3 DimBlock(256,1,1);
  htkTime_start(Compute, "Performing CUDA computation");
  //@@ Launch the GPU Kernel here
  vecAdd<<<DimGrid,DimBlock>>>(deviceInput1, deviceInput2, deviceOutput, inputLength);
  cudaDeviceSynchronize();
  htkTime_stop(Compute, "Performing CUDA computation");


  htkTime_start(Copy, "Copying output memory to the CPU");
  //@@ Copy the GPU memory back to the CPU here
  cudaMemcpy(hostOutput, deviceOutput, size, cudaMemcpyDeviceToHost);
  htkTime_stop(Copy, "Copying output memory to the CPU");


  htkTime_start(GPU, "Freeing GPU Memory");
  //@@ Free the GPU memory here
  cudaFree(deviceInput1);
  cudaFree(deviceInput2);
  cudaFree(deviceOutput);
  htkTime_stop(GPU, "Freeing GPU Memory");


  htkSolution(args, hostOutput, inputLength);

  free(hostInput1);
  free(hostInput2);
  free(hostOutput);

  return 0;
}
