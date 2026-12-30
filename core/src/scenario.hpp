// The scenario file: road network, demand and required routes. The format is described in core/README.md.
#pragma once
#include <cstdint>
#include <string>
#include <string_view>
#include <vector>

#include "network.hpp"

namespace traffic {

// Trips from one edge of the map to another. Both nodes have exactly one road.
struct Demand {
  int from = 0, to = 0;
  double perHour = 0;
};

struct Route {
  int from = 0, to = 0;
};

// A building, which no new or wider road may touch, unless it is for sale. x1 < x2 and y1 < y2.
struct Block {
  double x1 = 0, y1 = 0, x2 = 0, y2 = 0;
  bool forSale = false;
};

struct Scenario {
  Network network;
  std::vector<Block> blocks;
  std::vector<std::vector<Vec2>> waters;  // Outlines of water, which only bridges and tunnels cross.
  std::vector<std::string> tools;         // The player's tools here. The app gives them meaning. Empty: all.
  std::vector<Demand> demand;
  std::vector<Route> required;
  uint64_t seed = 1;
  // To win: the most congestion, in percent, and the most average delay on any route, in seconds. Without
  // them in the file nobody can win.
  double target = -1, delayLimit = -1;
  // The most a design may cost on Easy, Normal and Hard. Empty without a limit.
  std::vector<double> budgets;

  // Returns what is wrong with the text, or an empty string. After an error the scenario is unusable.
  std::string load(std::string_view text);

  // Routes that are required or have demand, and that the current network does not connect, or whose ends do
  // not both have exactly one road: traffic uses only one.
  std::vector<Route> missingRoutes() const;
};

}  // namespace traffic
