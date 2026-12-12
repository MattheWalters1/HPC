#include <chrono>
#include <iostream>
#include <string>
#include <math.h>
#include <vector>
#include <fstream>
#include <cstdlib>
using namespace std;

vector<char> shortestPath = {' '};
double shortestDistance = -1;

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
    // "set size ratio -1; "
    // "plot 'path.dat' using 1:2 with linespoints pt 7 notitle, "
    // "'' using 1:2:3 with labels offset 1,1 notitle\"");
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

void recursiveDistanceFinder(vector<vector<double>> remainingPoints, double total, vector<char> traversedPath, vector<char> remainingPath, vector<double> startingPoint)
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
    else
    {
        for (size_t i = 1; i < remainingPoints.size(); i++) // it starts at 1. you cannot delete something if it is never touched.
        {
            vector<vector<double>> tempPoints = remainingPoints;
            vector<char> tempRemainingPath = remainingPath;
            vector<char> tempTraversedPath = traversedPath;
            double tempTotal = total;

            tempTotal += distanceFrom(remainingPoints[0], remainingPoints[i]); // distance to the next point
            tempTraversedPath.push_back(tempRemainingPath.at(i)); // add the next point to the visited list.

            swap(tempPoints.at(0), tempPoints.at(i)); // swap first point with ith point.
            tempPoints.erase(tempPoints.begin() + i); // get rid of the ith point.

            // make the path match the points
            swap(tempRemainingPath.at(0), tempRemainingPath.at(i)); // swap first element with ith element.
            tempRemainingPath.erase(tempRemainingPath.begin() + i); // get rid of the ith element.

            recursiveDistanceFinder(tempPoints, tempTotal, tempTraversedPath, tempRemainingPath, startingPoint);
        }
    }
}

int main()
{
    // points[point number][x or y] = int
    vector<vector<double>> points{{0, 0}, {-1, 0}, {-1, 1}, {-1, 2}, {-1, 3}, {0, 3}, {1, 3}, {1, 2}, {1, 1}, {2, 1}, {2, 0}, {1, 0}}; //, {1, 4}, {1, 3}, {1, 2}, {1, 1} the exact coordinate of each point.
    vector<char> remainingPath{'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L'}; //, 'M', 'N', 'O', 'P'}; // same length as number of points.
    vector<double> startingPoint = points[0];

    // vector<char> remainingPath{'A', 'B', 'C', 'D', 'E'}; //, 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', 'N', 'O', 'P'}; // same length as number of points.
    char startingPath = remainingPath[0];
    vector<char> traversedPath = {startingPath}; // size of path should start on the point you begin so it can add what is traversed.
    double total = 0; // haven't gone anywhere yet.

    auto start = chrono::steady_clock::now();
    recursiveDistanceFinder(points, total, traversedPath, remainingPath, startingPoint);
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
    cout << "Time taken by program for " << points.size() << " points is : " << fixed
         << time_taken;
    // plotPath(points, shortestPath);

    return 0;
}