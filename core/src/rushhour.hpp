// Congestion and the win rules (docs/decisions/0004-congestion-and-victory.md).
#pragma once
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

// The verdict on a simulation as it stands. Trips that have not arrived count as if they arrived now.
RushHourResult judge(const Scenario& original, const Traffic& traffic);

}  // namespace traffic
