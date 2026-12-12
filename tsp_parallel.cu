#include <chrono>
#include <iostream>
#include <string>
#include <math.h>
#include <vector>
#include <fstream>
#include <cstdlib>
using namespace std;
#define MAX_POINT_COUNT 16

vector<char> shortestPath = {' '};
double shortestDistance = -1;
double *d_dist = nullptr;
int *d_remaining = nullptr;
double *d_results = nullptr;

vector<vector<double>> points{{0, 0}, {-1, 0}, {-1, 1}, {-1, 2}, {-1, 3}, {0, 3}, {1, 3}, {1, 2}, {1, 1}, {2, 1}, {2, 0}, {1, 0}, {1, 4}}; //, {1, 3}, {1, 2}, {1, 1} the exact coordinate of each point.
vector<char> remainingPath{'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M'};                                               //, 'N', 'O', 'P'}; // same length as number of points.
vector<double> startingPoint = points[0];
int n = points.size();
vector<double> distance_values(n *n);

void plotPath(const vector<vector<double>> &points, const vector<char> &path)
{
    ofstream out("path.dat");
    for (int pos = 0; pos < (int)path.size(); pos++)
    {
        int idx = path[pos] - 'A'; // "A" -> 0, "B" -> 1, ...
        out << points[idx][0] << " " << points[idx][1] << " " << pos << "\n";
    }
    out.close();

    // system("gnuplot -persist -e \""
    //        "set size ratio -1; "
    //        "plot 'path.dat' using 1:2 with linespoints pt 7 notitle, "
    //        "'' using 1:2:3 with labels offset 1,1 notitle\"");
}

double distanceFrom(vector<double> point1, vector<double> point2)
{
    double distance = 0.0;

    distance = sqrt(pow((point1[0] - point2[0]), 2) + pow((point1[1] - point2[1]), 2));

    return distance;
}

void print_path(vector<char> traversedPath, double total)
{
    for (size_t i = 0; i < traversedPath.size(); i++)
    {
        cout << traversedPath[i];
        if (i < traversedPath.size() - 1)
        {
            cout << " -> ";
        }
    }
    cout << " : " << total << "\n\n\n";
}

__host__ __device__ long long factorial(int num)
{
    long long total = 1;
    for (int i = num; i > 1; i--)
    {
        total *= i;
    }
    return total;
}

__host__ __device__ double parallel_eval(long long t, const int *remaining, int R, double total, int lastPoint, const double *dist, int nPoints)
{
    int list[MAX_POINT_COUNT];
    int m = R;
    for (int i = 0; i < R; i++)
    {
        list[i] = remaining[i];
    }
    double cost = total;
    int prev = lastPoint;
    for (int i = 0; i < R; i++)
    {
        long long divisor = factorial(m - 1);
        int idx = (int)(t / divisor);
        t = t % divisor;
        int pick = list[idx];
        cost += dist[prev * nPoints + pick];
        prev = pick;
        for (int j = idx; j < m - 1; j++)
            list[j] = list[j + 1];
        m--;
    }
    cost += dist[prev * nPoints + 0]; // Getting last distance
    return cost;
}

__global__ void evaluateKernel(const int *remaining, int R, double total, int lastPoint, const double *dist, int numPoints, long long totalThreads, double *results)
{
    long long t = blockIdx.x * (long long)blockDim.x + threadIdx.x;
    if (t >= totalThreads)
        return;
    results[t] = parallel_eval(t, remaining, R, total, lastPoint, dist, numPoints);
}

void recursiveDistanceFinder(vector<vector<double>> remainingPoints, double total, vector<char> traversedPath, vector<char> remainingPath, vector<double> startingPoint, long unsigned int depth_limit)
{
    if (remainingPoints.size() == 1)
    {
        total += distanceFrom(remainingPoints[0], startingPoint); // get the distance back to the start.

        traversedPath.push_back(traversedPath.at(0)); // add the starting place again.

        if (shortestDistance < 0) // to start the process no matter how big it is
        {
            shortestDistance = total;
            shortestPath = traversedPath;
        }
        if (total < shortestDistance)
        {
            shortestDistance = total;
            shortestPath = traversedPath;
        }

        // print_path(traversedPath, total);
        return;
    }
    else if (traversedPath.size() < depth_limit)
    {
        for (size_t i = 1; i < remainingPoints.size(); i++) // it starts at 1. you cannot delete something if it is never touched.
        {
            vector<vector<double>> tempPoints = remainingPoints;
            vector<char> tempRemainingPath = remainingPath;
            vector<char> tempTraversedPath = traversedPath;
            double tempTotal = total;

            tempTotal += distanceFrom(remainingPoints[0], remainingPoints[i]); // distance to the next point
            tempTraversedPath.push_back(tempRemainingPath.at(i));              // add the next point to the visited list.

            swap(tempPoints.at(0), tempPoints.at(i)); // swap first point with ith point.
            tempPoints.erase(tempPoints.begin() + i); // get rid of the ith point.

            // make the path match the points
            swap(tempRemainingPath.at(0), tempRemainingPath.at(i)); // swap first element with ith element.
            tempRemainingPath.erase(tempRemainingPath.begin() + i); // get rid of the ith element.

            recursiveDistanceFinder(tempPoints, tempTotal, tempTraversedPath, tempRemainingPath, startingPoint, depth_limit);
        }
    }
    else
    {
        long long threadCount = 1;
        for (long long i = 1; i < (long long)remainingPoints.size(); i++)
        {
            threadCount *= i;
        }

        int R = remainingPath.size() - 1;
        int lastPoint = remainingPath[0] - 'A';
        vector<int> remaining(R);
        for (int k = 1; k <= R; k++)
        {
            remaining[k - 1] = remainingPath[k] - 'A';
        }
        // cout << "R: " << R << " lastPoint: " << lastPoint << " total: " << total << endl;
        // for (size_t i = 0; i < remaining.size(); i++)
        // {
        //     cout << "remaining[i]: " << remaining[i] << endl;
        // }
        cudaMalloc(&d_remaining, R * sizeof(int));
        cudaMemcpy(d_remaining, remaining.data(), R * sizeof(int), cudaMemcpyHostToDevice);
        cudaMalloc(&d_results, threadCount * sizeof(double));
        long long blocks = (threadCount + 255) / 256;
        evaluateKernel<<<blocks, 256>>>(d_remaining, R, total, lastPoint, d_dist, n, threadCount, d_results);
        cudaError_t error = cudaGetLastError();
        if (error != cudaSuccess)
        {
            printf("%s\n", cudaGetErrorString(error));
            // exit(1);
        }
        vector<double> results(threadCount);
        cudaMemcpy(results.data(), d_results, threadCount * sizeof(double), cudaMemcpyDeviceToHost);

        for (size_t i = 0; i < results.size(); i++)
        {
            if (shortestDistance < 0 || results[i] < shortestDistance)
            {
                shortestDistance = results[i];
            }
        }
        cudaFree(d_remaining);
        cudaFree(d_results);
    }
}

int main()
{
    double avg_times[7] = {0};
    // for (int replicate = 0; replicate < 100; replicate++)
    // {
    //     for (int iteration = 2; iteration < 8; iteration++)
    //     {
    // points[point number][x or y] = int
    cudaMalloc(&d_dist, n * n * sizeof(double));
    for (int i = 0; i < n; i++)
    {
        for (int j = 0; j < n; j++)
        {
            distance_values[i * n + j] = distanceFrom(points[i], points[j]);
        }
    }
    cudaMemcpy(d_dist, distance_values.data(), n * n * sizeof(double), cudaMemcpyHostToDevice);

    char startingPath = remainingPath[0];
    vector<char> traversedPath = {startingPath}; // size of path should start on the point you begin so it can add what is traversed.
    double total = 0;                            // haven't gone anywhere yet.

    int depth = 3;
    if (n < depth)
    {
        cout << "Avoiding run. Depth is greater than number of points!\n";
        return 0;
    }
    auto start = chrono::steady_clock::now();
    recursiveDistanceFinder(points, total, traversedPath, remainingPath, startingPoint, depth);
    cudaDeviceSynchronize();
    auto end = chrono::steady_clock::now();

    vector<double> path_coords = {{}};
    cout << "Shortest Path is: ";
    for (size_t i = 0; i < shortestPath.size(); i++)
    {
        cout << shortestPath[i];
        if (i != (shortestPath.size() - 1))
        {
            cout << " -> ";
        }
    }
    cout << " : " << shortestDistance << endl;
    double time_taken = chrono::duration<double>(end - start).count();
    avg_times[depth] += time_taken / 7.0;
    cout << "Time taken by program for " << points.size() << " points at depth " << depth << " is : "
         << time_taken << endl;
    // plotPath(points, shortestPath);

    cudaFree(d_dist);
    //}
    //}
    return 0;
}