// Tests of one-way roads, bridges, tunnels, roundabouts, signs, lane turns and saved designs.
#include "editing.hpp"
#include "rushhour.hpp"
#include "watched.hpp"

namespace {

const std::string kCross =
    "node w -400 0\nnode e 400 0\nnode n 0 -400\nnode s 0 400\nnode c 0 0 signal\n"
    "road w c lanes 1 speed 50\nroad e c lanes 1 speed 50\nroad n c lanes 1 speed 50\nroad s c lanes 1 speed "
    "50\n"
    "demand w e 300\ndemand e w 300\ndemand n s 200\ndemand s n 200\ndemand w s 80\ndemand s e 80\n"
    "demand e n 80\ndemand n w 80\n";

RoadKind oneWay(int lanes) { return {lanes, Flow::kForward, Height::kGround}; }

void make(Editor& editor, const Editor::Plan& plan) {
  check(plan.problem.empty(), "refused: " + plan.problem);
  CHECK(editor.commit(plan));
  check(editor.cost() == plan.cost, "the cost differs from the one shown before");
}

void oneWayRoadsCarryTheirLanes() {
  for (const int lanes : {1, 2, 3, 4}) {
    Watched w(parse("node a -600 0\nnode m 0 0\nnode b 600 0\nroad a m lanes " + std::to_string(lanes) +
                    " speed 50 one-way\nroad m b lanes " + std::to_string(lanes) +
                    " speed 50 one-way\ndemand a b " + std::to_string(1300 * lanes) + "\n"));
    w.run(1500);
    const double perHour = w.traffic.counts().arrived * 3600.0 / (1500 - 90);
    checkBetween(std::to_string(lanes) + " lanes, cars an hour", perHour, 1200 * lanes, 1350 * lanes);
  }
  // Against the direction there is no way.
  CHECK(parse("node a 0 0\nnode b 300 0\nroad a b lanes 1 speed 50 one-way\ndemand b a 10\n")
            .missingRoutes()
            .size() == 1);
}

// Drivers on wide one-way streets have to reach the right lane, also from the far side.
void wideOneWayStreets() {
  Watched w(
      parse("node in -500 0\nnode c 0 0 signal\nnode d 250 0\nnode e 600 0\nnode n 0 -400\nnode s 0 400\n"
            "node m 250 -400\nnode k 250 400\n"
            "road in c lanes 4 speed 50 one-way\nroad c d lanes 3 speed 50 one-way\n"
            "road d e lanes 2 speed 50 one-way\nroad s c lanes 1 speed 50\nroad c n lanes 1 speed 50\n"
            "road d m lanes 2 speed 50 one-way\nroad d k lanes 2 speed 50 one-way\n"
            "demand in n 200\ndemand in s 200\ndemand in e 500\ndemand in m 250\ndemand in k 250\n"
            "demand s n 150\ndemand n s 150\n"));
  w.run(3000);
  std::printf("    %d of %d arrived, %d took another turn\n", w.traffic.counts().arrived,
              w.traffic.counts().due, w.missedTurns);
  CHECK(w.traffic.counts().arrived > 1300);
  CHECK(w.missedTurns < 30);
}

void bridgesPassOverRoads() {
  const std::string roads =
      "node w -400 0\nnode e 400 0\nnode n 0 -400\nnode s 0 400\nroad w e lanes 1 speed 50\n";
  Watched w(parse(roads + "road n s lanes 1 speed 50 bridge\ndemand w e 600\ndemand n s 600\n"));
  w.run(1200);
  for (const Trip& trip : w.traffic.trips())
    if (trip.arrived >= 0) CHECK(trip.arrived - trip.due < 85);
  CHECK(w.traffic.counts().arrived > 360);
}

void buildingBridgesAndTunnels() {
  Scenario s = parse(kCross +
                     "node f 200 300\nnode g 200 390\nroad f g lanes 1 speed 50\n"
                     "block 40 100 120 160\nwater -300 60 -40 60 -40 160 -300 160\n");
  Editor editor(s);
  const RoadKind bridge{1, Flow::kTwoWay, Height::kBridge}, tunnel{1, Flow::kTwoWay, Height::kTunnel};
  // Over the water.
  CHECK(editor.planRoad({-200, 0}, {-200, 260}, 1, 5).problem.find("bridge") != std::string::npos);
  const auto over = editor.planRoad({{-200, 0}, {-200, 260}}, bridge, 5);
  CHECK(over.problem.empty() && over.cost == 260 * 3000);
  CHECK(editor.planRoad({{-200, 100}, {-200, 260}}, bridge, 5).problem.find("land") != std::string::npos);
  // Under the houses.
  CHECK(editor.planRoad({{200, 130}, {0, 130}}, bridge, 5).problem == "a building is in the way");
  const auto under = editor.planRoad({{200, 130}, {0, 130}}, tunnel, 5);
  CHECK(under.problem.empty() && under.cost == 200 * 5000);
  CHECK(editor.planRoad({{0, 130}, {60, 130}}, tunnel, 5).problem == "a building is in the way");
  CHECK(editor.planRoad({{0, 130}, {30, 130}}, tunnel, 5).problem.find("ramps") != std::string::npos);
  // Over the crossing without joining it, and a road below it later.
  make(editor, editor.planRoad({{-200, -200}, {200, -200}}, bridge, 5));
  CHECK(editor.network().roads.size() == s.network.roads.size() + 1);
  make(editor, editor.planRoad({100, -300}, {100, 0}, 1, 5));
  CHECK(editor.network().roads.size() == s.network.roads.size() + 3);
  // Not over another bridge, and not through its ramp.
  CHECK(editor.planRoad({{50, -300}, {50, -100}}, bridge, 5).problem == "too close to another road");
  CHECK(editor.planRoad({{50, -300}, {50, -100}}, tunnel, 5).problem.empty());
  CHECK(editor.planRoad({190, -300}, {190, -100}, 1, 1).problem == "too close to another road");
}

void changingDirections() {
  Editor editor(parse(kCross + "node x 200 200\n"));
  make(editor, editor.planRoad({200, 0}, {0, 200}, 1, 5));
  const int road = static_cast<int>(editor.network().roads.size()) - 1;
  const double before = editor.cost();
  // Two lanes one way take the place of one each way, and a new road costs the same.
  make(editor, editor.planLanes(road, 2, Flow::kForward));
  CHECK(editor.cost() == before);
  CHECK(editor.network().roads[road].halfWidth() == 7 / 2.0);
  CHECK(editor.planLanes(0, 2, Flow::kForward).problem.empty() == false);  // Leads off the map.
  make(editor, editor.planRoad({{-200, 0}, {0, 200}}, oneWay(1), 5));
  CHECK(editor.undo() && editor.undo() && editor.undo() && !editor.undo());
  CHECK(editor.cost() == 0);
  // An original street costs a little to turn.
  Editor inner(
      parse("node a -400 0\nnode b -100 0\nnode c 100 0\nnode d 400 0\nroad a b lanes 1 speed 50\n"
            "road b c lanes 1 speed 50\nroad c d lanes 1 speed 50\ndemand a d 100\n"));
  make(inner, inner.planLanes(1, 2, Flow::kForward));
  CHECK(inner.cost() == 20000);
}

// One change widens all of a street, but not the roads that turn off it.
void wholeStreets() {
  Editor editor(parse(
      "node a -400 0\nnode b -100 0\nnode c 100 20\nnode d 400 0\nnode e -100 300\nroad a b lanes 1 speed "
      "50\n"
      "road c b lanes 1 speed 50\nroad c d lanes 2 speed 50\nroad b e lanes 1 speed 50\ndemand a d 100\n"));
  CHECK(editor.street(1).size() == 3);
  CHECK(editor.street(3).size() == 1);
  const double both = editor.planLanes(0, 2).cost + editor.planLanes(1, 2).cost;
  make(editor, editor.planStreet(1, 2));
  CHECK(std::abs(editor.cost() - both) < 1);
  for (int road = 0; road < 4; road++) CHECK(editor.network().roads[road].lanes == (road < 3 ? 2 : 1));
  CHECK(editor.undo() && editor.cost() == 0 && !editor.canUndo());
  // One way all along, whichever way its roads were drawn. Those that lead off the map stay, and widths are
  // kept.
  Editor inner(
      parse("node a -400 0\nnode b -100 0\nnode c 100 0\nnode d 300 0\nnode e 500 0\nnode f 800 0\nroad a b "
            "lanes 1 speed 50\n"
            "road c b lanes 1 speed 50\nroad c d lanes 2 speed 50\nroad e d lanes 1 speed 50\nroad e f lanes "
            "1 speed 50\n"
            "demand a f 100\n"));
  make(inner, inner.planStreet(2, 4, Flow::kForward));
  const auto& roads = inner.network().roads;
  CHECK(roads[0].flow == Flow::kTwoWay && roads[4].flow == Flow::kTwoWay);
  CHECK(roads[1].flow == Flow::kBackward && roads[2].flow == Flow::kForward &&
        roads[3].flow == Flow::kBackward);
  CHECK(roads[1].lanes == 2 && roads[2].lanes == 4 && roads[3].lanes == 2);
  CHECK(inner.street(1).size() == 3);
  make(inner, inner.planStreet(1, 2, Flow::kForward));
  CHECK(roads[1].flow == Flow::kForward && roads[2].flow == Flow::kBackward &&
        roads[3].flow == Flow::kForward);
  make(inner, inner.planStreet(3, 1, Flow::kTwoWay));
  CHECK(inner.cost() == 0 && inner.street(0).size() == 5);
}

// Compares with the capacity formula of the Highway Capacity Manual (2010) for one lane: 1130 e^(-0.001 q).
void roundaboutCapacity() {
  // e^(-0.001 q) for q = 0, 300, 600.
  const double around[] = {0, 300, 600}, share[] = {1, 0.741, 0.549};
  for (int i = 0; i < 3; i++) {
    Scenario s = parse(
        "node w -400 0\nnode e 400 0\nnode n 0 -400\nnode s 0 400\nnode c 0 0\n"
        "road w c lanes 1 speed 50\nroad e c lanes 1 speed 50\nroad n c lanes 1 speed 50\nroad s c lanes 1 "
        "speed 50\ndemand s n 1500\ndemand w e " +
        std::to_string(static_cast<int>(around[i])) + "\n");
    Editor editor(s);
    make(editor, editor.planControl(4, Control::kRoundabout));
    s.network = editor.network();
    Watched w(s);
    w.run(300);
    const int link = 6;  // From the south.
    const size_t before = w.entries[link].size();
    w.run(1800);
    checkBetween("cars an hour into " + std::to_string(static_cast<int>(around[i])) + " going round",
                 static_cast<double>(w.entries[link].size() - before) * 2, 1130 * share[i] * 0.8,
                 1130 * share[i] * 1.2);
  }
}

void roundaboutsKeepMoving() {
  // Far more than it can take, mostly left turns, which go three quarters round.
  Scenario s = parse(
      "node w -400 0\nnode e 400 0\nnode n 0 -400\nnode s 0 400\nnode c 0 0\nroad w c lanes 1 speed 50\n"
      "road e c lanes 1 speed 50\nroad n c lanes 1 speed 50\nroad s c lanes 1 speed 50\n"
      "demand w n 700\ndemand n e 700\ndemand e s 700\ndemand s w 700\ndemand w e 200\ndemand n s 200\n");
  Editor editor(s);
  make(editor, editor.planControl(4, Control::kRoundabout));
  CHECK(editor.cost() == 120000);
  CHECK(editor.network().roads.size() == 8 && editor.junction(6).control == Control::kRoundabout);
  CHECK(editor.planDemolition(5).problem.find("roundabout") != std::string::npos);
  s.network = editor.network();
  CHECK(s.missingRoutes().empty());
  Watched w(s);
  w.run(3600);
  std::printf("    %d cars an hour, %d cars went round again\n", w.traffic.counts().arrived, w.missedTurns);
  CHECK(!w.traffic.gridlocked() && w.traffic.counts().arrived > 900);
  // A new road through the middle joins the roundabout, and taking it away brings the junction back.
  make(editor, editor.planRoad({3, 3}, {250, 250}, 1, 10));
  CHECK(editor.network().roads.size() == 10);
  make(editor, editor.planControl(4, Control::kGiveWay));
  CHECK(editor.network().roads.size() == 5 && editor.network().roadCount(4) == 5);
}

void signsAtJunctions() {
  Scenario s = parse(kCross);
  Editor editor(s);
  make(editor, editor.planControl(4, Control::kSignal, {1, 0}));
  CHECK(editor.cost() == 10000);
  const Network& n = editor.network();
  for (const Stage& stage : n.junctions[4].stages)
    if (!stage.leftOnly) CHECK(stage.green == (n.links[stage.first].from < 2 ? 45 : 20));
  make(editor, editor.planControl(4, Control::kSignal, {}, true));
  CHECK(editor.network().junctions[4].stages.size() == 2);
  CHECK(std::none_of(editor.network().turns.begin(), editor.network().turns.end(),
                     [](const Turn& t) { return t.left; }));
  s.network = editor.network();
  CHECK(s.missingRoutes().empty());
  s.demand.push_back({0, 2, 50});  // To the left, and there is no other way.
  CHECK(s.missingRoutes().size() == 1);
}

void savedDesigns() {
  const Scenario s = parse(kCross + "node x 390 390\n");
  Editor editor(s);
  make(editor, editor.planRoad({{-200, 0}, {-160, 120}, {0, 200}}, {1, Flow::kTwoWay, Height::kBridge}, 5));
  make(editor, editor.planRoad({{200, 0}, {0, 200}}, oneWay(2), 5));
  make(editor, editor.planControl(4, Control::kRoundabout));
  make(editor, editor.planLanes(0, 2));
  const std::string text = editor.save();
  Editor again(s);
  CHECK(again.restore(text));
  CHECK(again.save() == text && again.cost() == editor.cost() && again.canUndo());
  const auto one = rushHourTest(s, editor.network()), two = rushHourTest(s, again.network());
  CHECK(one.congestion == two.congestion && one.trips == two.trips);
  CHECK(again.undo() && again.cost() == 0);
  // Damaged text changes nothing.
  for (size_t cut = 0; cut < text.size(); cut += 7) again.restore(text.substr(0, cut));
  CHECK(!again.restore("") && !again.restore("roads-9 1 1 1") && !again.restore(text.substr(0, 200)));
  // Damaged numbers.
  auto field = [&](int skip) {
    size_t at = 0;
    for (int i = 0; i < skip; i++) at = text.find(' ', at) + 1;
    return at;
  };
  const size_t strokes = field(3), end = text.find(' ', strokes);
  CHECK(!again.restore(text.substr(0, strokes) + "-5000" + text.substr(end)));
  // The lonely node x as a roundabout.
  std::string lonely = Editor(s).save();
  const size_t x = lonely.find("390 390 0");
  CHECK(x != std::string::npos);
  CHECK(!again.restore(lonely.replace(x, 9, "390 390 2")));
  // The same nodes, but the level has changed since.
  for (const auto& [was, now] :
       {std::pair<std::string, std::string>{"road e c lanes 1 speed", "road e c lanes 2 speed"},
        {"road e c lanes 1 speed 50", "road e c lanes 1 speed 60"},
        {"c 0 0 signal", "c 0 0"},
        {"demand", "block 300 300 320 320\ndemand"}}) {
    std::string changed = kCross + "node x 390 390\n";
    changed.replace(changed.find(was), was.size(), now);
    CHECK(!Editor(parse(changed)).restore(text));
  }
}

// Right angles are the hard ones, because rounding puts them on either side of a quarter turn.
void roundaboutsAtAllAngles() {
  for (int i = 1; i < 3000; i++) {
    const double x = i % 61, y = 1 + i % 53, size = 300 / std::sqrt(x * x + y * y);
    std::string text;
    int n = 0;
    for (const Vec2 out : {Vec2{x, y}, Vec2{-y, x}, Vec2{y, -x}, Vec2{-x, -y}}) {
      if (n == 3 && i % 2) break;
      const double far = size * (1 + 0.13 * n);  // So that opposite roads are not exact mirror images.
      const std::string name = std::to_string(n++);
      text += "node n" + name + " " + std::to_string(out.x * far) + " " + std::to_string(out.y * far) + "\n";
    }
    text += "node c 0 0\n";
    for (int k = 0; k < n; k++) text += "road n" + std::to_string(k) + " c lanes 1 speed 50\n";
    CHECK(Editor(parse(text)).planControl(n, Control::kRoundabout).problem.empty());
  }
}

// A roundabout pushes the end of a bridge outwards, so its ramp must not come down on a road that it passed
// over.
void rampsAtRoundabouts() {
  for (const int below : {40, 70}) {
    std::string text = kCross;
    text.insert(text.find("demand"), "node p -150 " + std::to_string(below) + "\nnode q 150 " +
                                         std::to_string(below) + "\nroad p q lanes 1 speed 50\n");
    const std::string south = "road s c lanes 1 speed 50";
    text.replace(text.find(south), south.size(), south + " bridge");
    Editor editor(parse(text));
    CHECK(editor.planControl(4, Control::kGiveWay).problem.empty());
    CHECK(editor.planControl(4, Control::kRoundabout).problem.empty() == (below == 70));
  }
}

// Forbidding left turns while cars are turning left.
void noLeftInTraffic() {
  const Scenario s = parse(kCross + "demand w n 150\ndemand n e 150\ndemand e s 150\ndemand s w 150\n");
  Editor editor(s);
  Watched w(s);
  w.run(100);
  int turning = 0;
  for (int i = 0; i < 40; i++) {
    const Control control = i % 2 ? Control::kSignal : Control::kGiveWay;
    make(editor, editor.planControl(4, control));
    w.changeRoads(editor.network());
    w.run(120 + i);  // Everybody who wants to turn left has gone home at the last change.
    for (const Vehicle& v : w.traffic.vehicles())
      if (v.trip >= 0 && v.lane < 0 && v.turn >= 0) turning += editor.network().turns[v.turn].left;
    make(editor, editor.planControl(4, control, {}, true));
    w.changeRoads(editor.network());
    w.run(5);
  }
  checkBetween("cars turning left", turning, 5, 1000);
}

// The same while a car is still leaving the junction before.
void noLeftBehindJunction() {
  const Scenario s = parse(
      "node w -400 0\nnode n1 0 -400\nnode s1 0 400\nnode n2 40 -400\nnode s2 40 400\nnode e 540 0\n"
      "node a 0 0\nnode b 40 0\nnode m 40 -200\nnode f 240 0\nroad w a lanes 1 speed 50\n"
      "road n1 a lanes 1 speed 50\nroad s1 a lanes 1 speed 50\nroad a b lanes 1 speed 50\n"
      "road m b lanes 1 speed 50\nroad n2 m lanes 1 speed 50\nroad s2 b lanes 1 speed 50\n"
      "road b f lanes 1 speed 50\nroad f e lanes 1 speed 50\nroad f m lanes 1 speed 50\n"
      "demand w n2 300\ndemand e s1 100\ndemand n1 e 100\ndemand s2 w 100\n");
  Editor editor(s);
  Watched w(s);
  auto between = [&] {  // Leaves a and is cleared to turn left at b.
    for (const Vehicle& v : w.traffic.vehicles())
      if (v.trip >= 0 && v.lane >= 0 && v.leaving >= 0 && v.turn >= 0 &&
          editor.network().turns[v.turn].left && editor.network().turns[v.turn].node == 7)
        return true;
    return false;
  };
  int caught = 0;
  for (int i = 0; i < 20; i++) {
    w.run(100);
    for (int step = 0; step < 300 && !between(); step++) w.run(1);
    caught += between();
    make(editor, editor.planControl(7, Control::kGiveWay, {}, true));
    w.changeRoads(editor.network());
    w.run(40);
    CHECK(editor.undo());
    w.changeRoads(editor.network());
  }
  checkBetween("cars between the junctions", caught, 5, 20);
}

// A chain of stubs must not turn a side road into the main road.
void stubsHaveNoPriority() {
  const Scenario s = parse(
      "node w -400 0\nnode e 400 0\nnode s 0 300\nnode c 0 0\nroad w c lanes 1 speed 50\n"
      "road c e lanes 1 speed 50\nroad s c lanes 1 speed 50\ndemand w e 100\n");
  Editor editor(s);
  make(editor, editor.planRoad({{0, 0}, {0, -40}}, {2}, 5));
  make(editor, editor.planRoad({{0, -40}, {0, -80}}, {2}, 5));
  for (const Turn& turn : editor.network().turns)
    if (turn.node == 3 && editor.network().links[turn.fromLink].from == 0 &&
        editor.network().links[turn.toLink].to == 1)
      CHECK(turn.rank == 1);
}

Scenario laneTurnScenario() {
  std::string text = kCross;
  text.replace(text.find("road w c lanes 1"), std::string("road w c lanes 1").size(), "road w c lanes 2");
  text.replace(text.find("road s c"), std::string("road s c").size(), "road c s");
  return parse(text);
}

void assignLaneTurns() {
  Scenario s = laneTurnScenario();
  Editor editor(s);
  const Network& network = editor.network();
  const int kerb = network.links[0].firstLane;
  CHECK(network.turnOptions(0) == (kTurnLeft | kTurnStraight | kTurnRight));
  CHECK(network.laneTurnMask(kerb) == (kTurnStraight | kTurnRight));
  CHECK(network.laneTurnMask(kerb + 1) == (kTurnLeft | kTurnStraight));
  CHECK(!editor.planLaneTurns(-1, 1, {kTurnRight}).problem.empty());
  CHECK(!editor.planLaneTurns(0, 0, {kTurnRight, kTurnStraight}).problem.empty());
  CHECK(!editor.planLaneTurns(0, 1, {kTurnRight}).problem.empty());
  CHECK(!editor.planLaneTurns(0, 1, {kTurnRight, 0}).problem.empty());
  CHECK(!editor.planLaneTurns(0, 1, {kTurnRight, 8}).problem.empty());

  Watched traffic(s);
  traffic.run(300);
  make(editor, editor.planLaneTurns(0, 1, {kTurnLeft | kTurnStraight, kTurnRight}));
  CHECK(network.laneTurnMask(kerb) == (kTurnLeft | kTurnStraight));
  CHECK(network.laneTurnMask(kerb + 1) == kTurnRight);
  CHECK(network.turnOptions(0) == (kTurnLeft | kTurnStraight | kTurnRight));
  traffic.changeRoads(network);
  traffic.run(60);
  CHECK(editor.undo());
  CHECK(network.laneTurnMask(kerb) == (kTurnStraight | kTurnRight));
  CHECK(editor.redo());
  CHECK(network.laneTurnMask(kerb + 1) == kTurnRight);

  make(editor, editor.planLaneTurns(3, 0, {kTurnStraight}));
  CHECK(network.laneTurnMask(network.links[7].firstLane) == kTurnStraight);
  s.network = network;
  CHECK(!s.missingRoutes().empty());

  make(editor, editor.planControl(4, Control::kSignal, {}, true));
  CHECK(network.turnOptions(0) == (kTurnStraight | kTurnRight));
  CHECK(network.roads[0].turnMasks[1] == (std::vector<int>{kTurnStraight, kTurnRight}));
  CHECK(!editor.planLaneTurns(0, 1, {kTurnLeft, kTurnRight}).problem.empty());
  CHECK(editor.undo());
  make(editor, editor.planLaneTurns(0, 1, {kTurnLeft, kTurnRight}));
  make(editor, editor.planControl(4, Control::kSignal, {}, true));
  CHECK(network.roads[0].turnMasks[1].empty());
  CHECK(network.laneTurnMask(kerb) == (kTurnStraight | kTurnRight));
  make(editor, editor.planControl(4, Control::kRoundabout));
  CHECK(network.roads[3].turnMasks[0].empty());
  CHECK(!editor.planLaneTurns(3, 0, {kTurnStraight}).problem.empty());
  CHECK(editor.undo());
  CHECK(network.roads[3].turnMasks[0] == std::vector<int>{kTurnStraight});
}

void saveAndSplitTurnLanes() {
  const Scenario s = laneTurnScenario();
  Editor editor(s), loaded(s);
  const std::string legacy = editor.save();
  CHECK(legacy.find("roads-2 ") == 0 && loaded.restore(legacy) && loaded.save() == legacy);
  const std::vector<int> masks{kTurnStraight | kTurnRight, kTurnLeft};
  make(editor, editor.planLaneTurns(0, 1, masks));
  const std::string saved = editor.save();
  CHECK(saved.find("roads-3 ") == 0 && loaded.restore(saved) && loaded.save() == saved);
  CHECK(loaded.network().roads[0].turnMasks[1] == masks);
  CHECK(!loaded.restore(saved.substr(0, saved.size() - 3)) && loaded.save() == saved);
  make(loaded, loaded.planLaneTurns(0, 1, {}));
  CHECK(loaded.save() == legacy);

  make(editor, editor.planRoad({-220, 0}, {-220, -150}, 1, 2));
  const Network& network = editor.network();
  const int far = 0, near = 1, branch = 5;
  CHECK(network.roads.size() == 6 && network.roads[far].b == network.roads[near].a &&
        network.roads[near].a == network.roads[branch].a && network.roads[near].b == 4);
  CHECK(network.roads[near].turnMasks[1] == masks);
  CHECK(network.roads[far].turnMasks[1].empty() && network.roads[near].turnMasks[0].empty());
  const std::string split = editor.save();
  CHECK(loaded.restore(split) && loaded.save() == split);
  make(editor, editor.planLanes(near, 2, Flow::kForward));
  CHECK(network.roads[near].turnMasks[1].empty());
  CHECK(editor.undo());
  make(editor, editor.planStreet(near, 1));
  CHECK(network.roads[near].turnMasks[1].empty());
  CHECK(editor.undo());
  make(editor, editor.planDemolition(branch));
  CHECK(network.roads[0].turnMasks[1] == masks);
}

// Everything at once, with cars on the roads.
void randomKindsInTraffic() {
  uint64_t state = 5;
  auto random = [&](double most) {
    state = state * 6364136223846793005ULL + 1442695040888963407ULL;
    return static_cast<double>(state >> 33) / 2147483648.0 * most;
  };
  int made = 0;
  for (int round = 0; round < 12; round++) {
    const Scenario s = parse(
        kCross +
        "demand w n 90\ndemand n e 90\nwater 150 -300 250 -300 250 -120 150 -120\nblock -200 80 -100 160\n");
    Editor editor(s);
    Watched w(s);
    w.run(200);
    for (int i = 0; i < 40; i++) {
      const double what = random(1);
      const Network& n = editor.network();
      const int road = static_cast<int>(random(static_cast<double>(n.roads.size()))),
                node = static_cast<int>(random(static_cast<double>(n.nodes.size())));
      auto place = [&] { return Vec2{random(700) - 350, random(700) - 350}; };
      Editor::Plan plan;
      if (what < 0.4)
        plan =
            editor.planRoad({place(), place(), place()},
                            {1 + static_cast<int>(random(2)), static_cast<Flow>(static_cast<int>(random(3))),
                             static_cast<Height>(static_cast<int>(random(3)) - 1)},
                            20);
      else if (what < 0.5)
        plan = editor.planDemolition(road);
      else if (what < 0.7)
        plan = editor.planLanes(road, 1 + static_cast<int>(random(2)),
                                static_cast<Flow>(static_cast<int>(random(3))));
      else if (what < 0.9)
        plan = editor.planControl(node, static_cast<Control>(static_cast<int>(random(3))),
                                  random(1) < 0.5 ? Vec2{} : Vec2{1, 0}, random(1) < 0.3);
      if (what < 0.9 ? !editor.commit(plan) : !editor.undo()) continue;
      made++;
      const std::string text = editor.save();
      Editor again(s);
      check(!editor.canUndo() || (again.restore(text) && again.save() == text), "a design cannot be saved");
      w.changeRoads(editor.network());
      w.run(random(40));
    }
  }
  std::printf("    %d changes\n", made);
  CHECK(made > 150);
}

}  // namespace

std::vector<Test> kindsTests() {
  return {{"one-way roads", oneWayRoadsCarryTheirLanes},
          {"wide one-way streets", wideOneWayStreets},
          {"bridges pass over roads", bridgesPassOverRoads},
          {"building bridges and tunnels", buildingBridgesAndTunnels},
          {"changing directions", changingDirections},
          {"whole streets", wholeStreets},
          {"roundabout capacity", roundaboutCapacity},
          {"roundabouts keep moving", roundaboutsKeepMoving},
          {"signs at junctions", signsAtJunctions},
          {"saved designs", savedDesigns},
          {"roundabouts at all angles", roundaboutsAtAllAngles},
          {"ramps at roundabouts", rampsAtRoundabouts},
          {"no left turns in traffic", noLeftInTraffic},
          {"no left turns at the second of two close junctions", noLeftBehindJunction},
          {"stubs have no priority", stubsHaveNoPriority},
          {"assign lane turns", assignLaneTurns},
          {"save and split turn lanes", saveAndSplitTurnLanes},
          {"random kinds of roads in traffic", randomKindsInTraffic}};
}
