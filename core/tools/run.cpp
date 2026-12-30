// Runs a scenario file and reports what happened, or gives it the rush-hour test.
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>
#include <string>

#include "rushhour.hpp"

namespace {

int rushHour(const traffic::Scenario& scenario) {
  const traffic::RushHourResult r = traffic::rushHourTest(scenario, scenario.network);
  if (!r.connected) return 1;
  std::printf("congestion %.1f (%.1f, %.1f, %.1f in each third), target %.0f\n", r.congestion, r.thirds[0],
              r.thirds[1], r.thirds[2], scenario.target);
  std::printf("%d of %d trips arrived%s\n", r.arrived, r.trips, r.gridlocked ? ", GRIDLOCK" : "");
  for (size_t d = 0; d < scenario.demand.size(); d++)
    std::printf("%s to %s: %.0f s average delay, limit %.0f\n",
                scenario.network.nodes[scenario.demand[d].from].name.c_str(),
                scenario.network.nodes[scenario.demand[d].to].name.c_str(), r.averageDelay[d],
                scenario.delayLimit);
  std::printf(r.won() ? "WON\n" : "NOT WON\n");
  return 0;
}

}  // namespace

int main(int argc, char** argv) {
  const bool test = argc == 3 && std::string(argv[2]) == "test";
  const double minutes = argc > 2 ? std::atof(argv[2]) : 30;
  if (argc < 2 || argc > 3 || !(test || (minutes > 0 && minutes <= 1440))) {
    std::fprintf(stderr, "usage: traffic_run SCENARIO_FILE [MINUTES | test]\n");
    return 2;
  }
  std::ifstream file(argv[1], std::ios::binary);
  std::stringstream text;
  if (!file || !(text << file.rdbuf())) {
    std::fprintf(stderr, "cannot read %s\n", argv[1]);
    return 2;
  }
  traffic::Scenario scenario;
  if (const std::string problem = scenario.load(text.str()); !problem.empty()) {
    std::fprintf(stderr, "%s: %s\n", argv[1], problem.c_str());
    return 2;
  }
  const auto missing = scenario.missingRoutes();
  for (const auto& route : missing)
    std::printf("NOT CONNECTED: %s to %s\n", scenario.network.nodes[route.from].name.c_str(),
                scenario.network.nodes[route.to].name.c_str());

  if (test) return rushHour(scenario);

  const double step = 0.2;
  traffic::Traffic traffic(scenario, step);
  std::printf("%8s %8s %8s %8s %8s\n", "minute", "due", "arrived", "on road", "outside");
  for (int minute = 1; minute <= static_cast<int>(minutes + 0.5); minute++) {
    traffic.run(static_cast<int>(60 / step + 0.5));
    if (minute % 5 == 0 || minute == static_cast<int>(minutes + 0.5))
      std::printf("%8d %8d %8d %8d %8d%s\n", minute, traffic.counts().due, traffic.counts().arrived,
                  traffic.inNetwork(), traffic.waitingOutside(), traffic.gridlocked() ? "  GRIDLOCK" : "");
  }
  double seconds = 0;
  for (const traffic::Trip& trip : traffic.trips())
    if (trip.arrived >= 0) seconds += trip.arrived - trip.due;
  if (traffic.counts().arrived)
    std::printf("average trip %.0f s, including the wait to enter the map\n",
                seconds / traffic.counts().arrived);
  if (traffic.counts().stranded) std::printf("%d trips had no route\n", traffic.counts().stranded);
  std::printf("checksum %016llx\n", static_cast<unsigned long long>(traffic.checksum()));
  return missing.empty() ? 0 : 1;
}
