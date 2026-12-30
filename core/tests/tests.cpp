// Usage: traffic_tests unit | integration SCENARIO_FOLDER
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <functional>
#include <map>
#include <sstream>
#include <string>
#include <utility>
#include <vector>

#include "../tools/grid.hpp"
#include "traffic.hpp"

using namespace traffic;

namespace {

int failures = 0;
int failuresInTest = 0;

void check(bool ok, const std::string& what) {
  if (ok) return;
  failures++;
  if (++failuresInTest <= 5) std::printf("    FAILED: %s\n", what.c_str());
}
#define CHECK(condition) \
  check(condition, std::string(#condition) + " (line " + std::to_string(__LINE__) + ")")

void checkBetween(const std::string& what, double value, double low, double high) {
  std::printf("    %s: %.2f (allowed %.2f to %.2f)\n", what.c_str(), value, low, high);
  check(value >= low && value <= high, what);
}

Scenario parse(const std::string& text) {
  Scenario s;
  const std::string problem = s.load("traffic-scenario 1\n" + text);
  check(problem.empty(), "scenario: " + problem);
  return s;
}

double gapBetween(Vec2 a, Vec2 b) { return std::sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y)); }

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
        rule(lights[v.lane < 0 ? v.turn : v.leaving] != Light::kRed, "ran a red light");
      }
    }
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
};

int linkBetween(const Network& n, const std::string& from, const std::string& to) {
  for (size_t l = 0; l < n.links.size(); l++)
    if (n.nodes[n.links[l].from].name == from && n.nodes[n.links[l].to].name == to)
      return static_cast<int>(l);
  check(false, "no road " + from + " " + to);
  return 0;
}

const std::string kStraight =
    "node a 0 0\nnode m 600 0 signal\nnode b 1200 0\nroad a m lanes 1 speed 50\nroad m b lanes 1 speed 50\n";
const std::string kTee =
    "node w -500 0\nnode e 500 0\nnode s 0 400\nnode c 0 0\nroad w c lanes 1 speed 50\n"
    "road e c lanes 1 speed 50\nroad s c lanes 1 speed 50\n";

// ---------------------------------------------------------------- Unit tests

void rejectsBadScenarios() {
  Scenario s;
  auto bad = [&](const std::string& text) { check(!s.load(text).empty(), "accepted: " + text); };
  bad("");
  bad("traffic-scenario 2\n");
  bad("node a 0 0\n");
  const std::string head = "traffic-scenario 1\nnode a 0 0\nnode b 100 0\nnode c 200 0\n";
  CHECK(s.load("\xEF\xBB\xBF" + head + "road a b lanes 1 speed 50 # comment\r\n").empty());
  // A bend right next to the junction, on the inside of which the lane would run backwards.
  const std::string bend = head + "node s 100 -200\nroad a b lanes 1 speed 50\nroad b c lanes 1 speed 50\n";
  bad(bend + "node d 200 8\nroad d b lanes 1 speed 50 via 100 8\n");
  for (const char* line :
       {"node a 5 5",
        "node d 1",
        "node d 1e3 0",
        "node d 0x1 0",
        "node d nan 0",
        "node d 1. 0",
        "node d - 0",
        "node d 1234567890123456 0",
        "node d 0 0 lights",
        "road a a lanes 1 speed 50",
        "road a z lanes 1 speed 50",
        "road a b lanes 3 speed 50",
        "road a b lanes 1.5 speed 50",
        "road a b lanes 1 speed 0",
        "road a b lanes 1 speed 50 via 50",
        "road a b lanes 1 speed 50 via",
        "road a b lanes 1",
        "seed 1.5",
        "seed -1",
        "demand a b",
        "demand a b -1",
        "demand a a 5",
        "required a",
        "teleport a b",
        "demand a c 10",                               // c has no road
        "node d 0 0\nroad a d lanes 1 speed 50",       // no length
        "node d 5 0\nroad a d lanes 1 speed 50",       // too short
        "road a b lanes 1 speed 50 via 100 100 0 1",   // turns back on itself
        "road a b lanes 1 speed 50 via 50 40 50 -40",  // bends too tight for its width
        "node d 60 8\nnode e 60 100\nroad b d lanes 1 speed 50\nroad d e lanes 1 speed 50 via 60 11 110 11",
        "road a b lanes 1 speed 50\nroad a c lanes 1 speed 50",  // on top of each other
        "node d 0 100 signal\nroad a d lanes 1 speed 50"})       // signal at a dead end
    bad(head + line + "\n");
}

void derivesLanesAndTurns() {
  const Scenario s = parse(
      "node w -200 0\nnode e 200 0\nnode n 0 -200\nnode s 0 200\nnode c 0 0\nroad w c lanes 2 speed 50\n"
      "road e c lanes 2 speed 50\nroad n c lanes 1 speed 50\nroad s c lanes 1 speed 50\n");
  const Network& n = s.network;
  const int in = linkBetween(n, "w", "c");
  const int kerb = n.links[in].firstLane, inner = kerb + 1;
  // From the west, on the right-hand side of the road: south is right, north is left.
  CHECK(n.serves(kerb, linkBetween(n, "c", "s")) && !n.serves(inner, linkBetween(n, "c", "s")));
  CHECK(n.serves(inner, linkBetween(n, "c", "n")) && !n.serves(kerb, linkBetween(n, "c", "n")));
  CHECK(n.serves(kerb, linkBetween(n, "c", "e")) && n.serves(inner, linkBetween(n, "c", "e")));
  CHECK(!n.serves(kerb, linkBetween(n, "c", "w")) && !n.serves(inner, linkBetween(n, "c", "w")));
  CHECK(n.lanes[kerb].path.points[0].y > n.lanes[inner].path.points[0].y);
  std::map<std::pair<std::string, std::string>, int> rank;
  for (const Turn& t : n.turns)
    rank[{n.nodes[n.links[t.fromLink].from].name, n.nodes[n.links[t.toLink].to].name}] = t.rank;
  CHECK((rank[{"w", "e"}] == 1 && rank[{"w", "s"}] == 1 && rank[{"w", "n"}] == 2));
  CHECK((rank[{"s", "e"}] == 2 && rank[{"s", "n"}] == 3 && rank[{"s", "w"}] == 4));
  for (const Lane& lane : n.lanes)
    if (n.nodes[n.links[lane.link].to].name == "c") check(!lane.turns.empty(), "a lane leads nowhere");
}

// Any junction shape the rules accept must give every lane somewhere to go and connect every pair of roads.
void anyShapeWorks() {
  int accepted = 0;
  const double xs[] = {300, 210, 0, -210, -300, -210, 0, 210, 280, 110, -120, -290};
  const double ys[] = {0, 210, 300, 210, 0, -210, -300, -210, 110, 280, 270, -90};
  for (int set = 1; set < 4096; set += 13) {
    std::string text = "node c 0 0 signal\n";
    std::vector<std::string> names;
    for (int i = 0; i < 12; i++) {
      if (!(set >> i & 1)) continue;
      names.push_back("p" + std::to_string(i));
      text += "node " + names.back() + " " + std::to_string(static_cast<int>(xs[i])) + " " +
              std::to_string(static_cast<int>(ys[i])) + "\nroad " + names.back() + " c lanes " +
              std::to_string(1 + (set + i) % 2) + " speed 50\n";
    }
    Scenario s;
    if (names.size() < 2 || !s.load("traffic-scenario 1\n" + text).empty()) continue;
    accepted++;
    for (const auto& from : names) {
      for (const auto& to : names)
        if (from != to)
          s.required.push_back({s.network.links[linkBetween(s.network, from, "c")].from,
                                s.network.links[linkBetween(s.network, to, "c")].from});
      const Link& in = s.network.links[linkBetween(s.network, from, "c")];
      for (int k = 0; k < in.lanes; k++)
        check(!s.network.lanes[in.firstLane + k].turns.empty(), "lane leads nowhere");
    }
    for (int t : s.network.junctions[0].turns) {
      const Turn& turn = s.network.turns[t];
      const auto& stages = s.network.junctions[0].stages;
      check(std::count_if(stages.begin(), stages.end(),
                          [&](const Stage& g) {
                            return !g.leftOnly && (g.first == turn.fromLink || g.second == turn.fromLink);
                          }) == 1,
            "a road does not get exactly one green in shape " + std::to_string(set));
    }
    check(s.missingRoutes().empty(), "roads not connected in shape " + std::to_string(set));
  }
  std::printf("    shapes tried: %d\n", accepted);
  CHECK(accepted > 200);
}

void greenLightDischarge() {
  for (double dt : {0.1, 0.2, 0.5}) {
    Watched w(parse(kStraight + "demand a b 3000\n"), dt);
    std::vector<double> greens;
    for (bool was = true; w.traffic.time() < 1200;) {
      const bool green = w.traffic.light(0) == Light::kGreen;
      if (green && !was) greens.push_back(w.traffic.time());
      was = green;
      w.step();
    }
    // Skip the first four cars of each green, which are still starting.
    int cars = 0;
    double seconds = 0;
    for (double green : greens) {
      std::vector<double> times;
      for (double t : w.entries[0])
        if (green > 300 && t > green && t <= green + 33) times.push_back(t);
      if (times.size() < 6) continue;
      cars += static_cast<int>(times.size()) - 4;
      seconds += times.back() - times[3];
    }
    CHECK(cars > 50);
    checkBetween("vehicles an hour per lane of green, step " + std::to_string(dt), cars * 3600 / seconds,
                 1500, 2000);
  }
}

// A steady stream with a known gap on the main road, and one driver waiting on the side road.
void sideRoadGap() {
  for (const char* exit : {"e", "w"}) {
    // The critical gap is where as many longer gaps were refused as shorter ones were taken (Raff's method).
    // Gaps are measured 150 m before the junction, where nobody brakes for the side road yet.
    Watched w(parse(kTee + "demand w e 500\ndemand s " + exit + " 1500\n"), 0.2);
    const auto& main = w.entries[0];
    const auto& side = w.entries[4];
    std::vector<double> upstream;
    std::vector<bool>
        waiting;  // For each main road vehicle: did a side road driver stand at the line as it passed?
    while (w.traffic.time() < 7200) {
      w.step();
      const auto& list = w.traffic.laneVehicles(4);
      const bool atLine =
          !list.empty() && w.traffic.vehicles()[list[0]].v < 1 && w.traffic.vehicles()[list[0]].turn < 0;
      while (waiting.size() < main.size()) waiting.push_back(atLine);
      size_t passed = main.size();
      for (int id : w.traffic.laneVehicles(0)) passed += w.traffic.vehicles()[id].x > 340;
      while (upstream.size() < passed) upstream.push_back(w.traffic.time());
    }
    std::vector<double> taken, refused;
    for (size_t i = 1; i < main.size(); i++) {
      if (main[i] < 600 || !waiting[i - 1]) continue;
      const bool used =
          std::any_of(side.begin(), side.end(), [&](double t) { return t > main[i - 1] && t < main[i]; });
      (used ? taken : refused).push_back(upstream[i] - upstream[i - 1]);
    }
    double critical = 0;
    for (auto count =
             [&](const std::vector<double>& gaps, bool longer) {
               return std::count_if(gaps.begin(), gaps.end(),
                                    [&](double g) { return (g > critical) == longer; });
             };
         count(refused, true) > count(taken, false); critical += 0.05) {
    }
    std::printf("    side road to %s: %zu gaps taken, %zu refused\n", exit, taken.size(), refused.size());
    checkBetween("critical gap", critical, 6, 7);
  }
}

void blockedRoadQueuesAndClears() {
  const Scenario s = parse(
      "node a 0 0\nnode m 300 0\nnode b 500 0\nnode side 300 300\nroad a m lanes 1 speed 50\nroad m b lanes "
      "1 speed 50\n"
      "road side m lanes 1 speed 50\ndemand a b 600\n");
  Watched w(s, 0.2, 900);
  const int first = linkBetween(s.network, "a", "m"), second = linkBetween(s.network, "m", "b");
  auto stopped = [&](int link) {
    int count = 0;
    for (int id : w.traffic.laneVehicles(s.network.links[link].firstLane))
      count += w.traffic.vehicles()[id].v < 1;
    return count;
  };
  w.run(120);
  CHECK(stopped(first) == 0);
  w.traffic.setBlocked(second, true);
  w.run(90);
  CHECK(stopped(second) > 3);
  CHECK(stopped(first) == 0);
  w.run(390);
  CHECK(stopped(second) >= 20);
  CHECK(stopped(first) >= 20);
  CHECK(w.traffic.waitingOutside() > 0);
  CHECK(!w.traffic.gridlocked());
  w.traffic.setBlocked(second, false);
  w.run(900);
  CHECK(w.traffic.counts().arrived == w.traffic.counts().due);
  CHECK(w.traffic.counts().due == 150);
}

void quietRoadsServeEveryone() {
  for (const char* control : {"", " signal"}) {
    for (int lanes : {1, 2}) {
      Watched w(parse(grid(3, 15, control, lanes, 200)), 0.2, 1200);
      w.run(1800);
      const Counts& c = w.traffic.counts();
      std::printf("    %d of %d trips arrived\n", c.arrived, c.due);
      CHECK(c.due > 150 && c.arrived == c.due && !w.traffic.gridlocked());
      for (const Trip& t : w.traffic.trips())
        check(t.arrived - t.due >= 0.95 * w.traffic.emptyRoadTime(t.demand), "faster than an empty road");
    }
  }
}

void heavyTrafficBreaksNoRule() {
  for (const char* control : {"", " signal"}) {
    for (int lanes : {1, 2}) {
      Watched w(parse(grid(4, 150, control, lanes, 120)), 0.2);
      w.run(1500);
      std::printf("    %s, %d lanes: %d arrived, %d on the road, longest inside a junction %.0f s%s\n",
                  *control ? "signals" : "give way", lanes, w.traffic.counts().arrived, w.traffic.inNetwork(),
                  w.longestInside, w.traffic.gridlocked() ? ", gridlocked" : "");
      CHECK(w.longestInside < 60);
      CHECK(w.traffic.counts().arrived > 300);
    }
  }
}

void laneDropMerges() {
  Watched w(
      parse("node a 0 0\nnode m 400 0\nnode b 800 0\nroad a m lanes 2 speed 50\nroad m b lanes 1 speed 50\n"
            "demand a b 2600\n"),
      0.2);
  w.run(1200);
  const auto& passed = w.entries[0];
  const double flow =
      static_cast<double>(std::count_if(passed.begin(), passed.end(), [](double t) { return t > 600; })) * 6;
  checkBetween("vehicles an hour through the merge", flow, 1000, 2200);
}

void bothLanesAreUsed() {
  Watched w(parse("node a 0 0\nnode m 400 0 signal\nnode b 800 0\nroad a m lanes 2 speed 50\n"
                  "road m b lanes 2 speed 50\ndemand a b 1200\n"),
            0.2, 1200);
  w.run(1500);
  CHECK(w.traffic.counts().arrived == w.traffic.counts().due);
  CHECK(w.laneEntries[0] > 120 && w.laneEntries[1] > 120);
}

// The front cars of both lanes can each need the other lane, with no other way to their destination.
void forkInTheWrongLane() {
  for (const char* control : {"", " signal"}) {
    for (int lanes : {1, 2}) {
      Watched w(
          parse("node w -500 0\nnode m -" + std::to_string(lanes == 1 ? 40 : 200) + " 0\nnode c 0 0" +
                control + "\nnode n 0 -300\nnode s 0 300\nroad w m lanes " + std::to_string(lanes) +
                " speed 50\nroad m c lanes 2 speed 50\nroad c n lanes 1 speed 50\nroad c s lanes 1 speed 50\n"
                "demand w n 200\ndemand w s 200\n"),
          0.2, 1800);
      w.run(3600);
      CHECK(w.traffic.counts().due == 200 && w.traffic.counts().arrived == 200);
    }
  }
}

// Two ways round a block. Whichever way most drivers on the long road in are taking is closed.
void routesAdapt() {
  const Scenario s = parse(
      "node w -6000 0\nnode m 40 0\nnode n 40 -100\nnode s 40 100\nnode b 400 0\nnode e 700 0\n"
      "road w m lanes 1 speed 50\nroad m n lanes 1 speed 50\nroad m s lanes 1 speed 50\n"
      "road n b lanes 1 speed 50\nroad s b lanes 1 speed 50\nroad b e lanes 2 speed 50\ndemand w e 750\n");
  Watched w(s, 0.2, 2400);
  const int north = linkBetween(s.network, "m", "n"), south = linkBetween(s.network, "m", "s");
  w.run(1200);
  CHECK(w.entries[north].size() > 40 && w.entries[south].size() > 40);  // Drivers spread over both.
  CHECK(w.missedTurns == 0);
  int balance = 0;
  for (int id : w.traffic.laneVehicles(0)) balance += w.traffic.vehicles()[id].route[1] == north ? 1 : -1;
  const int closed = balance > 0 ? north : south;
  const int before = w.changedRoutes;
  w.traffic.setBlocked(closed, true);
  w.run(1200);
  std::printf("    %d drivers changed route on the way\n", w.changedRoutes - before);
  CHECK(w.changedRoutes > before);
  w.traffic.setBlocked(closed, false);
  w.run(1200);
  CHECK(w.traffic.counts().arrived == w.traffic.counts().due);
}

// Two short lanes that fill up while the light is red leave some drivers first in line in the wrong one,
// beside drivers who are in the right one. They take the long way round.
void missedTurn() {
  const Scenario s = parse(
      "node w -500 0\nnode m -40 0\nnode c 0 0 signal\nnode n 0 -80\nnode s 0 80\nnode b 300 0\n"
      "node gn 0 -600\nnode gs 0 600\nroad w m lanes 1 speed 50\nroad m c lanes 2 speed 50\n"
      "road c n lanes 1 speed 50\nroad c s lanes 1 speed 50\nroad n b lanes 1 speed 50\nroad s b lanes 1 "
      "speed 50\n"
      "road n gn lanes 1 speed 50\nroad s gs lanes 1 speed 50\ndemand w gn 300\ndemand w gs 300\n");
  Watched w(s, 0.2, 1800);
  w.run(3600);
  std::printf("    missed turns: %d\n", w.missedTurns);
  CHECK(w.missedTurns > 0);
  CHECK(w.traffic.counts().arrived == w.traffic.counts().due);
}

// Braking distances at the highest speed limit, on roads too short for it, and at an exit that closes
// suddenly.
void fastRoadsStopInTime() {
  const std::string start = "node b 700 0\nnode c 0 0 signal\nroad c b lanes 1 speed 90\n";
  for (const char* length : {"30", "60", "700"}) {
    Watched w(
        parse("seed 2\n" + start + "node a -" + length + " 0\nroad a c lanes 1 speed 90\ndemand a b 400\n"),
        0.2, 3600);
    w.run(4000);
    CHECK(w.traffic.counts().arrived == 400);
  }
  Watched w(parse(start + "node a -700 0\nroad a c lanes 1 speed 90\ndemand a b 600\n"), 0.2, 1200);
  for (int i = 0; i < 60; i++) {
    w.traffic.setBlocked(0, i % 2 == 0);
    w.run(17.4);
  }
  CHECK(w.traffic.counts().arrived > 50);
}

void missingRoads() {
  Scenario s =
      parse(kTee +
            "node x 900 900\nnode y 900 1100\nroad x y lanes 1 speed 50\nrequired w e\nrequired w x\n"
            "demand w x 60\ndemand w e 60\n");
  CHECK(s.missingRoutes().size() == 1);
  Watched w(s, 0.2, 600);
  w.run(900);
  CHECK(w.traffic.emptyRoadTime(0) < 0);
  CHECK(w.traffic.counts().stranded == 10 && w.traffic.counts().arrived == 10);
}

void ringGridlockIsReported() {
  // Far more traffic than four small blocks can hold.
  Watched w(parse(grid(3, 300, "", 1, 60)), 0.2);
  for (int minute = 0; minute < 60 && !w.traffic.gridlocked(); minute++) w.run(60);
  CHECK(w.traffic.gridlocked());
  // It is real: some vehicles never move again.
  const auto before = w.traffic.vehicles();
  w.run(600);
  int stuck = 0;
  for (size_t i = 0; i < before.size(); i++) {
    const Vehicle& v = w.traffic.vehicles()[i];
    stuck += before[i].trip >= 0 && before[i].trip == v.trip && before[i].lane == v.lane &&
             std::abs(before[i].x - v.x) < 3;
  }
  std::printf("    %d vehicles did not move for ten minutes\n", stuck);
  CHECK(w.traffic.gridlocked() && stuck >= 4);
}

void repeatable() {
  const Scenario s = parse(grid(4, 100, " signal", 2, 150));
  Traffic a(s), b(s);
  a.run(3000);
  for (int i = 0; i < 3000; i++) b.run(1);
  CHECK(a.checksum() == b.checksum());
  b.run(1);
  CHECK(a.checksum() != b.checksum());
  Scenario other = s;
  other.seed = 2;
  Traffic c(other);
  c.run(3000);
  CHECK(a.checksum() != c.checksum());
}

// ---------------------------------------------------------------- Scenario files

// Recorded on x86-64 Linux with GCC. Every processor, system and compiler must give the same.
// After an intended change in behaviour, copy the new values that the failing test prints.
struct Expected {
  const char* file;
  double step;
  const char* checksum;
};
const Expected kExpected[] = {
    {"crossing.txt", 0.2, "2097640bfd0c4d54"},
    {"town.txt", 0.2, "65386ba45dace027"},
    {"skewed-six-way.txt", 0.2, "b3111715eb73f952"},
    {"town.txt", 0.5, "77301d29659995c4"},
};

void scenarioFiles(const std::string& folder) {
  for (const Expected& e : kExpected) {
    std::ifstream file(folder + "/" + e.file);
    std::stringstream text;
    text << file.rdbuf();
    Scenario s;
    const std::string problem = s.load(text.str());
    check(problem.empty(), std::string(e.file) + ": " + problem);
    if (!problem.empty()) continue;
    if (!s.required.empty()) CHECK(s.missingRoutes().empty());
    Watched w(s, e.step, 1200);
    w.run(1800);
    char checksum[17];
    std::snprintf(checksum, sizeof checksum, "%016llx",
                  static_cast<unsigned long long>(w.traffic.checksum()));
    const Counts& c = w.traffic.counts();
    std::printf("    %s step %.1f: %d due, %d arrived, checksum %s\n", e.file, e.step, c.due, c.arrived,
                checksum);
    check(std::string(checksum) == e.checksum,
          std::string("checksum differs from the recorded ") + e.checksum);
  }
}

}  // namespace

int main(int argc, char** argv) {
  std::vector<std::pair<const char*, std::function<void()>>> tests;
  const std::string mode = argc > 1 ? argv[1] : "";
  if (mode == "unit" && argc <= 3) {
    tests = {{"bad scenarios are rejected", rejectsBadScenarios},
             {"lanes, turns and priorities", derivesLanesAndTurns},
             {"any junction shape works", anyShapeWorks},
             {"green light discharge", greenLightDischarge},
             {"side road waits for a gap", sideRoadGap},
             {"blocked road queues back, then clears", blockedRoadQueuesAndClears},
             {"quiet roads serve everyone", quietRoadsServeEveryone},
             {"heavy traffic breaks no rule", heavyTrafficBreaksNoRule},
             {"two lanes into one", laneDropMerges},
             {"both lanes are used", bothLanesAreUsed},
             {"a fork with cars in the wrong lane", forkInTheWrongLane},
             {"routes adapt", routesAdapt},
             {"missed turn", missedTurn},
             {"fast roads stop in time", fastRoadsStopInTime},
             {"missing roads", missingRoads},
             {"gridlock is reported", ringGridlockIsReported},
             {"same input, same result", repeatable}};
  } else if (mode == "integration" && argc == 3) {
    tests = {{"scenario files", [&] { scenarioFiles(argv[2]); }}};
  } else {
    std::printf("usage: traffic_tests unit [NAME] | integration SCENARIO_FOLDER\n");
    return 2;
  }
  for (const auto& [name, test] : tests) {
    if (mode == "unit" && argc == 3 && std::string(name).find(argv[2]) == std::string::npos) continue;
    std::printf("%s\n", name);
    failuresInTest = 0;
    test();
    if (failuresInTest) std::printf("    %d checks failed\n", failuresInTest);
  }
  std::printf(failures ? "FAILED\n" : "all passed\n");
  return failures ? 1 : 0;
}
