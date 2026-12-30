#include "editing.hpp"

#include <algorithm>
#include <cmath>
#include <utility>

namespace traffic {
namespace {

constexpr double kShortestRoad = 20;
constexpr double kJunctionPull = 30;  // A place on a road this close to its junction means the junction.
constexpr double kRoadGap = 1;        // Between the kerbs of roads that do not meet.
constexpr int kMostJunctions = 40;    // On one new road.
constexpr double kStraight =
    0.04;  // A stroke that bends less than this share of its length is meant straight.
constexpr double kStraightEnd = 20;        // Metres without a bend at a junction, so that any junction fits.
constexpr double kPiece = 6;               // Length of the straight pieces that make up a curve.
constexpr double kTightestBend = 18;       // Radius in metres.
constexpr double kSideAcceleration = 2.0;  // Comfortable in a bend, m/s². As in junctions.

Vec2 closest(Vec2 a, Vec2 b, Vec2 p) {
  const Vec2 d = b - a;
  const double length = dot(d, d);
  return length > 0 ? a + d * std::max(0.0, std::min(1.0, dot(p - a, d) / length)) : a;
}

// How far along a to b it crosses c to d, from 0 to 1, or a negative number.
double crossing(Vec2 a, Vec2 b, Vec2 c, Vec2 d) {
  const double area = cross(b - a, d - c);
  // Pieces of one straight line are parallel but for rounding.
  if (std::abs(area) <= 1e-9 * norm(b - a) * norm(d - c)) return -1;
  const double t = cross(c - a, d - c) / area, u = cross(c - a, b - a) / area;
  return t >= 0 && t <= 1 && u >= 0 && u <= 1 ? t : -1;
}

double distance(Vec2 a, Vec2 b, Vec2 c, Vec2 d) {
  if (crossing(a, b, c, d) >= 0) return 0;
  return std::min({norm(closest(c, d, a) - a), norm(closest(c, d, b) - b), norm(closest(a, b, c) - c),
                   norm(closest(a, b, d) - d)});
}

// Whether two roads overlap anywhere but at a junction they share.
bool tooClose(const Network& network, int first, int second) {
  const Road &r = network.roads[first], &s = network.roads[second];
  const auto a = centreLine(network, first), b = centreLine(network, second);
  const double needed = (r.lanes + s.lanes) * kLaneWidth + kRoadGap;
  auto endsAt = [](const Road& road, size_t piece, size_t count, int node) {
    return (piece == 1 && road.a == node) || (piece == count - 1 && road.b == node);
  };
  for (size_t i = 1; i < a.size(); i++) {
    for (size_t j = 1; j < b.size(); j++) {
      const bool meet = (endsAt(r, i, a.size(), r.a) && endsAt(s, j, b.size(), r.a)) ||
                        (endsAt(r, i, a.size(), r.b) && endsAt(s, j, b.size(), r.b));
      if (!meet && distance(a[i - 1], a[i], b[j - 1], b[j]) < needed) return true;
    }
  }
  return false;
}

bool touches(const Network& network, int road, const Block& block) {
  const auto line = centreLine(network, road);
  const double needed = network.roads[road].lanes * kLaneWidth + kRoadGap;
  const Vec2 corners[] = {
      {block.x1, block.y1}, {block.x2, block.y1}, {block.x2, block.y2}, {block.x1, block.y2}};
  for (size_t i = 1; i < line.size(); i++) {
    const Vec2 p = line[i];
    if (p.x > block.x1 && p.x < block.x2 && p.y > block.y1 && p.y < block.y2) return true;
    for (int c = 0; c < 4; c++)
      if (distance(line[i - 1], line[i], corners[c], corners[(c + 1) % 4]) < needed) return true;
  }
  return false;
}

// The cubic curve from `from` to `to` that comes closest to a stroke, in pieces of about kPiece.
std::vector<Vec2> smoothCurve(const std::vector<Vec2>& stroke, Vec2 from, Vec2 to) {
  constexpr int kSamples = 32;
  Path drawn;
  drawn.points = stroke;
  const Vec2 moveStart = from - stroke.front(), moveEnd = to - stroke.back();
  // Least squares for the two inner control points.
  double aa = 0, ab = 0, bb = 0;
  Vec2 pa, pb;
  for (int i = 0; i <= kSamples; i++) {
    const double u = static_cast<double>(i) / kSamples, w = 1 - u;
    const double a = 3 * w * w * u, b = 3 * w * u * u;
    const Vec2 rest = drawn.at(u) + moveStart * w + moveEnd * u - from * (w * w * w) - to * (u * u * u);
    aa += a * a, ab += a * b, bb += b * b;
    pa = pa + rest * a, pb = pb + rest * b;
  }
  const double area = aa * bb - ab * ab;
  const Vec2 c1 = (pa * bb - pb * ab) * (1 / area), c2 = (pb * aa - pa * ab) * (1 / area);
  Path curve;
  for (int i = 0; i <= kSamples * 4; i++) {
    const double u = i / (kSamples * 4.0), w = 1 - u;
    curve.points.push_back(from * (w * w * w) + c1 * (3 * w * w * u) + c2 * (3 * w * u * u) +
                           to * (u * u * u));
  }
  const double length = measure(curve.points);
  const Vec2 across = rightOf(unit(to - from));
  double bend = 0;
  for (Vec2 p : curve.points) bend = std::max(bend, std::abs(dot(p - from, across)));
  if (bend < kStraight * length) return {from, to};
  const int pieces = std::max(2, static_cast<int>(length / kPiece));
  std::vector<Vec2> line = {from};
  for (int i = 1; i < pieces; i++) line.push_back(curve.at(static_cast<double>(i) / pieces));
  line.push_back(to);
  return line;
}

// The radius of the tightest bend, or a negative number for a straight line.
double tightestBend(const std::vector<Vec2>& line) {
  double tightest = -1;
  for (size_t i = 2; i < line.size(); i++) {
    const Vec2 a = line[i - 2], b = line[i - 1], c = line[i];
    const double area = std::abs(cross(b - a, c - b));
    if (area < 1e-6) continue;
    const double radius = norm(b - a) * norm(c - b) * norm(c - a) / (2 * area);
    if (tightest < 0 || radius < tightest) tightest = radius;
  }
  return tightest;
}

// Whether a road comes back to itself.
bool meetsItself(const std::vector<Vec2>& line, int lanes) {
  const double needed = 2 * lanes * kLaneWidth + kRoadGap;
  for (size_t i = 1; i < line.size(); i++) {
    double between = 0;
    for (size_t j = i + 1; j < line.size(); j++) {
      if (between > 3 * needed && distance(line[i - 1], line[i], line[j - 1], line[j]) < needed) return true;
      between += norm(line[j] - line[j - 1]);
    }
  }
  return false;
}

std::vector<int> countRoads(const Network& network) {
  std::vector<int> count(network.nodes.size(), 0);
  for (const Road& road : network.roads) count[road.a]++, count[road.b]++;
  return count;
}

// Network::build() starts with the name of the road or junction, which means nothing to a player.
std::string withoutName(const std::string& problem) {
  const size_t colon = problem.find(": ");
  return colon == std::string::npos ? problem : problem.substr(colon + 2);
}

}  // namespace

std::vector<Vec2> centreLine(const Network& network, int road) {
  const Road& r = network.roads[road];
  std::vector<Vec2> line = {network.nodes[r.a].position};
  line.insert(line.end(), r.via.begin(), r.via.end());
  line.push_back(network.nodes[r.b].position);
  return line;
}

Editor::Editor(const Scenario& original)
    : original_(original.network), blocks_(original.blocks), gates_(original.network.nodes.size(), false) {
  for (const Demand& d : original.demand) gates_[d.from] = gates_[d.to] = true;
  for (const Route& r : original.required) gates_[r.from] = gates_[r.to] = true;
  design_.network = original_;
  for (size_t r = 0; r < original_.roads.size(); r++) design_.origin.push_back(static_cast<int>(r));
}

// ---------------------------------------------------------------- Places

Editor::Spot Editor::spotAt(const Network& network, Vec2 at, double reach) const {
  Spot best;
  best.position = at;
  double nearest = reach;
  const std::vector<int> count = countRoads(network);
  for (size_t n = 0; n < network.nodes.size(); n++) {
    const double away = norm(network.nodes[n].position - at);
    if (away > nearest || count[n] == 0 || isGate(static_cast<int>(n))) continue;
    nearest = away;
    best = {network.nodes[n].position, static_cast<int>(n), -1};
  }
  if (best.node >= 0) return best;
  for (size_t r = 0; r < network.roads.size(); r++) {
    const auto line = centreLine(network, static_cast<int>(r));
    for (size_t i = 1; i < line.size(); i++) {
      const Vec2 p = closest(line[i - 1], line[i], at);
      if (norm(p - at) > nearest) continue;
      nearest = norm(p - at);
      best = {p, -1, static_cast<int>(r)};
    }
  }
  if (best.road < 0) return best;
  // Nothing can join a road right at the edge of the map, so the place moves inwards.
  Path road;
  road.points = centreLine(network, best.road);
  road.length = measure(road.points);
  const double inwards = kJunctionPull / road.length;
  if (isGate(network.roads[best.road].a) && norm(road.points[0] - best.position) < kJunctionPull)
    best.position = road.at(inwards);
  else if (isGate(network.roads[best.road].b) && norm(road.points.back() - best.position) < kJunctionPull)
    best.position = road.at(1 - inwards);
  double pull = kJunctionPull;
  const Vec2 place = best.position;
  for (int n : {network.roads[best.road].a, network.roads[best.road].b}) {
    const double away = norm(network.nodes[n].position - place);
    if (away >= pull || isGate(n)) continue;
    pull = away;
    best = {network.nodes[n].position, n, -1};
  }
  return best;
}

Vec2 Editor::snap(Vec2 at, double reach) const { return spotAt(design_.network, at, reach).position; }

// The junction at a place, made there if necessary by splitting the road.
int Editor::nodeAt(Design& design, const Spot& spot) const {
  if (spot.node >= 0) return spot.node;
  Network& network = design.network;
  const int node = static_cast<int>(network.nodes.size());
  Node added;
  added.name = "new" + std::to_string(node);
  added.position = spot.position;
  if (spot.road >= 0) {
    // The road may have been split since the place was found.
    size_t road = 0, piece = 1;
    double nearest = -1;
    for (size_t r = 0; r < network.roads.size(); r++) {
      const auto line = centreLine(network, static_cast<int>(r));
      for (size_t i = 1; i < line.size(); i++) {
        const double away = norm(closest(line[i - 1], line[i], spot.position) - spot.position);
        if (nearest >= 0 && away >= nearest) continue;
        nearest = away;
        road = r;
        piece = i;
      }
    }
    Road first = network.roads[road], second = first;
    const auto via = first.via.begin() + static_cast<std::ptrdiff_t>(piece - 1);
    second.via.assign(via, first.via.end());
    first.via.erase(via, first.via.end());
    // Points closer than a metre to the new junction would make a road that cannot be built. In a curve,
    // those that hardly matter go too, because a junction needs a straight piece of road.
    auto near = [&](Vec2 p, Vec2 next) {
      const double away = norm(p - spot.position);
      return away < 1 || (away < kStraightEnd && norm(closest(spot.position, next, p) - p) < 1.5);
    };
    while (!first.via.empty() &&
           near(first.via.back(),
                first.via.size() > 1 ? first.via[first.via.size() - 2] : network.nodes[first.a].position))
      first.via.pop_back();
    while (!second.via.empty() &&
           near(second.via.front(), second.via.size() > 1 ? second.via[1] : network.nodes[second.b].position))
      second.via.erase(second.via.begin());
    first.b = second.a = node;
    network.roads[road] = first;
    // Next to each other, so that the order of roads at the other junctions stays the same.
    network.roads.insert(network.roads.begin() + static_cast<std::ptrdiff_t>(road + 1), second);
    design.origin.insert(design.origin.begin() + static_cast<std::ptrdiff_t>(road + 1), design.origin[road]);
  }
  network.nodes.push_back(added);
  return node;
}

// ---------------------------------------------------------------- Commands

Editor::Plan Editor::planRoad(const std::vector<Vec2>& stroke, int lanes, double reach) const {
  const Network& network = design_.network;
  const Spot start = spotAt(network, stroke.front(), reach), end = spotAt(network, stroke.back(), reach);
  Plan plan;
  plan.cost = cost();
  plan.line = plan.joins = {start.position, end.position};
  if (norm(end.position - start.position) < kShortestRoad) {
    plan.problem = "too short";
    return plan;
  }
  struct Stop {
    Spot spot;
    bool bend = false;  // Only a point of the curve.
  };
  std::vector<Stop> way;
  for (Vec2 p : smoothCurve(stroke, start.position, end.position)) way.push_back({{p, -1, -1}, true});
  way.front() = {start};
  way.back() = {end};
  // Makes the road straight on both sides of a stop. Returns where the stop is then.
  auto straighten = [&](size_t at) {
    const Vec2 here = way[at].spot.position;
    auto near = [&](size_t i) { return way[i].bend && norm(way[i].spot.position - here) < kStraightEnd; };
    while (at + 1 < way.size() && near(at + 1)) way.erase(way.begin() + static_cast<std::ptrdiff_t>(at + 1));
    while (at > 0 && near(at - 1)) way.erase(way.begin() + static_cast<std::ptrdiff_t>(--at));
    return at;
  };
  straighten(0);
  straighten(way.size() - 1);

  // Between two known places, the first road crossed on the way adds a place, until nothing is crossed.
  int junctions = 2;
  for (size_t leg = 1; leg < way.size();) {
    const Vec2 a = way[leg - 1].spot.position, b = way[leg].spot.position;
    Spot next;
    double first = 2;
    for (size_t r = 0; r < network.roads.size(); r++) {
      const auto line = centreLine(network, static_cast<int>(r));
      for (size_t i = 1; i < line.size(); i++) {
        const double t = crossing(a, b, line[i - 1], line[i]);
        if (t < 0 || t >= first) continue;
        const Spot place = spotAt(network, a + (b - a) * t, 0.01);
        if ((!way[leg - 1].bend && norm(place.position - a) < 1) ||
            (!way[leg].bend && norm(place.position - b) < 1))
          continue;
        first = t;
        next = place;
      }
    }
    if (first > 1) {
      leg++;
      continue;
    }
    // A crossing that means the junction before or after it: the road goes straight there.
    size_t before = leg - 1, after = leg;
    while (way[before].bend) before--;
    while (way[after].bend) after++;
    const bool back = norm(way[before].spot.position - next.position) < 1;
    if (back || norm(way[after].spot.position - next.position) < 1) {
      way.erase(way.begin() + static_cast<std::ptrdiff_t>(back ? before + 1 : leg),
                way.begin() + static_cast<std::ptrdiff_t>(back ? leg : after));
      leg = back ? before + 1 : leg;
      continue;
    }
    way.insert(way.begin() + static_cast<std::ptrdiff_t>(leg), {next});
    leg = std::max<size_t>(straighten(leg), 1);
    if (++junctions > kMostJunctions) {
      plan.problem = "crosses too many roads";
      return plan;
    }
  }
  plan.line.clear();
  plan.joins.clear();
  for (const Stop& stop : way) {
    plan.line.push_back(stop.spot.position);
    if (!stop.bend) plan.joins.push_back(stop.spot.position);
  }
  // Only what is left of the curve: a junction may be sharper than any bend.
  double speed = kNewRoadSpeed;
  for (size_t from = 0, i = 1; i < way.size(); i++) {
    if (way[i].bend) continue;
    const double radius = tightestBend({plan.line.begin() + static_cast<std::ptrdiff_t>(from),
                                        plan.line.begin() + static_cast<std::ptrdiff_t>(i + 1)});
    from = i;
    if (radius < 0) continue;
    if (radius < kTightestBend) {
      plan.problem = "the bend is too tight";
      return plan;
    }
    const double step = 5 / 3.6;  // Speed limits are round numbers.
    speed = std::min(speed, std::floor(std::sqrt(kSideAcceleration * radius) / step) * step);
  }
  plan.speed = speed;
  if (meetsItself(plan.line, lanes)) {
    plan.problem = "the road runs into itself";
    return plan;
  }

  Design design = design_;
  design.strokes++;
  std::vector<int> nodes, added;
  for (const Stop& stop : way) nodes.push_back(stop.bend ? -1 : nodeAt(design, stop.spot));
  Road road;
  road.a = nodes[0];
  road.lanes = lanes;
  road.speed = speed;
  for (size_t i = 1; i < way.size(); i++) {
    if (way[i].bend) {
      road.via.push_back(way[i].spot.position);
      continue;
    }
    road.b = nodes[i];
    added.push_back(static_cast<int>(design.network.roads.size()));
    design.network.roads.push_back(road);
    design.origin.push_back(-design.strokes);
    road.a = nodes[i];
    road.via.clear();
  }
  Plan done = finished(std::move(design), added);
  done.line = std::move(plan.line);
  done.joins = std::move(plan.joins);
  done.speed = speed;
  return done;
}

Editor::Plan Editor::planDemolition(int road) const {
  Design design = design_;
  const Road& gone = design.network.roads[road];
  if (isGate(gone.a) || isGate(gone.b)) {
    Plan plan;
    plan.cost = cost();
    plan.problem = "this road leads off the map and has to stay";
    return plan;
  }
  design.network.roads.erase(design.network.roads.begin() + road);
  design.origin.erase(design.origin.begin() + road);
  return finished(std::move(design), {});
}

Editor::Plan Editor::planLanes(int road, int lanes) const {
  Design design = design_;
  design.network.roads[road].lanes = lanes;
  return finished(std::move(design), {road});
}

Editor::Plan Editor::planControl(int node, Control control) const {
  if (design_.network.roadCount(node) < 3) {
    Plan plan;
    plan.cost = cost();
    plan.problem = "only a junction of three or more roads can have traffic lights";
    return plan;
  }
  Design design = design_;
  design.network.nodes[node].control = control;
  return finished(std::move(design), {});
}

// Checks a changed design. `changed`: roads that are new or wider.
Editor::Plan Editor::finished(Design design, const std::vector<int>& changed) const {
  Plan plan;
  plan.cost = cost();
  const int count = static_cast<int>(design.network.roads.size());
  for (int r : changed) {
    for (const Block& block : blocks_) {
      if (!touches(design.network, r, block)) continue;
      plan.problem = "a building is in the way";
      return plan;
    }
    for (int other = 0; other < count; other++) {
      if (other == r || !tooClose(design.network, r, other)) continue;
      plan.problem = "too close to another road";
      return plan;
    }
  }
  tidy(design);
  plan.problem = withoutName(design.network.build());
  if (!plan.problem.empty()) return plan;
  plan.cost = costOf(design);
  plan.design = std::move(design);
  return plan;
}

// Removes what a change left over: signals where nothing crosses any more, junctions that only join two
// pieces of what was one road, and new nodes without a road.
void Editor::tidy(Design& design) const {
  Network& network = design.network;
  const std::vector<int> before = countRoads(design_.network);
  std::vector<int> count = countRoads(network);
  const size_t originals = original_.nodes.size();
  for (size_t n = 0; n < network.nodes.size(); n++)
    if (count[n] < 3 && (n >= before.size() || count[n] != before[n]))
      network.nodes[n].control = Control::kGiveWay;

  for (int n = static_cast<int>(originals); n < static_cast<int>(network.nodes.size()); n++) {
    if (count[n] != 2) continue;
    int in = -1, out = -1;
    for (int r = 0; r < static_cast<int>(network.roads.size()); r++) {
      if (network.roads[r].b == n) in = r;
      if (network.roads[r].a == n) out = r;
    }
    if (in < 0 || out < 0 || in == out || design.origin[in] != design.origin[out] ||
        network.roads[in].lanes != network.roads[out].lanes)
      continue;
    const auto lineIn = centreLine(network, in), after = centreLine(network, out);
    const Vec2 here = network.nodes[n].position;
    Road& road = network.roads[in];
    // A point in the middle of a straight piece goes.
    if (norm(closest(lineIn[lineIn.size() - 2], after[1], here) - here) > 0.001) road.via.push_back(here);
    road.via.insert(road.via.end(), network.roads[out].via.begin(), network.roads[out].via.end());
    road.b = network.roads[out].b;
    network.roads.erase(network.roads.begin() + out);
    design.origin.erase(design.origin.begin() + out);
    count[n] = 0;
  }

  for (int n = static_cast<int>(network.nodes.size()) - 1; n >= static_cast<int>(originals); n--) {
    if (count[n] > 0) continue;
    network.nodes.erase(network.nodes.begin() + n);
    for (Road& road : network.roads) {
      if (road.a > n) road.a--;
      if (road.b > n) road.b--;
    }
  }
}

double Editor::costOf(const Design& design) const {
  double cost = 0;
  std::vector<double> gone;
  for (size_t r = 0; r < original_.roads.size(); r++)
    gone.push_back(measure(centreLine(original_, static_cast<int>(r))));
  for (size_t r = 0; r < design.network.roads.size(); r++) {
    const double length = measure(centreLine(design.network, static_cast<int>(r)));
    const int lanes = design.network.roads[r].lanes;
    if (design.origin[r] < 0) {
      cost += length * (kRoadCost + (lanes - 1) * kSecondLaneCost);
      continue;
    }
    const int more = lanes - original_.roads[design.origin[r]].lanes;
    cost += length * (more > 0 ? more * kWidenCost : -more * kNarrowCost);
    gone[design.origin[r]] -= length;
  }
  for (double length : gone) cost += length * kDemolishCost;
  for (size_t n = 0; n < design.network.nodes.size(); n++) {
    const bool had = n < original_.nodes.size() && original_.nodes[n].control == Control::kSignal;
    if (design.network.nodes[n].control == Control::kSignal && !had) cost += kSignalCost;
  }
  return std::floor(cost / 1000 + 0.5) * 1000;
}

// ---------------------------------------------------------------- History

bool Editor::commit(const Plan& plan) {
  if (!plan.problem.empty() || plan.design.origin.empty()) return false;
  redone_.clear();
  redone_.push_back(plan.design);
  const bool made = swap(redone_, undone_);
  redone_.clear();
  return made;
}

bool Editor::swap(std::vector<Design>& from, std::vector<Design>& to) {
  if (from.empty()) return false;
  Design current = std::move(design_);
  // Everything else is derived, and large.
  Network plain;
  plain.nodes = std::move(current.network.nodes);
  plain.roads = std::move(current.network.roads);
  current.network = std::move(plain);
  to.push_back(std::move(current));
  design_ = std::move(from.back());
  from.pop_back();
  design_.network.build();
  return true;
}

}  // namespace traffic
