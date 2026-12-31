// Tests of the player's changes to the roads, alone and with traffic on them.
#include <chrono>
#include <cstdint>
#include <fstream>
#include <sstream>

#include "../tools/grid.hpp"
#include "editing.hpp"
#include "rushhour.hpp"
#include "watched.hpp"

namespace {

// A main road from west to east with a side road, and a farm away from both.
const std::string kVillage =
    "node w -500 0\nnode e 500 0\nnode s 0 400\nnode c 0 0\nnode f 300 400\nnode g 300 700\n"
    "road w c lanes 1 speed 50\nroad c e lanes 1 speed 50\nroad s c lanes 1 speed 50\nroad f g lanes 1 speed "
    "50\n"
    "demand w e 300\ndemand e w 300\ndemand s e 100\n";

const std::string kTown =
    "node west -500 0\nnode east 620 0\nnode north 0 -450\nnode south 0 450\nnode n 0 -220\n"
    "node a 0 0 signal\nnode b 250 0\nnode c 0 250\nnode d 250 250\nnode e 250 -220\nnode mill 620 220\n"
    "road west a lanes 2 speed 50\nroad a b lanes 2 speed 50\nroad b east lanes 2 speed 50\n"
    "road north n lanes 1 speed 50\nroad n a lanes 1 speed 50\nroad a c lanes 1 speed 50\n"
    "road c south lanes 1 speed 50\nroad c d lanes 1 speed 30\nroad b d lanes 1 speed 40\n"
    "road b e lanes 1 speed 40\nroad n e lanes 1 speed 40 via 150 -220\nroad d mill lanes 1 speed 40 via 430 "
    "280\n"
    "demand west east 500\ndemand east west 450\ndemand north south 150\ndemand south north 150\n"
    "demand mill west 120\ndemand west mill 120\ndemand east south 120\n";

bool same(Vec2 a, Vec2 b) { return a.x == b.x && a.y == b.y; }

bool same(const std::vector<Vec2>& a, const std::vector<Vec2>& b) {
  return std::equal(a.begin(), a.end(), b.begin(), b.end(), [](Vec2 p, Vec2 q) { return same(p, q); });
}

bool same(const Network& a, const Network& b) {
  auto nodes = [](const Node& p, const Node& q) {
    return p.name == q.name && same(p.position, q.position) && p.control == q.control;
  };
  auto roads = [](const Road& p, const Road& q) {
    return p.a == q.a && p.b == q.b && p.lanes == q.lanes && p.speed == q.speed && same(p.via, q.via);
  };
  auto turns = [](const Turn& p, const Turn& q) {
    return p.fromLane == q.fromLane && p.toLane == q.toLane && p.rank == q.rank &&
           same(p.path.points, q.path.points);
  };
  return std::equal(a.nodes.begin(), a.nodes.end(), b.nodes.begin(), b.nodes.end(), nodes) &&
         std::equal(a.roads.begin(), a.roads.end(), b.roads.begin(), b.roads.end(), roads) &&
         std::equal(a.turns.begin(), a.turns.end(), b.turns.begin(), b.turns.end(), turns);
}

int roadAt(const Network& n, Vec2 p) {
  for (int r = 0; r < static_cast<int>(n.roads.size()); r++) {
    const auto line = centreLine(n, r);
    for (size_t i = 1; i < line.size(); i++) {
      const double left = gapBetween(line[i - 1], p), right = gapBetween(line[i], p);
      if (left + right < gapBetween(line[i - 1], line[i]) + 0.01) return r;
    }
  }
  check(false, "no road there");
  return 0;
}

void make(Editor& editor, const Editor::Plan& plan) {
  check(plan.problem.empty(), "refused: " + plan.problem);
  CHECK(editor.commit(plan));
  check(editor.cost() == plan.cost, "the cost differs from the one shown before");
}

void costsByHand() {
  Editor editor(parse(kVillage));
  CHECK(editor.cost() == 0);
  // 300 m from the farm's road end to the side road's own end is refused: that leads off the map.
  CHECK(editor.planDemolition(0).problem.find("off the map") != std::string::npos);
  // From the farm to the main road: 400 m.
  make(editor, editor.planRoad({300, 405}, {300, 4}, 1, 10));
  CHECK(editor.network().roads.size() == 6);
  CHECK(editor.cost() == 400 * 1000);
  // Two lanes instead: 400 * 1,600.
  make(editor, editor.planLanes(roadAt(editor.network(), {300, 200}), 2));
  CHECK(editor.cost() == 400 * 1600);
  // The piece of the main road between the junctions, 300 m: + 300 * 500.
  make(editor, editor.planLanes(roadAt(editor.network(), {150, 0}), 2));
  CHECK(editor.cost() == 640000 + 150000);
  // Lights at the new junction.
  const int node = static_cast<int>(editor.network().nodes.size()) - 1;
  make(editor, editor.planControl(node, Control::kSignal));
  CHECK(editor.cost() == 790000 + 50000);
  // Without the new road, its junction, its lights and its price are gone. The widened piece stays separate.
  make(editor, editor.planDemolition(roadAt(editor.network(), {300, 200})));
  CHECK(editor.cost() == 150000);
  CHECK(editor.network().nodes[node].control == Control::kGiveWay);
  // Back to one lane, the main road is whole again.
  make(editor, editor.planLanes(roadAt(editor.network(), {150, 0}), 1));
  CHECK(editor.cost() == 0);
  CHECK(same(editor.network(), parse(kVillage).network) || editor.network().roads.size() == 5);
  make(editor, editor.planRoad({300, 400}, {300, 0}, 1, 10));
  make(editor, editor.planDemolition(roadAt(editor.network(), {300, 200})));
  CHECK(editor.cost() == 0);
  CHECK(editor.network().roads.size() == 4);

  // Original roads: 250 m demolished, and 250 m narrowed.
  Editor town(parse(kTown));
  make(town, town.planDemolition(roadAt(town.network(), {100, 250})));
  CHECK(town.cost() == 250 * 100);
  make(town, town.planLanes(roadAt(town.network(), {100, 0}), 1));
  CHECK(town.cost() == 25000 + 25000);
  // Taking lights away is free, and so is putting them back.
  make(town, town.planControl(5, Control::kGiveWay));
  CHECK(town.cost() == 50000);
  make(town, town.planControl(5, Control::kSignal));
  CHECK(town.cost() == 50000);
}

void refusals() {
  Editor editor(parse(kTown));
  const Network before = editor.network();
  auto refused = [&](const Editor::Plan& plan, const char* what) {
    std::printf("    %s: %s\n", what, plan.problem.c_str());
    check(!plan.problem.empty(), std::string("allowed: ") + what);
    CHECK(!editor.commit(plan));
    CHECK(same(editor.network(), before) && !editor.canUndo() && editor.cost() == 0);
  };
  refused(editor.planRoad({100, 100}, {105, 100}, 1, 1), "5 m");
  refused(editor.planRoad({20, 20}, {30, -20}, 1, 60), "both ends at the same junction");
  refused(editor.planRoad({20, 5}, {230, 5}, 1, 1), "on top of a road");
  refused(editor.planRoad({0, 0}, {250, 0}, 1, 1), "a road that is there already");
  refused(editor.planRoad({100, 0}, {150, -10}, 1, 1), "a very sharp angle");
  refused(editor.planDemolition(0), "a road that leads off the map");
  refused(editor.planControl(10, Control::kSignal), "lights where nothing crosses");
  CHECK(!editor.undo() && !editor.redo());
}

void crossingsBecomeJunctions() {
  Editor editor(parse(kTown));
  // Down through three streets.
  Editor::Plan plan = editor.planRoad({125, -300}, {125, 350}, 1, 5);
  make(editor, plan);
  CHECK(plan.line.size() == 5);
  CHECK(editor.network().nodes.size() == 11 + 5);
  CHECK(editor.network().roads.size() == 12 + 3 + 4);
  // Rounding must not make the pieces of one long road cross each other.
  Editor slanted(parse(kTown));
  make(slanted, slanted.planRoad({536.32458686828613, -34.32129442691803},
                                 {-309.63529586791992, -377.75450348854065}, 1, 20));
  // Close to a junction, the new road goes through it. A diagonal through a and d touches both.
  Editor other(parse(kTown));
  plan = other.planRoad({-150, -140}, {400, 420}, 1, 5);
  make(other, plan);
  int at = 0;
  for (Vec2 p : plan.line) at += same(p, {0, 0}) || same(p, {250, 250});
  CHECK(at == 2);
  // The first road is found where it is drawn, not only at its ends.
  CHECK(same(other.snap({-250, 12}, 20), {-250, 0}));
  CHECK(same(other.snap({12, 12}, 20), {0, 0}));
  CHECK(same(other.snap({-250, 32}, 20), {-250, 32}));
  // Never right at the edge of the map.
  CHECK(gapBetween(other.snap({-498, 3}, 20), {-470, 0}) < 0.001);
}

// A quarter of a circle around the origin, as a finger draws it.
std::vector<Vec2> arc(Vec2 from, Vec2 to, double wobble) {
  std::vector<Vec2> stroke;
  for (int i = 0; i <= 16; i++) {
    const double u = i / 16.0;
    const Vec2 p = from * (1 - u) + to * u;
    stroke.push_back(unit(p) * (norm(from) + (i % 2 ? wobble : -wobble)));
  }
  return stroke;
}

void straightJoins() {
  Editor ground(
      parse("node a -200 0\nnode b 0 0\nnode c 200 0\n"
            "road a b lanes 1 speed 50\nroad b c lanes 1 speed 50\n"));
  const RoadKind kind{1, Flow::kTwoWay, Height::kGround};
  const auto straight = ground.planRoad({{15, -100}, {30, -40}, {15, 100}}, kind, 12, true);
  CHECK(straight.line.size() == 3 && straight.joins.size() == 3);
  for (Vec2 p : straight.line) CHECK(std::abs(p.x - 15) < 1e-6);
  CHECK(straight.joinCosines == std::vector<double>({-1, 0, -1}));

  Editor bridge(
      parse("node a -200 0\nnode b 200 0\nnode c -200 -200\nnode d 200 -200\n"
            "road a b lanes 1 speed 50 bridge\nroad c d lanes 1 speed 50\n"));
  const auto under = bridge.planRoad({{0, -200}, {0, 0}}, kind, 10, true);
  CHECK(under.made() && under.joinCosines == std::vector<double>({0, -1}));
}

void curves() {
  // Round the corner between two streets.
  Editor editor(parse(kTown));
  Editor::Plan plan = editor.planRoad(arc({-150, 0}, {0, -150}, 2), 1, 10);
  make(editor, plan);
  CHECK(plan.joins.size() == 2 && plan.joins[0].y == 0 && plan.joins[1].x == 0);
  CHECK(plan.line.size() > 10 && plan.speed == kNewRoadSpeed);
  double furthest = 0;
  for (size_t i = 2; i < plan.line.size(); i++) {
    const Vec2 a = unit(plan.line[i - 1] - plan.line[i - 2]), b = unit(plan.line[i] - plan.line[i - 1]);
    furthest = std::max(furthest, std::abs(cross(a, b)));
  }
  check(furthest < 0.2, "the wobble of the finger is in the road");
  CHECK(editor.cost() == std::floor(measure(plan.line) + 0.5) * 1000);
  // A finger that is nearly straight means straight.
  plan = editor.planRoad({{300, -200}, {350, -196}, {400, -203}, {500, -200}}, 1, 5);
  CHECK(plan.line.size() == 2);
  // Across a street: a junction there, a curve on both sides.
  Editor other(parse(kTown));
  plan = other.planRoad(arc({-200, -300}, {200, -300}, 0), 1, 5);
  make(other, plan);
  CHECK(plan.joins.size() == 3 && std::abs(plan.joins[1].x) < 1e-9);
  // A new road through a curve splits it, and gone again leaves it nearly as it was.
  const double before = other.cost();
  make(other, other.planRoad({-100, -420}, {-100, -250}, 1, 1));
  CHECK(other.network().roads.size() == 12 + 1 + 2 + 3);
  make(other, other.planDemolition(roadAt(other.network(), {-100, -400})));
  make(other, other.planDemolition(roadAt(other.network(), {-100, -280})));
  CHECK(std::abs(other.cost() - before) <= 2000);
  // Tighter bends are slower, and too tight ones are refused.
  const Vec2 off = {-400, -300};
  auto bend = [&](double radius) {
    std::vector<Vec2> stroke = arc({-radius, 0}, {0, -radius}, 0);
    for (Vec2& p : stroke) p = p + off;
    return other.planRoad(stroke, 1, 1);
  };
  CHECK(bend(150).speed == kNewRoadSpeed);
  CHECK(bend(45).problem.empty() && bend(45).speed < 11 && bend(45).speed > 6);
  CHECK(other.planRoad({{-450, -300}, {-250, -300}, {-250, -270}, {-450, -270}}, 1, 1).problem ==
        "the bend is too tight");
  CHECK(other.planRoad({{-450, -350}, {-150, -150}, {-150, -450}, {-450, -250}}, 1, 1).problem ==
        "the road runs into itself");
}

// ---------------------------------------------------------------- With traffic

void farAwayNothingChanges() {
  Scenario s = parse(kTown);
  Editor editor(s);
  Watched edited(s), other(s);
  edited.run(600);
  other.run(600);
  // A cul-de-sac on the road to the south.
  make(editor, editor.planRoad({0, 350}, {-200, 350}, 1, 5));
  // On the way of many, who must not choose another one.
  make(editor, editor.planLanes(roadAt(editor.network(), {0, 420}), 2));
  edited.changeRoads(editor.network());
  const Network& old = s.network;
  int followed = 0;
  for (size_t i = 0; i < other.traffic.vehicles().size(); i++) {
    const Vehicle &a = other.traffic.vehicles()[i], &b = edited.traffic.vehicles()[i];
    if (a.trip < 0) continue;
    CHECK(a.trip == b.trip);
    const Vec2 p = other.traffic.position(a, 0), q = edited.traffic.position(b, 0);
    if (p.y > 200) continue;
    followed++;
    CHECK(same(p, q) && a.v == b.v);
    CHECK((a.turn < 0) == (b.turn < 0) && (a.leaving < 0) == (b.leaving < 0) && (a.lane < 0) == (b.lane < 0));
    std::vector<int> before, after;  // The junctions on the way, without the new one.
    for (int l : a.route) before.push_back(old.links[l].to);
    for (int l : b.route)
      if (const int n = editor.network().links[l].to; n < static_cast<int>(old.nodes.size()))
        after.push_back(n);
    CHECK(before == after);
  }
  std::printf("    %d cars followed\n", followed);
  CHECK(followed > 25);
  CHECK(edited.traffic.counts().stranded == 0);
  edited.run(300);
  CHECK(edited.traffic.counts().stranded == 0);
}

// In heavy traffic the planned way is often not the best one any more. Widening one road is no reason to
// change it, not even for those who will use that road.
void plansStay() {
  const Scenario s = parse(grid(6, 110, " signal", 1, 150));
  Editor editor(s);
  Traffic traffic(s);
  traffic.run(4501);
  auto ways = [&](const Network& n) {
    std::map<int, std::vector<int>> way;
    for (const Vehicle& v : traffic.vehicles())
      if (v.trip >= 0)
        for (int l : v.route) way[v.trip].push_back(n.links[l].to);
    return way;
  };
  const auto before = ways(s.network);
  make(editor, editor.planLanes(roadAt(s.network, {375, 300}), 2));
  traffic.changeRoads(editor.network());
  int changed = 0;
  const auto after = ways(editor.network());
  for (const auto& [trip, way] : after) changed += way != before.at(trip);
  std::printf("    %d of %d cars changed their way\n", changed, static_cast<int>(after.size()));
  CHECK(after.size() > 200 && changed == 0);
}

// What is known about the roads survives a change somewhere else.
void jamsAndClosuresStay() {
  const Scenario s = parse(
      "node w -3000 0\nnode m 40 0\nnode n 40 -100\nnode s 40 100\nnode b 400 0\nnode e 900 0\n"
      "road w m lanes 1 speed 50\nroad m n lanes 1 speed 50\nroad m s lanes 1 speed 50\n"
      "road n b lanes 1 speed 50\nroad s b lanes 1 speed 50\nroad b e lanes 2 speed 50\ndemand w e 750\n");
  for (const char* closed : {"n", "s"}) {
    Editor editor(s);
    Watched w(s);
    w.traffic.setBlocked(linkBetween(s.network, "m", closed), true);
    w.run(1201);  // Not when the roads are measured anyway.
    make(editor, editor.planRoad({650, 0}, {650, 200}, 1, 5));
    w.changeRoads(editor.network());
    const int link = linkBetween(editor.network(), "m", closed), last = w.traffic.counts().entered;
    int wrong = 0, entered = 0;
    for (int i = 0; i < 100; i++) {
      w.step();
      for (const Vehicle& v : w.traffic.vehicles()) {
        if (v.trip < last || i % 10) continue;
        entered++;
        wrong += std::count(v.route.begin(), v.route.end(), link) > 0;
      }
    }
    check(entered > 0 && wrong == 0, "new drivers head for the jam");
    w.run(60);
    check(w.entries[link].empty(), "a closed road opened");
  }
}

void demolishedRoad() {
  Scenario s = parse(kTown);
  Editor editor(s);
  Watched w(s);
  w.run(900);
  // The main street between the two big junctions.
  const int road = roadAt(editor.network(), {100, 0});
  int on = 0, planned = 0;
  for (const Vehicle& v : w.traffic.vehicles()) {
    if (v.trip < 0) continue;
    const bool there = v.route[0] / 2 == road;
    on += there;
    planned += !there && std::any_of(v.route.begin(), v.route.end(), [&](int l) { return l / 2 == road; });
  }
  const Counts before = w.traffic.counts();
  make(editor, editor.planDemolition(road));
  w.changeRoads(editor.network());
  const Counts& after = w.traffic.counts();
  std::printf("    %d cars on it, %d more planned to use it, %d stranded\n", on, planned, after.stranded);
  CHECK(on > 0 && planned > 5);
  CHECK(after.stranded == on);
  CHECK(w.traffic.inNetwork() == before.entered - before.arrived - on);
  w.run(900);
  CHECK(after.stranded == on);
  CHECK(after.arrived > before.arrived + 100);
  // Cut off: those who need the way south, and only those, cannot leave any more.
  make(editor, editor.planDemolition(roadAt(editor.network(), {0, 100})));
  make(editor, editor.planDemolition(roadAt(editor.network(), {100, 250})));
  s.network = editor.network();
  CHECK(s.missingRoutes().size() == 3);
  w.changeRoads(editor.network());
  const int stranded = after.stranded;
  w.run(600);
  CHECK(after.stranded > stranded + 50);
  // Undone, everyone can leave again.
  editor.undo();
  w.changeRoads(editor.network());
  const int final = after.stranded;
  w.run(600);
  CHECK(after.stranded == final);
}

void queueOnNarrowedRoad() {
  Scenario s = parse(
      "node a -300 0\nnode m 0 0 signal\nnode b 300 0\nnode n 0 -300\nroad a m lanes 2 speed 50\n"
      "road m b lanes 1 speed 50\nroad m n lanes 1 speed 50\ndemand a b 1500\ndemand a n 300\ndemand b a "
      "400\n");
  Editor editor(s);
  Watched w(s);
  w.run(900);
  const int before = w.traffic.inNetwork();
  make(editor, editor.planLanes(0, 1));
  w.changeRoads(editor.network());
  std::printf("    %d of %d cars had no room\n", w.traffic.counts().stranded, before);
  CHECK(w.traffic.counts().stranded > 0 && w.traffic.counts().stranded < before / 2);
  w.run(300);
  editor.undo();
  w.changeRoads(editor.network());
  w.run(300);
  CHECK(!w.traffic.gridlocked());
}

// ---------------------------------------------------------------- Random edits

struct Random {
  uint64_t state;
  double next() {
    state = state * 6364136223846793005ULL + 1442695040888963407ULL;
    return static_cast<double>(state >> 40) / 16777216.0;
  }
  int below(int n) { return static_cast<int>(next() * n); }
};

Editor::Plan anyPlan(const Editor& editor, Random& random, double size) {
  const Network& n = editor.network();
  auto place = [&] {
    if (random.next() < 0.3) return n.nodes[random.below(static_cast<int>(n.nodes.size()))].position;
    return Vec2{(random.next() * 1.2 - 0.6) * size, (random.next() * 1.2 - 0.6) * size};
  };
  const double what = random.next();
  const int road = random.below(static_cast<int>(n.roads.size())),
            node = random.below(static_cast<int>(n.nodes.size()));
  if (what < 0.25) return editor.planRoad(place(), place(), 1 + random.below(2), random.next() * 40);
  if (what < 0.5) {
    std::vector<Vec2> stroke = {place(), place()};
    const Vec2 middle = (stroke[0] + stroke[1]) * 0.5, across = rightOf(stroke[1] - stroke[0]) * 0.5;
    stroke.insert(stroke.begin() + 1, middle + across * (random.next() * 2 - 1));
    return editor.planRoad(stroke, 1 + random.below(2), random.next() * 40);
  }
  if (what < 0.75) return editor.planDemolition(road);
  if (what < 0.9) return editor.planLanes(road, 1 + random.below(2));
  return editor.planControl(node, random.next() < 0.5 ? Control::kSignal : Control::kGiveWay);
}

void randomEditsCanBeUndone() {
  int made = 0, refused = 0;
  std::map<std::string, int> reasons;
  for (uint64_t seed = 1; seed <= 15; seed++) {
    Random random{seed};
    const Scenario s = parse(kTown);
    Editor editor(s);
    struct State {
      Network network;
      double cost;
    };
    std::vector<State> states = {{editor.network(), 0}};
    for (int i = 0; i < 150; i++) {
      const Editor::Plan plan = anyPlan(editor, random, 1000);
      if (!plan.problem.empty()) {
        refused++;
        reasons[plan.problem]++;
        CHECK(!editor.commit(plan) && same(editor.network(), states.back().network));
        continue;
      }
      make(editor, plan);
      made++;
      Network again = editor.network();
      check(again.build().empty() && same(again, editor.network()), "the network does not build");
      for (size_t n = 0; n < s.network.nodes.size(); n++)
        CHECK(same(again.nodes[n].position, s.network.nodes[n].position) &&
              again.nodes[n].name == s.network.nodes[n].name);
      for (const Demand& d : s.demand) CHECK(again.roadCount(d.from) == 1 && again.roadCount(d.to) == 1);
      CHECK(editor.cost() >= 0);
      states.push_back({editor.network(), editor.cost()});
      if (random.next() < 0.3) {
        const int back = 1 + random.below(std::min(8, static_cast<int>(states.size()) - 1));
        for (int k = 1; k <= back; k++) {
          CHECK(editor.undo());
          const State& expected = states[states.size() - 1 - static_cast<size_t>(k)];
          CHECK(same(editor.network(), expected.network) && editor.cost() == expected.cost);
        }
        const int forward = random.below(back + 1);
        for (int k = 1; k <= forward; k++) {
          CHECK(editor.redo());
          const State& expected = states[states.size() - 1 - static_cast<size_t>(back - k)];
          CHECK(same(editor.network(), expected.network) && editor.cost() == expected.cost);
        }
        states.resize(states.size() - static_cast<size_t>(back - forward));
      }
    }
    while (editor.undo()) {
    }
    CHECK(same(editor.network(), s.network) && editor.cost() == 0);
  }
  std::printf("    %d changes made, %d refused\n", made, refused);
  for (const auto& [reason, count] : reasons) std::printf("    %5d %s\n", count, reason.c_str());
  CHECK(made > 1000);
}

void randomEditsInTraffic() {
  int made = 0, stranded = 0, arrived = 0;
  for (uint64_t seed = 1; seed <= 12; seed++) {
    Random random{seed * 77};
    const Scenario s =
        parse(seed % 2 ? kTown : grid(4, 60, seed % 4 ? "" : " signal", 1 + (seed % 3 == 0), 180));
    Editor editor(s);
    Watched w(s);
    w.run(300);
    for (int i = 0; i < 40; i++) {
      const double what = random.next();
      const Editor::Plan plan = anyPlan(editor, random, 900);
      if (what < 0.2 ? !editor.undo() : what < 0.3 ? !editor.redo() : !editor.commit(plan)) continue;
      made++;
      w.changeRoads(editor.network());
      w.run(random.next() < 0.3 ? 0.2 : random.next() * 60);
    }
    stranded += w.traffic.counts().stranded;
    arrived += w.traffic.counts().arrived;
  }
  std::printf("    %d changes, %d cars arrived, %d stranded\n", made, arrived, stranded);
  CHECK(made > 200 && arrived > 3000);
}

void buildingsAreInTheWay() {
  Scenario s = parse(kVillage + "block 100 7 160 60\nblock -300 60 -100 300\nblock 480 100 520 140\n");
  Editor editor(s);
  const std::string reason = "a building is in the way";
  const int east = roadAt(s.network, {250, 0}), west = roadAt(s.network, {-250, 0});
  CHECK(editor.planLanes(east, 2).problem == reason);
  CHECK(editor.planLanes(east, 2).obstacle.size() == 4 && editor.planLanes(east, 2).obstacle[0].x == 100);
  CHECK(editor.planLanes(west, 2).problem.empty());
  CHECK(editor.planRoad({-200, 0}, {0, 200}, 1, 5).problem == reason);       // Cuts a corner.
  CHECK(editor.planRoad({-200, 100}, {-200, 200}, 1, 1).problem == reason);  // All inside.
  CHECK(editor.planRoad({-90, 0}, {0, 90}, 1, 5).problem.empty());
  // A road needs half its own width and a metre.
  CHECK(editor.planRoad({-305, 60}, {-305, 200}, 1, 1).problem.empty());
  CHECK(editor.planRoad({-305, 60}, {-305, 200}, 2, 1).problem == reason);
  CHECK(editor.planRoad({-304, 60}, {-304, 200}, 1, 1).problem == reason);
  CHECK(editor.cost() == 0);
}

void housesCanBeBought() {
  Scenario s = parse(kVillage + "house 100 7 160 60\nhouse -300 60 -100 300\nblock 480 100 520 140\n");
  Editor editor(s);
  const int east = roadAt(s.network, {250, 0});
  const Scenario empty = parse(kVillage);
  const double wider = Editor(empty).planLanes(east, 2).cost;
  const Editor::Plan plan = editor.planLanes(east, 2);
  CHECK(plan.problem.empty() && plan.bought == std::vector<int>{0} && plan.cost == wider + kHouseCost);
  CHECK(editor.bought().empty());  // Not before the change is made.
  CHECK(editor.commit(plan) && editor.bought() == std::vector<int>{0} && editor.cost() == plan.cost);
  // A second road through the same garden pays once, and a road back to what it was gives the house back.
  const std::string text = editor.save();
  CHECK(editor.commit(editor.planLanes(roadAt(editor.network(), {250, 0}), 1)));
  CHECK(editor.bought().empty() && editor.cost() == 0);
  CHECK(editor.restore(text) && editor.bought().size() == 1 && editor.cost() == plan.cost);
  CHECK(editor.undo() && editor.cost() == 0);
  CHECK(editor.planRoad({500, 0}, {500, 200}, 1, 5).problem == "a building is in the way");
}

void designsCanBeJudged() {
  Scenario s = parse(kTown);
  s.target = 99;
  s.delayLimit = 3600;
  Editor editor(s);
  const RushHourResult before = rushHourTest(s, editor.network());
  make(editor, editor.planRoad({-250, 0}, {0, 250}, 1, 10));
  make(editor, editor.planLanes(roadAt(editor.network(), {0, 350}), 1));
  const RushHourResult after = rushHourTest(s, editor.network());
  std::printf("    congestion %.1f, then %.1f with a new road\n", before.congestion, after.congestion);
  CHECK(before.connected && after.connected && after.trips == before.trips);
  CHECK(after.congestion != before.congestion);
}

// The budgets are for the phone, which takes about twice as long.
void editingIsQuick() {
  const Scenario s = parse(grid(8, 130, " signal", 2, 150));
  Editor editor(s);
  Traffic traffic(s);
  traffic.run(3000);
  auto milliseconds = [](auto work) {
    double best = 1e9;
    for (int i = 0; i < 5; i++) {
      const auto start = std::chrono::steady_clock::now();
      work();
      best = std::min(
          best, std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start).count());
    }
    return best;
  };
  Editor::Plan plan;
  checkBetween("plan, ms", milliseconds([&] { plan = editor.planRoad({-100, 70}, {1100, 80}, 1, 5); }), 0,
               25);
  make(editor, plan);
  checkBetween("undo, redo and change the traffic twice, ms", milliseconds([&] {
                 editor.undo();
                 traffic.changeRoads(editor.network());
                 editor.redo();
                 traffic.changeRoads(editor.network());
               }),
               0, 100);
}

}  // namespace

// Milestone 6: the budgets of the first level allow different kinds of change, and nothing free or obvious
// wins.
void firstLevel(const std::string& folder) {
  std::ifstream file(folder + "/junction.txt");
  std::stringstream text;
  text << file.rdbuf();
  Scenario level;
  const std::string problem = level.load(text.str());
  check(problem.empty() && level.budgets.size() == 3, "junction.txt: " + problem);
  if (failuresInTest) return;
  const double easy = level.budgets[0], normal = level.budgets[1], hard = level.budgets[2];

  // The start and the end of roads to build, places on roads to widen and to demolish.
  struct Changes {
    std::vector<std::pair<Vec2, Vec2>> build;
    std::vector<Vec2> widen, demolish;
    bool lights = true;
  };
  auto design = [&](const char* name, double budget, bool wins, const Changes& changes) {
    Editor editor(level);
    for (const auto& [from, to] : changes.build) make(editor, editor.planRoad(from, to, 1, 5));
    for (Vec2 at : changes.widen) make(editor, editor.planLanes(roadAt(editor.network(), at), 2));
    for (Vec2 at : changes.demolish) make(editor, editor.planDemolition(roadAt(editor.network(), at)));
    if (!changes.lights) make(editor, editor.planControl(4, Control::kGiveWay));
    std::printf("    %-34s $%4.0fk, congestion", name, editor.cost() / 1000);
    check(editor.cost() <= budget, std::string(name) + " is over budget");
    Scenario s = level;
    for (uint64_t seed : {level.seed, uint64_t{1}, uint64_t{2}}) {
      s.seed = seed;
      const RushHourResult r = rushHourTest(s, editor.network());
      std::printf(" %.0f", std::max({r.thirds[0], r.thirds[1], r.thirds[2]}));
      check(r.won() == wins, std::string(name) + (wins ? " does not win" : " wins"));
    }
    std::printf(wins ? ": won\n" : ": lost\n");
  };
  const std::pair<Vec2, Vec2> northWest{{-190, 0}, {0, -190}}, southEast{{200, 0}, {0, 200}},
      northEast{{180, 0}, {0, -250}}, southWest{{-250, 0}, {0, 250}};
  design("as it is", hard, false, {});
  design("no lights", hard, false, {{}, {}, {}, false});
  design("wider main road", easy, false, {{}, {{-100, 0}, {100, 0}}, {}});
  design("wider main road, no lights", easy, false, {{}, {{-100, 0}, {100, 0}}, {}, false});
  design("two ways round, lights stay", hard, false, {{northWest, southEast}, {}, {}});
  design("two ways round, no lights", hard, true, {{northWest, southEast}, {}, {}, false});
  design("north road led round, wider west", hard, true,
         {{northWest}, {{-100, 0}, {-300, 0}}, {{0, -100}}, false});
  design("two ways round, wider at lights", normal, true,
         {{northWest, southEast}, {{-100, 0}, {100, 0}}, {}});
  design("four ways round", easy, true, {{northWest, southEast, northEast, southWest}, {}, {}});

  // The houses leave no room for wider roads to the north and the south.
  Editor editor(level);
  for (Vec2 at : {Vec2{0, -100}, Vec2{0, 100}})
    CHECK(editor.planLanes(roadAt(editor.network(), at), 2).problem == "a building is in the way");
}

std::vector<Test> editingTests() {
  return {{"costs of changes", costsByHand},
          {"impossible changes are refused", refusals},
          {"buildings are in the way", buildingsAreInTheWay},
          {"houses can be bought", housesCanBeBought},
          {"new roads join the roads they cross", crossingsBecomeJunctions},
          {"straight strokes keep their line and mark actual joins", straightJoins},
          {"a finger draws curves", curves},
          {"a change far away is not noticed", farAwayNothingChanges},
          {"cars keep their planned way", plansStay},
          {"jams and closures stay", jamsAndClosuresStay},
          {"cars on a demolished road", demolishedRoad},
          {"a queue on a narrowed road", queueOnNarrowedRoad},
          {"random changes can be undone", randomEditsCanBeUndone},
          {"random changes in traffic", randomEditsInTraffic},
          {"edited roads take the rush-hour test", designsCanBeJudged},
          {"changes are quick", editingIsQuick}};
}
