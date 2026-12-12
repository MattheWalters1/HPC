#include "htk.h"
#include <thread>
#include <atomic>
#include <vector>

#if defined(USE_DOUBLE)
#define EPSILON 0.00005
#define FABS fabs
typedef double real_t;

#else
#define EPSILON 0.00005f
#define FABS fabsf
typedef float real_t;
#endif

#define val(arry, i, j) arry[(i)*width + (j)]
#include <cstdlib> // std::getenv(), atoi()

int num_threads;
std::atomic<int> iterations;
std::atomic<int> a_run;


void calc_band(real_t* w, real_t* u, int level, int height, int d_height, int width){
  int run = 0;
  int starting_point = level*d_height;
  int end_point = level*d_height + d_height;
  for (int i = starting_point; i <= end_point; ++i) { // less than or equals end_point to get rid of lines in output?
    for (int j = 1; j < width - 1; ++j) { // we won't calculate values for the first and last columns.
      if(i > 0 && i < height-1){  // We also don't calculate if we are at the top or bottom of the matrix.
        val(w,i,j) = ( val(u,i-1,j) + val(u,i+1,j) + val(u,i,j-1) + val(u,i,j+1) ) / (real_t)4;
        if (EPSILON < FABS(val(w,i,j) - val(u,i,j))) run |= 1;
      }
    }
  }
  a_run |= run;
}

static void hot_plate(real_t *out, real_t *in, int width, int height, real_t epsilon) {
  real_t *u = in;
  real_t *w = out;
  a_run = 1;
  int d_height = (height-1)/num_threads+1;
  
  // Initialize output from input (need border pixels)
  memcpy(out, in, sizeof(real_t) * width * height);
  // Iterate until the new (W) and old (U) solution differ by no more than epsilon.
  iterations = 0;
  while (a_run) {
    // Determine the new estimate of the solution at the interior points.
    // The new solution W is the average of north, south, east and west neighbors.
    a_run = 0;
    std::vector<std::thread> threads;
    
    for(int i = 0; i < num_threads; i++){
      threads.push_back(std::thread(calc_band, w, u, i, height, d_height, width));
    }
    for(auto& t : threads) t.join();
    {real_t *t = w; w = u; u = t;} // swap u and w
    iterations++;
  }
  // Save solution to output.
  if (u != out) {
    memcpy(out, u, sizeof(real_t) * width * height);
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
  {
  if (const char* str_p = std::getenv("NUM_THREADS"))
    num_threads = atoi(str_p);
  else
    num_threads = std::thread::hardware_concurrency();
  }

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

  htkTime_start(Compute, "Doing the computation");
  hot_plate(hostOutputData, hostInputData, width, height, EPSILON);
  htkTime_stop(Compute, "Doing the computation");
  htkLog(TRACE, "Solution iterations: ", iterations);

  htkSolution(args, output);

  htkImage_delete(output);
  htkImage_delete(input);

  return 0;
}
