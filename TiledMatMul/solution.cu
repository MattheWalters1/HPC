
#include "htk.h"

#define htkCheck(stmt)                                                \
  do {                                                                \
    cudaError_t err = stmt;                                           \
    if (err != cudaSuccess) {                                         \
      htkLog(ERROR, "Failed to run stmt ", #stmt);                    \
      htkLog(ERROR, "Got CUDA error ...  ", cudaGetErrorString(err)); \
      exit(1);                                                        \
    }                                                                 \
  } while (0)

#define TILE_WIDTH 16


// Compute C = A * B
// sgemm stands for single precision general matrix-matrix multiply
__global__ void sgemm(float *A, float *B, float *C,
                      int numARows, int numAColumns,
                      int numBRows, int numBColumns,
                      int numCRows, int numCColumns) {
  //@@ Insert code to implement matrix multiplication here
  //@@ You have to use shared memory for this lab
  __shared__ float ds_A[TILE_WIDTH][TILE_WIDTH];
  __shared__ float ds_B[TILE_WIDTH][TILE_WIDTH];
  int tx = threadIdx.x; 
  int ty = threadIdx.y;
  int row = (blockIdx.y*blockDim.y) + ty; //Tile width = blockwidth
  int col = (blockIdx.x*blockDim.x) + tx;
  float value = 0.0f;
  
  // Checks is the tile is beyond the allowable range
  for(int phase = 0; phase < ((numAColumns-1)/TILE_WIDTH + 1); phase++){
    // Conditionally copies matrix information to the device shared memory.
    if((row < numARows) && ((phase*TILE_WIDTH + tx) < numAColumns)){ 
      ds_A[ty][tx] = A[row*numAColumns + phase*TILE_WIDTH + tx];
    }
    else{
      ds_A[ty][tx] = 0.0f;
    }
    // Checks if the tile is out of bounds in B going down and across
    if(((phase*TILE_WIDTH + ty) < numBRows) && (col < numBColumns)){
      // Indexes down a row and then across
      ds_B[ty][tx] = B[(phase*TILE_WIDTH + ty)*numBColumns + col];
    }
    else{
      ds_B[ty][tx] = 0.0f;
    }
    __syncthreads();

    // Adds up the values in the tile
    for(int i = 0; i < TILE_WIDTH; i++){ 
      value += ds_A[ty][i] * ds_B[i][tx];
    }
    __syncthreads();
  }
  // checks if you are out of output matrix bounds.
  if((row < numCRows) && (col < numCColumns)){ 
    C[row*numCColumns + col] = value;
  }
}


int main(int argc, char **argv) {
  htkArg_t args;
  float *hostA; // The A matrix
  float *hostB; // The B matrix
  float *hostC; // The output C matrix
  float *deviceA;
  float *deviceB;
  float *deviceC;
  int numARows;    // number of rows in the matrix A
  int numAColumns; // number of columns in the matrix A
  int numBRows;    // number of rows in the matrix B
  int numBColumns; // number of columns in the matrix B
  int numCRows;    // number of rows in the matrix C
  int numCColumns; // number of columns in the matrix C

  args = htkArg_read(argc, argv);
  if (args.inputCount != 2) {htkLog(ERROR, "Missing input"); return 1;}

  htkTime_start(IO, "Importing data and creating memory on host");
  hostA = (float *)htkImport(htkArg_getInputFile(args, 0), &numARows, &numAColumns);
  hostB = (float *)htkImport(htkArg_getInputFile(args, 1), &numBRows, &numBColumns);
  numCRows    = numARows;
  numCColumns = numBColumns;
  hostC = (float *)malloc(numCRows * numCColumns * sizeof(float));
  htkTime_stop(IO, "Importing data and creating memory on host");
  htkLog(TRACE, "The dimensions of A are ", numARows, " x ", numAColumns);
  htkLog(TRACE, "The dimensions of B are ", numBRows, " x ", numBColumns);
  htkLog(TRACE, "The dimensions of C are ", numCRows, " x ", numCColumns);


  htkTime_start(GPU, "Allocating GPU memory.");
  //@@ Allocate GPU memory here
  int sizeA = numARows*numAColumns*sizeof(float);
  int sizeB = numBRows*numBColumns*sizeof(float);
  int sizeC = numCRows*numCColumns*sizeof(float);

  cudaError_t errA = cudaMalloc((void**)&deviceA, sizeA);
  if(errA != cudaSuccess){
    printf("%s in %s at line %d\n", cudaGetErrorString(errA), __FILE__, __LINE__);
    exit(EXIT_FAILURE);
  }
  cudaError_t errB = cudaMalloc((void**)&deviceB, sizeB);
  if(errB != cudaSuccess){
    printf("%s in %s at line %d\n", cudaGetErrorString(errB), __FILE__, __LINE__);
    exit(EXIT_FAILURE);
  }
  cudaError_t errC = cudaMalloc((void**)&deviceC, sizeC);
  if(errC != cudaSuccess){
    printf("%s in %s at line %d\n", cudaGetErrorString(errC), __FILE__, __LINE__);
    exit(EXIT_FAILURE);
  }
  htkTime_stop(GPU, "Allocating GPU memory.");


  htkTime_start(Copy, "Copying input memory to the GPU.");
  //@@ Copy memory to the GPU here
  cudaMemcpy(deviceA, hostA, sizeA, cudaMemcpyHostToDevice);
  cudaMemcpy(deviceB, hostB, sizeB, cudaMemcpyHostToDevice);
  cudaMemcpy(deviceC, hostC, sizeC, cudaMemcpyHostToDevice);
  htkTime_stop(Copy, "Copying input memory to the GPU.");


  //@@ Initialize the grid and block dimensions here
  dim3 dimBlock(16, 16, 1);
  dim3 dimGrid((numCColumns-1)/dimBlock.x+1, (numCRows-1)/dimBlock.y+1, 1); // does this need to be just size C?
  // Kernal is defined for the output matrix. Don't use inputs here.

  htkTime_start(Compute, "Performing CUDA computation");
  //@@ Launch the GPU Kernel here
  sgemm<<<dimGrid, dimBlock>>>(deviceA, deviceB, deviceC, numARows, numAColumns, numBRows, numBColumns, numCRows, numCColumns);
  cudaDeviceSynchronize();
  htkTime_stop(Compute, "Performing CUDA computation");


  htkTime_start(Copy, "Copying output memory to the CPU");
  //@@ Copy the GPU memory back to the CPU here
  cudaMemcpy(hostC, deviceC, sizeC, cudaMemcpyDeviceToHost);
  htkTime_stop(Copy, "Copying output memory to the CPU");


  htkTime_start(GPU, "Freeing GPU Memory");
  //@@ Free the GPU memory here
  cudaFree(deviceA);
  cudaFree(deviceB);
  cudaFree(deviceC);
  htkTime_stop(GPU, "Freeing GPU Memory");


  htkSolution(args, hostC, numCRows, numCColumns);


  free(hostA);
  free(hostB);
  free(hostC);

  return 0;
}
