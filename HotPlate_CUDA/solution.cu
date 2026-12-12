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

#if defined(USE_DOUBLE)
#define EPSILON 0.00005
#define FABS fabs
typedef double real_t;

#else
#define EPSILON 0.00005f
#define FABS fabsf
typedef float real_t;
#endif

#define MASK_WIDTH 3
#define TILE_WIDTH 14
#define BLOCK_WIDTH (TILE_WIDTH + (MASK_WIDTH-1))
#define val(arry, i, j) arry[(i)*width + (j)]

__device__ int iterations = 0;
__device__ int run = 1;

// The function to parallelize
__global__ void hot_plate(real_t *out, real_t *in, int width, int height, real_t epsilon) {
  real_t *u = in;
  real_t *w = out;
  int i = blockIdx.x*blockDim.x + threadIdx.x;
  int j = blockIdx.y*blockDim.y + threadIdx.y;

  // Initialize output from input (need border pixels)
  memcpy(out, in, sizeof(real_t) * width * height);
  // Iterate until the new (W) and old (U) solution differ by no more than epsilon.

    // Putting absolute address to each thread.
    // The new solution W is the average of north, south, east and west neighbors.
    run = 0;
    if((i < height) && (j<width)){ // check the bounds of the thread
      for (int i = 1; i < height - 1; ++i) {
        for (int j = 1; j < width - 1; ++j) {
          val(w,i,j) = ( val(u,i-1,j) + val(u,i+1,j) + val(u,i,j-1) + val(u,i,j+1) ) / (real_t)4;
          if (epsilon < FABS(val(w,i,j) - val(u,i,j))) run |= 1;
        }
      }
      {real_t *t = w; w = u; u = t;} // swap u and w
      iterations++;
      // Save solution to output.
      if (u != out) {
        memcpy(out, u, sizeof(real_t) * width * height);
      }
    }
}




int main(int argc, char *argv[]) {
  htkArg_t args;
  int width;
  int height;
  int channels;
  char *inputFile;
  htkImage_t input;
  htkImage_t output;
  float *hostInputData;
  float *hostOutputData;
  int iterations = 0;
  float *deviceI;
  float *deviceO;
  //printf("got past inital initalization\n");

  args = htkArg_read(argc, argv);
  if (args.inputCount != 1) {htkLog(ERROR, "Missing input"); return 1;}


  htkTime_start(IO, "Importing data and creating memory on host");
  inputFile = htkArg_getInputFile(args, 0);
  input = htkImport(inputFile);
  width  = htkImage_getWidth(input);
  height = htkImage_getHeight(input);
  channels  = htkImage_getChannels(input);
  if (channels != 1) {htkLog(ERROR, "Expecting gray scale image"); return 1;}
  output = htkImage_new(width, height, channels);
  hostInputData  = htkImage_getData(input);
  hostOutputData = htkImage_getData(output);
  htkTime_stop(IO, "Importing data and creating memory on host");
  htkLog(TRACE, "Image dimensions WxH are ", width, " x ", height);
  //htkTime_start(Compute, "Doing the computation");
  htkTime_start(GPU, "Allocating GPU memory.");
  //@@ Allocate GPU memory here
  int sizeImage = width*height*sizeof(float);


  cudaError_t errImageInput = cudaMalloc((void**)&deviceI, sizeImage);
  if(errImageInput != cudaSuccess){
    printf("%s in %s at line %d\n", cudaGetErrorString(errImageInput), __FILE__, __LINE__);
    exit(EXIT_FAILURE);
  }
  cudaError_t errImageOutput = cudaMalloc((void**)&deviceO, sizeImage);
  if(errImageOutput != cudaSuccess){
    printf("%s in %s at line %d\n", cudaGetErrorString(errImageOutput), __FILE__, __LINE__);
    exit(EXIT_FAILURE);
  }
  htkTime_stop(GPU, "Allocating GPU memory.");
  //printf("got past malloc\n");

  
  htkTime_start(Copy, "Copying input memory to the GPU.");
  //@@ Copy memory to the GPU here
  cudaMemcpy(deviceI, hostInputData, sizeImage, cudaMemcpyHostToDevice);
  cudaMemcpy(deviceO, hostOutputData, sizeImage, cudaMemcpyHostToDevice);
  htkTime_stop(Copy, "Copying input memory to the GPU.");
  //printf("got past copying data\n");

  //@@ Initialize the grid and block dimensions here
  dim3 dimBlock(BLOCK_WIDTH, BLOCK_WIDTH, 1);
  dim3 dimGrid((width-1)/dimBlock.x+1, (height-1)/dimBlock.y+1, 1); //Why is dimBlock.x tile_width in the slides?
  // Kernal is defined for the output matrix. Don't use inputs here.
  // float mask[9] = {0,1,0,1,0,1,0,1,0};
  //printf("got past declaring block dim\n");

  htkTime_start(Compute, "Performing CUDA computation");
  //@@ Launch the GPU Kernel here
  while(run){
    hot_plate<<<dimGrid, dimBlock>>>(deviceO, deviceI, width, height, EPSILON);
    cudaDeviceSynchronize();
  }
  htkTime_stop(Compute, "Performing CUDA computation");
  //printf("got past kernel\n");

  htkTime_start(Copy, "Copying output memory to the CPU");
  //@@ Copy the GPU memory back to the CPU here
  cudaMemcpy(hostOutputData, deviceO, sizeImage, cudaMemcpyDeviceToHost);
  htkTime_stop(Copy, "Copying output memory to the CPU");
  htkLog(TRACE, "Solution iterations: ", iterations);
  //printf("got past output memory copy\n");

  htkTime_start(GPU, "Freeing GPU Memory");
  //@@ Free the GPU memory here
  cudaFree(deviceI);
  cudaFree(deviceO);
  htkTime_stop(GPU, "Freeing GPU Memory");
  //printf("got past freeing up memory\n");


  htkSolution(args, output);

  htkImage_delete(output);
  htkImage_delete(input);

  return 0;
}