// Congestion and the win rules (docs/decisions/0004-congestion-and-victory.md).
#pragma once
#include <map>
#include <vector>

#include "traffic.hpp"

namespace traffic {

// The rush-hour test runs on empty roads at first, judges the trips due in the measured period, and ends when
// they have all arrived, or at kRushHourEnd. Seconds. Demand never stops before the end.
constexpr double kMeasureFrom = 600, kMeasureUntil = 1500, kRushHourEnd = 2400;

struct RushHourResult {
  double congestion = 100;             // Percent of travel time lost, 0 to 100.
  double thirds[3] = {100, 100, 100};  // The same for each third of the period, by scheduled departure.
  std::vector<double> averageDelay;    // For each demand, seconds per trip.
  int trips = 0, arrived = 0;
  std::vector<Route> missing;  // Not empty: nothing was simulated, and the numbers above mean nothing.

  // The win rules.
  bool connected = false, onTarget = false, everyoneArrived = false, delaysFair = false;
  bool gridlocked = false;  // Fails the test too.
  bool won() const { return connected && onTarget && everyoneArrived && delaysFair && !gridlocked; }
};

// Judges a design: the network of `original` after the player's changes. Its first nodes must be those of the
// original, in the same order. Trips, targets and empty-road times all come from the original, so no change
// to the roads can touch them. The original must connect every route itself.
RushHourResult rushHourTest(const Scenario& original, const Network& design, double step = 0.2);

// Whether a test that is run by hand, such as one that is being shown, can end: no measured trip is on the
// way, or time is up. rushHourTest asks once a minute. Give Traffic kRushHourEnd as its demandEnd.
bool rushHourOver(const Traffic& traffic);

// How jammed the roads are at this moment: the percentage of full speed that all cars together are missing,
// including those waiting outside the map. Averaged over time, it comes close to the congestion of a test.
double congestionNow(const Traffic& traffic, const Network& network);

// The verdict on a simulation as it stands. Trips that have not arrived count as if they arrived now.
RushHourResult judge(const Scenario& original, const Traffic& traffic);

// The way on which the cars of one demand lose the most time.
struct SlowWay {
  std::vector<int> links;  // From the edge of the map to the destination.
  int worst = -1;          // The link at whose end their longest queue begins, or -1 without one.
  double time = 0;         // Seconds from the start, when most of them stood there.
};

// Finds out where the cars of a test wait. All of them count, because judged ones stand behind earlier ones.
class Waits {
 public:
  // Call at regular times, with the seconds since the last call.
  void look(const Traffic& traffic, const Network& network, double seconds);
  SlowWay slowWay(int demand) const;

 private:
  struct Way {
    int demand = 0;
    std::vector<int> links;
    std::map<int, double> lost;  // Seconds, for each link.
  };
  struct Queue {
    double lost = 0, time = 0;
    int longest = 0;
  };
  std::vector<int> wayOf_;  // For each trip, or -1.
  std::vector<Way> ways_;
  std::map<std::pair<int, int>, Queue> queues_;  // For each demand and link.
};

}  // namespace traffic
