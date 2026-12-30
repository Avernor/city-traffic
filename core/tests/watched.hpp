// Checks, and a simulation that is watched for broken rules. Shared by the test files.
#pragma once
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <functional>
#include <map>
#include <set>
#include <string>
#include <vector>

#include "traffic.hpp"

using namespace traffic;

inline int failures = 0;
inline int failuresInTest = 0;

inline void check(bool ok, const std::string& what) {
  if (ok) return;
  failures++;
  if (++failuresInTest <= 5) std::printf("    FAILED: %s\n", what.c_str());
}
#define CHECK(condition) \
  check(condition, std::string(#condition) + " (line " + std::to_string(__LINE__) + ")")

inline void checkBetween(const std::string& what, double value, double low, double high) {
  std::printf("    %s: %.2f (allowed %.2f to %.2f)\n", what.c_str(), value, low, high);
  check(value >= low && value <= high, what);
}

inline Scenario parse(const std::string& text) {
  Scenario s;
  const std::string problem = s.load("traffic-scenario 1\n" + text);
  check(problem.empty(), "scenario: " + problem);
  return s;
}

inline double gapBetween(Vec2 a, Vec2 b) {
  return std::sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y));
}

// Runs a simulation and checks after every step the rules that no traffic may ever break.
class Watched {
 public:
  explicit Watched(const Scenario& scenario, double step = 0.2, double demandEnd = 1e9)
      : traffic(scenario, step, demandEnd), network(scenario.network), dt(step) {}

  Traffic traffic;

  void step() {
    const auto before = traffic.vehicles();
    std::vector<Light> lights;
    for (size_t t = 0; t < network.turns.size(); t++) lights.push_back(traffic.light(static_cast<int>(t)));
    traffic.run(1);
    const auto& now = traffic.vehicles();

    int active = 0;
    std::vector<int> ended;  // Passed the line, or lost the clearance.
    for (size_t i = 0; i < now.size(); i++) {
      const Vehicle& v = now[i];
      if (v.trip < 0) continue;
      active++;
      auto rule = [&](bool ok, const char* what) {
        if (!ok)
          check(false,
                "trip " + std::to_string(v.trip) + " at " + std::to_string(traffic.time()) + " s: " + what);
      };
      rule(std::isfinite(v.x) && std::isfinite(v.v) && v.v >= 0 && v.v < 26, "speed out of range");
      if (v.lane >= 0) {
        const double length = network.lanes[v.lane].path.length;
        rule(v.x < length, "slid over the stop line");
        const auto& next = network.lanes[v.lane].turns;
        rule(v.turn < 0 || std::find(next.begin(), next.end(), v.turn) != next.end(), "impossible turn");
      }
      if (v.lane < 0 || v.turn < 0) ended.push_back(v.trip);
      insideFor[v.trip] = v.lane < 0 || v.leaving >= 0 ? insideFor[v.trip] + dt : 0;
      longestInside = std::max(longestInside, insideFor[v.trip]);
      if (i >= before.size() || before[i].trip != v.trip) continue;
      const Vehicle& old = before[i];
      rule(old.v - v.v <= 8 * dt + 1e-9, "braked harder than a car can");
      if (old.lane >= 0 && old.route[0] == v.route[0] && old.route != v.route)
        (old.v < 0.1 ? missedTurns : changedRoutes)++;
      if (old.lane >= 0 && (v.lane < 0 || network.lanes[v.lane].link != network.lanes[old.lane].link)) {
        entries[old.route[0]].push_back(traffic.time());
        laneEntries[old.lane]++;
        // Lights that have just been added may start on red for someone who was already cleared to go.
        rule(excused.count(v.trip) || lights[v.lane < 0 ? v.turn : v.leaving] != Light::kRed,
             "ran a red light");
      }
    }
    for (int trip : ended) excused.erase(trip);
    check(active == traffic.inNetwork(), "a vehicle disappeared or was duplicated");
    const Counts& c = traffic.counts();
    check(c.due == c.arrived + active + traffic.waitingOutside() + c.stranded, "trips do not add up");

    for (size_t l = 0; l < network.lanes.size(); l++) {
      const auto& list = traffic.laneVehicles(static_cast<int>(l));
      for (size_t k = 1; k < list.size(); k++)
        check(now[list[k - 1]].x - kVehicleLength >= now[list[k]].x, "vehicles overlap in a lane");
      check(static_cast<double>(list.size()) * 6.4 <= network.lanes[l].path.length + 7.5, "lane is overfull");
    }
    checkJunctionsClear();
  }

  void run(double seconds) {
    for (const double end = traffic.time() + seconds; traffic.time() < end - dt / 2;) step();
  }

  void changeRoads(const Network& next) {
    for (const Vehicle& v : traffic.vehicles()) {
      if (v.trip < 0 || v.lane < 0 || v.turn < 0) continue;
      const Node& node = network.nodes[network.turns[v.turn].node];
      // By place, because the number of a new junction can change.
      for (const Node& now : next.nodes)
        if (gapBetween(now.position, node.position) == 0 &&
            (now.control != node.control || now.noLeft != node.noLeft ||
             gapBetween(now.favoured, node.favoured) > 0))
          excused.insert(v.trip);
    }
    traffic.changeRoads(next);
    network = next;
    entries.clear();
    laneEntries.clear();
  }

  // Seconds at which vehicles passed the end of each link.
  std::map<int, std::vector<double>> entries;
  std::map<int, int> laneEntries;  // Vehicles that passed the end of each lane.
  int missedTurns = 0, changedRoutes = 0;
  double longestInside = 0;

 private:
  // Independent of the simulation's own conflict table: compares the drawn positions of the cars.
  void checkJunctionsClear() {
    std::map<int, std::vector<const Vehicle*>> byNode;
    for (const Vehicle& v : traffic.vehicles())
      if (v.trip >= 0 && (v.lane < 0 || v.leaving >= 0))
        byNode[network.turns[v.lane < 0 ? v.turn : v.leaving].node].push_back(&v);
    // Between a junction and the lanes before and after it.
    for (const Vehicle& v : traffic.vehicles()) {
      if (v.trip < 0 || (v.lane >= 0 && v.leaving < 0)) continue;
      const Turn& turn = network.turns[v.lane < 0 ? v.turn : v.leaving];
      const double front = v.lane < 0 ? v.x : turn.path.length + v.x;
      const auto& behind = traffic.laneVehicles(turn.fromLane);
      if (!behind.empty())
        check(network.lanes[turn.fromLane].path.length + front - kVehicleLength >=
                  traffic.vehicles()[behind[0]].x,
              "a car overlaps the tail of the car leaving its lane");
      const auto& beyond = traffic.laneVehicles(turn.toLane);
      if (v.lane < 0 && !beyond.empty())
        check(traffic.vehicles()[beyond.back()].x - kVehicleLength >= v.x - turn.path.length,
              "a car overlaps the last car in the lane it enters");
    }
    for (const auto& [node, list] : byNode) {
      for (size_t i = 0; i < list.size(); i++) {
        for (size_t j = i + 1; j < list.size(); j++) {
          double nearest = 100;
          for (double a : {0.9, 2.25, 3.6})
            for (double b : {0.9, 2.25, 3.6})
              nearest =
                  std::min(nearest, gapBetween(traffic.position(*list[i], a), traffic.position(*list[j], b)));
          if (nearest <= 1.7)
            check(false, "cars touch inside junction " + network.nodes[node].name + ": " +
                             std::to_string(nearest) + " m between trips " + std::to_string(list[i]->trip) +
                             " and " + std::to_string(list[j]->trip));
        }
      }
    }
  }

  Network network;
  double dt;
  std::map<int, double> insideFor;
  std::set<int> excused;
};

inline int linkBetween(const Network& n, const std::string& from, const std::string& to) {
  for (size_t l = 0; l < n.links.size(); l++)
    if (n.nodes[n.links[l].from].name == from && n.nodes[n.links[l].to].name == to)
      return static_cast<int>(l);
  check(false, "no road " + from + " " + to);
  return 0;
}

// The tests of editing_tests.cpp.
struct Test {
  const char* name;
  std::function<void()> run;
};
std::vector<Test> editingTests();
std::vector<Test> kindsTests();
void firstLevel(const std::string& scenarioFolder);
