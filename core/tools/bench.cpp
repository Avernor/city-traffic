// traffic_bench speed [LIMIT_MS]: time per step at 500, 1,000 and 1,500 vehicles. Fails if 1,000 takes
// longer. traffic_bench steps SCENARIO_FOLDER: does the length of a step change the results?
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <numeric>
#include <sstream>
#include <string>
#include <utility>
#include <vector>

#include "grid.hpp"
#include "traffic.hpp"

namespace {

using traffic::Scenario;
using traffic::Traffic;

Scenario parse(const std::string& text) {
  Scenario s;
  if (const std::string problem = s.load(text); !problem.empty()) {
    std::fprintf(stderr, "%s\n", problem.c_str());
    std::exit(2);
  }
  return s;
}

int speed(double limit) {
  const Scenario s = parse("traffic-scenario 1\n" + grid(8, 130, " signal", 2, 150));
  std::printf("%zu junctions, %zu lanes\n", s.network.nodes.size(), s.network.lanes.size());
  constexpr int kTargets[] = {500, 1000, 1500};
  double best[3] = {1e9, 1e9, 1e9}, slow[3] = {};
  // Every run does the same work and other programs can only add time, so the fastest of five counts.
  for (int run = 0; run < 5; run++) {
    Traffic traffic(s);
    for (int k = 0; k < 3; k++) {
      while (traffic.inNetwork() < kTargets[k] * 0.95 && traffic.time() < 7200) traffic.run(1);
      std::vector<double> times;
      while (times.size() < 1000 && traffic.inNetwork() < kTargets[k] * 1.05) {
        const auto start = std::chrono::steady_clock::now();
        traffic.run(1);
        times.push_back(
            std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start).count());
      }
      if (times.size() < 50) {
        std::printf("never held %d vehicles\n", kTargets[k]);
        return 1;
      }
      const double average =
          std::accumulate(times.begin(), times.end(), 0.0) / static_cast<double>(times.size());
      if (average >= best[k]) continue;
      std::sort(times.begin(), times.end());
      best[k] = average;
      slow[k] = times[times.size() * 99 / 100];
    }
  }
  for (int k = 0; k < 3; k++)
    std::printf("%5d vehicles: %.4f ms per step on average, 99%% within %.4f ms\n", kTargets[k], best[k],
                slow[k]);
  if (limit > 0) std::printf("limit at 1,000 vehicles: %.3f ms\n", limit);
  return limit > 0 && best[1] > limit ? 1 : 0;
}

// Lost travel time as in decision 0004, without its win rules: trips due in minutes 10 to 25, 15 minutes to
// finish.
double congestion(const Scenario& s, double step) {
  Traffic traffic(s, step);
  traffic.run(static_cast<int>(2400 / step + 0.5));
  double best = 0, actual = 0;
  for (const traffic::Trip& trip : traffic.trips()) {
    if (trip.due < 600 || trip.due >= 1500) continue;
    const double empty = traffic.emptyRoadTime(trip.demand);
    best += empty;
    actual += std::max(empty, (trip.arrived >= 0 ? trip.arrived : traffic.time()) - trip.due);
  }
  return 100 * (1 - best / actual);
}

int steps(const std::string& folder) {
  auto read = [&](const std::string& name) {
    std::ifstream file(folder + "/" + name);
    std::stringstream text;
    text << file.rdbuf();
    return text.str();
  };
  auto replaced = [](std::string text, const std::string& from, const std::string& to) {
    for (size_t at = 0; (at = text.find(from, at)) != std::string::npos; at += to.size())
      text.replace(at, from.size(), to);
    return text;
  };
  const std::string crossing = read("crossing.txt");
  const std::string wide = replaced(crossing, "lanes 1", "lanes 2");
  const std::vector<std::pair<const char*, std::string>> designs = {
      {"crossing, signal, 1 lane", crossing},
      {"crossing, signal, 2 lanes", wide},
      {"crossing, give way, 1 lane", replaced(crossing, " signal", "")},
      {"crossing, give way, 2 lanes", replaced(wide, " signal", "")},
      {"town", read("town.txt")},
      {"grid, signals, 2 lanes", "traffic-scenario 1\n" + grid(4, 45, " signal", 2, 150)},
      {"grid, give way, 1 lane", "traffic-scenario 1\n" + grid(4, 45, "", 1, 150)}};
  std::printf("%-30s %8s %8s %8s   (average congestion of 5 demand seeds)\n", "", "0.1 s", "0.2 s", "0.5 s");
  for (const auto& [name, text] : designs) {
    Scenario s = parse(text);
    std::printf("%-30s", name);
    for (double step : {0.1, 0.2, 0.5}) {
      double sum = 0;
      for (int seed = 1; seed <= 5; seed++) {
        s.seed = static_cast<uint64_t>(seed);
        sum += congestion(s, step);
      }
      std::printf(" %8.1f", sum / 5);
    }
    std::printf("\n");
  }
  return 0;
}

}  // namespace

int main(int argc, char** argv) {
  const std::string mode = argc > 1 ? argv[1] : "";
  if (mode == "speed" && argc <= 3) return speed(argc > 2 ? std::atof(argv[2]) : 0);
  if (mode == "steps" && argc == 3) return steps(argv[2]);
  std::fprintf(stderr, "usage: traffic_bench speed [LIMIT_MS] | steps SCENARIO_FOLDER\n");
  return 2;
}
