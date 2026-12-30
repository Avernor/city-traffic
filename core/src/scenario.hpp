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

struct Scenario {
  Network network;
  std::vector<Demand> demand;
  std::vector<Route> required;
  uint64_t seed = 1;

  // Returns what is wrong with the text, or an empty string. After an error the scenario is unusable.
  std::string load(std::string_view text);

  // Required routes that the current network does not connect.
  std::vector<Route> missingRoutes() const;
};

}  // namespace traffic
