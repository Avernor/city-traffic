#include "editing.hpp"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <locale>
#include <sstream>
#include <utility>

namespace traffic {
namespace {

constexpr double kShortestRoad = 20;
constexpr double kRamp = 20;             // Of a bridge or a tunnel, at each end.
constexpr double kShortestSpan = 60;     // Of a bridge or a tunnel, with its ramps.
constexpr double kJunctionPull = 30;     // A place on a road this close to its junction means the junction.
constexpr double kRoadGap = 1;           // Between the kerbs of roads that do not meet.
constexpr int kMostJunctions = 40;       // On one new road.
const char* const kSavedAs = "roads-2";  // First word of a saved design: the version of its format.
const char* const kSavedWithTurnMasks = "roads-3";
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

// A straight piece of a road, and the levels it takes up. Ramps take up the ground and the level above or
// below it.
struct Piece {
  Vec2 from, to;
  bool ground = true, raised = false, sunk = false;
  int node = -1, otherNode = -1;  // Junctions it touches.
  bool meets(const Piece& other) const {
    return (ground && other.ground) || (raised && other.raised) || (sunk && other.sunk);
  }
};

std::vector<Piece> piecesOf(const Network& network, int road) {
  const Road& r = network.roads[road];
  const auto line = centreLine(network, road);
  const double length = measure(line);
  std::vector<Piece> pieces;
  double at = 0;
  for (size_t i = 1; i < line.size(); i++) {
    const double end = at + norm(line[i] - line[i - 1]);
    std::vector<double> cuts = {at};
    if (r.height != Height::kGround)
      for (double cut : {kRamp, length - kRamp})
        if (cut > cuts.back() + 0.01 && cut < end - 0.01) cuts.push_back(cut);
    cuts.push_back(end);
    for (size_t c = 1; c < cuts.size(); c++) {
      auto place = [&](double x) { return line[i - 1] + (line[i] - line[i - 1]) * ((x - at) / (end - at)); };
      Piece piece;
      piece.from = place(cuts[c - 1]);
      piece.to = place(cuts[c]);
      const double middle = (cuts[c - 1] + cuts[c]) / 2;
      piece.ground = r.height == Height::kGround || middle < kRamp || middle > length - kRamp;
      piece.raised = r.height == Height::kBridge;
      piece.sunk = r.height == Height::kTunnel;
      pieces.push_back(piece);
    }
    at = end;
  }
  pieces.front().node = r.a;
  pieces.back().otherNode = r.b;
  return pieces;
}

// Whether two roads overlap anywhere but at a junction they share.
bool tooClose(const Network& network, int first, int second) {
  const double needed = network.roads[first].halfWidth() + network.roads[second].halfWidth() + kRoadGap;
  const auto a = piecesOf(network, first), b = piecesOf(network, second);
  for (const Piece& p : a) {
    for (const Piece& q : b) {
      if (!p.meets(q)) continue;
      const bool share = (p.node >= 0 && (p.node == q.node || p.node == q.otherNode)) ||
                         (p.otherNode >= 0 && (p.otherNode == q.node || p.otherNode == q.otherNode));
      if (!share && distance(p.from, p.to, q.from, q.to) < needed) return true;
    }
  }
  return false;
}

bool inside(const std::vector<Vec2>& outline, Vec2 p) {
  bool in = false;
  for (size_t i = 0, j = outline.size() - 1; i < outline.size(); j = i++) {
    const Vec2 a = outline[i], b = outline[j];
    if ((a.y > p.y) != (b.y > p.y) && p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) in = !in;
  }
  return in;
}

bool touches(const Piece& piece, const std::vector<Vec2>& outline, double needed) {
  if (inside(outline, piece.to)) return true;
  for (size_t i = 0, j = outline.size() - 1; i < outline.size(); j = i++)
    if (distance(piece.from, piece.to, outline[i], outline[j]) < needed) return true;
  return false;
}

bool touches(const Piece& piece, const Block& b, double needed) {
  if (std::max(piece.from.x, piece.to.x) + needed < b.x1 ||
      std::min(piece.from.x, piece.to.x) - needed > b.x2 ||
      std::max(piece.from.y, piece.to.y) + needed < b.y1 ||
      std::min(piece.from.y, piece.to.y) - needed > b.y2)
    return false;
  return touches(piece, {{b.x1, b.y1}, {b.x2, b.y1}, {b.x2, b.y2}, {b.x1, b.y2}}, needed);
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
bool meetsItself(const std::vector<Vec2>& line, double width) {
  const double needed = width + kRoadGap;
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

Editor::Editor(const Scenario& original)
    : original_(original.network),
      blocks_(original.blocks),
      waters_(original.waters),
      gates_(original.network.nodes.size(), false) {
  for (const Demand& d : original.demand) gates_[d.from] = gates_[d.to] = true;
  for (const Route& r : original.required) gates_[r.from] = gates_[r.to] = true;
  design_.network = original_;
  for (size_t r = 0; r < original_.roads.size(); r++) design_.origin.push_back(static_cast<int>(r));
  built_ = original_;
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
    if (network.roads[r].height != Height::kGround) continue;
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
      if (network.roads[r].height != Height::kGround) continue;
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
    first.turnMasks[1].clear();
    second.turnMasks[0].clear();
    network.roads[road] = first;
    // Next to each other, so that the order of roads at the other junctions stays the same.
    network.roads.insert(network.roads.begin() + static_cast<std::ptrdiff_t>(road + 1), second);
    design.origin.insert(design.origin.begin() + static_cast<std::ptrdiff_t>(road + 1), design.origin[road]);
  }
  network.nodes.push_back(added);
  return node;
}

// ---------------------------------------------------------------- Commands

Editor::Plan Editor::planRoad(const std::vector<Vec2>& stroke, RoadKind kind, double reach,
                              bool straight) const {
  const Network& network = design_.network;
  const Spot start = spotAt(network, stroke.front(), reach), end = spotAt(network, stroke.back(), reach);
  Plan plan;
  plan.cost = cost();
  plan.line = plan.joins = {start.position, end.position};
  const bool raised = kind.height != Height::kGround;
  if (norm(end.position - start.position) < (raised ? kShortestSpan : kShortestRoad)) {
    plan.problem = raised ? "too short for its ramps" : "too short";
    return plan;
  }
  struct Stop {
    Spot spot;
    bool bend = false;  // Only a point of the curve.
  };
  std::vector<Stop> way;
  way.push_back({start});
  if (!straight) {
    const auto curve = smoothCurve(stroke, start.position, end.position);
    for (size_t i = 1; i + 1 < curve.size(); ++i) way.push_back({{curve[i], -1, -1}, true});
  }
  way.push_back({end});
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
    for (size_t r = 0; r < network.roads.size() && !raised; r++) {
      if (network.roads[r].height != Height::kGround) continue;
      const auto line = centreLine(network, static_cast<int>(r));
      for (size_t i = 1; i < line.size(); i++) {
        const double t = crossing(a, b, line[i - 1], line[i]);
        if (t < 0 || t >= first) continue;
        const Vec2 crossed = a + (b - a) * t;
        Spot place = spotAt(network, crossed, 0.01);
        if (straight && norm(place.position - crossed) > 1e-6) place = {crossed, -1, static_cast<int>(r)};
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
  auto cosine = [&](const Spot& spot, Vec2 direction) {
    double best = -1;
    if (norm(direction) == 0) return best;
    direction = unit(direction);
    if (spot.node >= 0) {
      for (size_t r = 0; r < network.roads.size(); ++r) {
        const auto& road = network.roads[r];
        if (road.a != spot.node && road.b != spot.node) continue;
        const auto line = centreLine(network, static_cast<int>(r));
        const auto travel = road.a == spot.node ? line[1] - line[0] : line.back() - line[line.size() - 2];
        best = std::max(best, std::abs(dot(direction, unit(travel))));
      }
    } else if (spot.road >= 0) {
      const auto line = centreLine(network, spot.road);
      double nearest = 1e9;
      for (size_t i = 1; i < line.size(); ++i) {
        const double away = norm(closest(line[i - 1], line[i], spot.position) - spot.position);
        if (away >= nearest) continue;
        nearest = away;
        best = std::abs(dot(direction, unit(line[i] - line[i - 1])));
      }
    }
    return best;
  };
  for (size_t i = 0; i < way.size(); ++i) {
    const Stop& stop = way[i];
    plan.line.push_back(stop.spot.position);
    if (stop.bend) continue;
    plan.joins.push_back(stop.spot.position);
    const double from = i > 0 ? cosine(stop.spot, way[i - 1].spot.position - stop.spot.position) : -1;
    const double to =
        i + 1 < way.size() ? cosine(stop.spot, way[i + 1].spot.position - stop.spot.position) : -1;
    plan.joinCosines.push_back(std::max(from, to));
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
  Road road;
  road.lanes = kind.lanes;
  road.flow = kind.flow;
  road.height = kind.height;
  road.speed = speed;
  if (meetsItself(plan.line, 2 * road.halfWidth())) {
    plan.problem = "the road runs into itself";
    return plan;
  }

  Design design = design_;
  design.strokes++;
  std::vector<int> nodes, added;
  for (const Stop& stop : way) nodes.push_back(stop.bend ? -1 : nodeAt(design, stop.spot));
  road.a = nodes[0];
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
  done.joinCosines = std::move(plan.joinCosines);
  done.speed = speed;
  return done;
}

int Editor::planned(int node) const {
  if (node < static_cast<int>(design_.network.nodes.size())) return node;
  for (const Road& road : built_.roads)
    if (road.ring >= 0 && (road.a == node || road.b == node)) return road.ring;
  return 0;
}

Editor::Plan Editor::refused(const char* problem) const {
  Plan plan;
  plan.cost = cost();
  plan.problem = problem;
  return plan;
}

Editor::Plan Editor::planDemolition(int road) const {
  if (isRing(road)) return refused("this is part of a roundabout, so change the junction instead");
  Design design = design_;
  const Road& gone = design.network.roads[road];
  if (isGate(gone.a) || isGate(gone.b)) return refused("this road leads off the map and has to stay");
  design.network.roads.erase(design.network.roads.begin() + road);
  design.origin.erase(design.origin.begin() + road);
  return finished(std::move(design), {});
}

Editor::Plan Editor::planLanes(int road, int lanes, Flow flow) const {
  if (isRing(road)) return refused("a roundabout has one lane");
  Design design = design_;
  Road& changed = design.network.roads[road];
  if (flow != changed.flow && (isGate(changed.a) || isGate(changed.b)))
    return refused("this road leads off the map, so its direction has to stay");
  const bool wider = (flow == Flow::kTwoWay ? 2 * lanes : lanes) > changed.allLanes();
  if (lanes != changed.lanes || flow != changed.flow)
    for (auto& masks : changed.turnMasks) masks.clear();
  changed.lanes = lanes;
  changed.flow = flow;
  return finished(std::move(design), wider ? std::vector<int>{road} : std::vector<int>{});
}

Editor::Plan Editor::planLaneTurns(int road, int end, const std::vector<int>& masks) const {
  if (road < 0 || isRing(road) || end < 0 || end > 1) return refused("this road end cannot be edited");
  const Road& original = design_.network.roads[road];
  if (masks == original.turnMasks[end]) return refused("nothing to change");
  const int node = end == 0 ? original.a : original.b;
  if (design_.network.nodes[node].control == Control::kRoundabout || built_.roadCount(node) < 3)
    return refused("lane turns need a junction of three or more roads outside a roundabout");
  const int in = road * 2 + 1 - end;
  const int lanes = built_.links[in].lanes;
  if (lanes == 0) return refused("no traffic goes towards that end");
  if (!masks.empty()) {
    if (masks.size() != static_cast<size_t>(lanes)) return refused("choose turns for every incoming lane");
    const int options = built_.turnOptions(in);
    if (std::any_of(masks.begin(), masks.end(), [&](int mask) { return !mask || (mask & options) != mask; }))
      return refused("choose at least one available turn for each lane");
  }
  Design design = design_;
  design.network.roads[road].turnMasks[end] = masks;
  return finished(std::move(design), {});
}

static Flow turned(Flow flow) {
  return flow == Flow::kForward ? Flow::kBackward : flow == Flow::kBackward ? Flow::kForward : flow;
}

std::vector<Editor::StreetRoad> Editor::street(int road) const {
  const Network& network = design_.network;
  std::vector<StreetRoad> out{{road, true}};
  if (isRing(road)) return out;
  // Which way a road leaves a junction.
  auto leaves = [&](int r, int node) {
    const Road& it = network.roads[r];
    const Vec2 from = network.nodes[node].position;
    const Vec2 to = it.via.empty() ? network.nodes[it.a == node ? it.b : it.a].position
                    : it.a == node ? it.via.front()
                                   : it.via.back();
    return (to - from) * (1 / norm(to - from));
  };
  // Whether the traffic of one road goes on in the other. They meet at the node.
  auto goesOn = [&](const Road& one, const Road& other, int node) {
    return other.flow == ((one.a == node) != (other.a == node) ? one.flow : turned(one.flow));
  };
  // The straightest way on from a road, at most 50 degrees from straight, or -1.
  auto onward = [&](int from, int node) {
    int best = -1;
    double turn = -0.64;
    for (int r = 0; r < static_cast<int>(network.roads.size()); r++) {
      const Road& it = network.roads[r];
      if (r == from || (it.a != node && it.b != node) || !goesOn(network.roads[from], it, node)) continue;
      const double t = dot(leaves(r, node), leaves(from, node));
      if (t < turn) turn = t, best = r;
    }
    return best;
  };
  for (int end : {network.roads[road].b, network.roads[road].a}) {
    bool along = true;
    for (int at = end, last = road;;) {
      const int next = onward(last, at);
      const bool known =
          std::any_of(out.begin(), out.end(), [&](const StreetRoad& p) { return p.road == next; });
      // Not from a side road into a street that goes straight on.
      if (next < 0 || known || onward(next, at) != last) break;
      const Road& it = network.roads[next];
      along = along == ((network.roads[last].a == at) != (it.a == at));
      out.push_back({next, along});
      at = it.a == at ? it.b : it.a;
      last = next;
    }
  }
  return out;
}

Editor::Plan Editor::planStreet(int road, int lanes, Flow flow) const {
  if (isRing(road)) return refused("a roundabout has one lane");
  Design design = design_;
  const Flow before = design.network.roads[road].flow;
  std::vector<int> wider;
  for (const StreetRoad& piece : street(road)) {
    Road& changed = design.network.roads[piece.road];
    const int width = changed.allLanes();
    const Flow oldFlow = changed.flow;
    if (flow == before) {
      changed.lanes = lanes;
    } else if (!isGate(changed.a) && !isGate(changed.b)) {
      changed.flow = piece.along ? flow : turned(flow);
      changed.lanes = flow == Flow::kTwoWay ? std::max(width / 2, 1) : width;
    }
    if (changed.flow != oldFlow || changed.allLanes() != width)
      for (auto& masks : changed.turnMasks) masks.clear();
    if (changed.allLanes() > width) wider.push_back(piece.road);
  }
  return finished(std::move(design), wider);
}

Editor::Plan Editor::planControl(int node, Control control, Vec2 favoured, bool noLeft) const {
  node = planned(node);
  if (countRoads(design_.network)[node] < 3)
    return refused("only a junction of three or more roads can change");
  Design design = design_;
  Node& changed = design.network.nodes[node];
  changed.control = control;
  changed.favoured = control == Control::kRoundabout ? Vec2{} : favoured;
  changed.noLeft = noLeft && control != Control::kRoundabout;
  return finished(std::move(design), {});
}

// What stands where a road should go, or an empty string.
std::string Editor::blocked(const Network& network, int road, std::vector<Vec2>& by) const {
  const double needed = network.roads[road].halfWidth() + kRoadGap;
  const auto pieces = piecesOf(network, road);
  for (const Piece& piece : pieces) {
    if (piece.sunk && !piece.ground) continue;
    for (const Block& b : blocks_)
      if (!b.forSale && touches(piece, b, needed)) {
        by = {{b.x1, b.y1}, {b.x2, b.y1}, {b.x2, b.y2}, {b.x1, b.y2}};
        return "a building is in the way";
      }
  }
  for (const auto& water : waters_) {
    if (network.roads[road].height != Height::kGround) {
      if (inside(water, pieces.front().from) || inside(water, pieces.back().to))
        return "it has to start and end on land";
      continue;
    }
    for (const Piece& piece : pieces)
      if (touches(piece, water, needed)) {
        by = water;
        return "water is in the way, so a bridge is needed";
      }
  }
  return "";
}

// Checks a changed design. `changed`: roads that are new or wider.
Editor::Plan Editor::finished(Design design, const std::vector<int>& changed) const {
  Plan plan;
  plan.cost = cost();
  auto check = [&](const Network& network, const std::vector<int>& roads) {
    const int count = static_cast<int>(network.roads.size());
    for (int r : roads) {
      plan.problem = blocked(network, r, plan.obstacle);
      if (!plan.problem.empty()) return false;
      for (int other = 0; other < count; other++) {
        if (other == r || !tooClose(network, r, other)) continue;
        plan.problem = "too close to another road";
        return false;
      }
    }
    return true;
  };
  if (!check(design.network, changed)) return plan;
  tidy(design);
  Network built = design.network;
  plan.problem = withoutName(withRoundabouts(built));
  if (!plan.problem.empty()) return plan;
  std::vector<int> rings;
  for (size_t r = design.network.roads.size(); r < built.roads.size(); r++)
    rings.push_back(static_cast<int>(r));
  // A bridge or tunnel that now ends at a ring comes down further out.
  for (size_t r = 0; r < design.network.roads.size(); r++) {
    const Road &road = built.roads[r], &drawn = design.network.roads[r];
    if (road.height != Height::kGround && (road.a != drawn.a || road.b != drawn.b))
      rings.push_back(static_cast<int>(r));
  }
  if (!check(built, rings)) return plan;
  plan.problem = withoutName(built.build());
  if (!plan.problem.empty()) return plan;
  for (size_t r = 0; r < design.network.roads.size(); r++) {
    for (int end : {0, 1}) {
      auto& masks = design.network.roads[r].turnMasks[end];
      if (!masks.empty()) masks = built.roads[r].turnMasks[end];
    }
  }
  plan.bought = boughtFor(design, built);
  plan.cost = costOf(design, plan.bought.size());
  plan.design = std::move(design);
  plan.built = std::move(built);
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
    if (count[n] < 3 && (n >= before.size() || count[n] != before[n])) {
      network.nodes[n].control = Control::kGiveWay;
      network.nodes[n].favoured = {};
      network.nodes[n].noLeft = false;
    }

  for (int n = static_cast<int>(originals); n < static_cast<int>(network.nodes.size()); n++) {
    if (count[n] != 2) continue;
    int in = -1, out = -1;
    for (int r = 0; r < static_cast<int>(network.roads.size()); r++) {
      if (network.roads[r].b == n) in = r;
      if (network.roads[r].a == n) out = r;
    }
    if (in < 0 || out < 0 || in == out || design.origin[in] != design.origin[out] ||
        network.roads[in].lanes != network.roads[out].lanes ||
        network.roads[in].flow != network.roads[out].flow ||
        network.roads[in].height != network.roads[out].height || network.roads[in].a == network.roads[out].b)
      continue;
    const auto lineIn = centreLine(network, in), after = centreLine(network, out);
    const Vec2 here = network.nodes[n].position;
    Road& road = network.roads[in];
    // A point in the middle of a straight piece goes.
    if (norm(closest(lineIn[lineIn.size() - 2], after[1], here) - here) > 0.001) road.via.push_back(here);
    road.via.insert(road.via.end(), network.roads[out].via.begin(), network.roads[out].via.end());
    road.b = network.roads[out].b;
    road.turnMasks[1] = std::move(network.roads[out].turnMasks[1]);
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

// The houses in the way of all roads that are new or wider than they were.
std::vector<int> Editor::boughtFor(const Design& design, const Network& built) const {
  std::vector<int> out;
  if (std::none_of(blocks_.begin(), blocks_.end(), [](const Block& b) { return b.forSale; })) return out;
  std::vector<bool> gone(blocks_.size(), false);
  for (size_t r = 0; r < built.roads.size(); r++) {
    const int origin = r < design.origin.size() ? design.origin[r] : -1;
    if (origin >= 0 && built.roads[r].allLanes() <= original_.roads[origin].allLanes()) continue;
    const double needed = built.roads[r].halfWidth() + kRoadGap;
    for (const Piece& piece : piecesOf(built, static_cast<int>(r))) {
      if (piece.sunk && !piece.ground) continue;
      for (size_t b = 0; b < blocks_.size(); b++)
        if (blocks_[b].forSale && !gone[b] && touches(piece, blocks_[b], needed)) gone[b] = true;
    }
  }
  for (size_t b = 0; b < gone.size(); b++)
    if (gone[b]) out.push_back(static_cast<int>(b));
  return out;
}

double Editor::costOf(const Design& design, size_t houses) const {
  double cost = kHouseCost * static_cast<double>(houses);
  std::vector<double> gone;
  for (size_t r = 0; r < original_.roads.size(); r++)
    gone.push_back(measure(centreLine(original_, static_cast<int>(r))));
  for (size_t r = 0; r < design.network.roads.size(); r++) {
    const Road& road = design.network.roads[r];
    const double length = measure(centreLine(design.network, static_cast<int>(r)));
    const double factor = road.height == Height::kBridge   ? kBridgeFactor
                          : road.height == Height::kTunnel ? kTunnelFactor
                                                           : 1;
    if (design.origin[r] < 0) {
      cost += length * factor * (kRoadCost + road.allLanes() * kLaneCost);
      continue;
    }
    const Road& before = original_.roads[design.origin[r]];
    const int more = road.allLanes() - before.allLanes();
    cost += length * (more > 0 ? more * kWidenCost * factor : -more * kNarrowCost);
    if (road.flow != before.flow) cost += length * kDirectionCost;
    gone[design.origin[r]] -= length;
  }
  for (double length : gone) cost += length * kDemolishCost;
  const Node plain;
  for (size_t n = 0; n < design.network.nodes.size(); n++) {
    const Node& node = design.network.nodes[n];
    const Node& before = n < original_.nodes.size() ? original_.nodes[n] : plain;
    if (node.control != before.control)
      cost += node.control == Control::kSignal       ? kSignalCost
              : node.control == Control::kRoundabout ? kRoundaboutCost
                                                     : 0;
    if (norm(node.favoured) > 0 && norm(node.favoured - before.favoured) > 0) cost += kSignsCost;
    if (node.noLeft && !before.noLeft) cost += kSignsCost;
  }
  return std::floor(cost / 1000 + 0.5) * 1000;
}

// ---------------------------------------------------------------- History

bool Editor::commit(const Plan& plan) {
  if (!plan.problem.empty() || plan.design.origin.empty()) return false;
  redone_.clear();
  undone_.push_back(std::exchange(design_, plan.design));
  built_ = plan.built;
  return true;
}

bool Editor::swap(std::vector<Design>& from, std::vector<Design>& to) {
  if (from.empty()) return false;
  to.push_back(std::exchange(design_, std::move(from.back())));
  from.pop_back();
  built_ = design_.network;
  withRoundabouts(built_);
  built_.build();
  return true;
}

// ---------------------------------------------------------------- Saving

// Tells whether a saved design belongs to this scenario as it is now.
uint64_t Editor::fingerprint() const {
  uint64_t sum = 14695981039346656037ull;
  auto add = [&](double value) {
    sum = (sum ^ static_cast<uint64_t>(static_cast<int64_t>(value * 100))) * 1099511628211ull;
  };
  auto point = [&](Vec2 p) {
    add(p.x);
    add(p.y);
  };
  for (const Node& node : original_.nodes) add(static_cast<int>(node.control));
  for (const Road& road : original_.roads) {
    for (int value : {road.a, road.b, road.lanes, static_cast<int>(road.flow), static_cast<int>(road.height)})
      add(value);
    add(road.speed);
    for (Vec2 p : road.via) point(p);
  }
  for (const Block& b : blocks_) {
    point({b.x1, b.y1});
    point({b.x2, b.y2});
    add(b.forSale);
  }
  for (const auto& water : waters_)
    for (Vec2 p : water) point(p);
  return sum;
}

std::string Editor::save() const {
  std::ostringstream out;
  out.imbue(std::locale::classic());
  out.precision(17);
  const Network& network = design_.network;
  const bool withMasks = std::any_of(network.roads.begin(), network.roads.end(), [](const Road& road) {
    return !road.turnMasks[0].empty() || !road.turnMasks[1].empty();
  });
  out << (withMasks ? kSavedWithTurnMasks : kSavedAs) << ' ' << network.nodes.size() << ' '
      << network.roads.size() << ' ' << design_.strokes << ' ' << fingerprint() << '\n';
  for (const Node& n : network.nodes)
    out << n.position.x << ' ' << n.position.y << ' ' << static_cast<int>(n.control) << ' ' << n.favoured.x
        << ' ' << n.favoured.y << ' ' << n.noLeft << '\n';
  for (size_t r = 0; r < network.roads.size(); r++) {
    const Road& road = network.roads[r];
    out << road.a << ' ' << road.b << ' ' << road.lanes << ' ' << road.speed << ' '
        << static_cast<int>(road.flow) << ' ' << static_cast<int>(road.height) << ' ' << design_.origin[r]
        << ' ' << road.via.size();
    for (Vec2 p : road.via) out << ' ' << p.x << ' ' << p.y;
    if (withMasks) {
      for (const auto& masks : road.turnMasks) {
        out << ' ' << masks.size();
        for (int mask : masks) out << ' ' << mask;
      }
    }
    out << '\n';
  }
  return out.str();
}

bool Editor::restore(const std::string& text) {
  std::istringstream in(text);
  in.imbue(std::locale::classic());
  std::string mark;
  size_t nodes = 0, roads = 0;
  Plan plan;
  Design& design = plan.design;
  uint64_t scenario = 0;
  in >> mark >> nodes >> roads >> design.strokes >> scenario;
  const bool withMasks = mark == kSavedWithTurnMasks;
  if (!in || (mark != kSavedAs && !withMasks) || nodes < original_.nodes.size() || nodes > 5000 ||
      roads < 1 || roads > 5000 || design.strokes < 0 || design.strokes > 1000000 ||
      scenario != fingerprint())
    return false;
  auto point = [&](Vec2& p) { in >> p.x >> p.y; };
  for (size_t n = 0; n < nodes; n++) {
    Node node;
    int control = 0;
    point(node.position);
    in >> control;
    point(node.favoured);
    in >> node.noLeft;
    if (!in || control < 0 || control > 2) return false;
    node.control = static_cast<Control>(control);
    node.name = "new" + std::to_string(n);
    if (n < original_.nodes.size()) {
      if (norm(node.position - original_.nodes[n].position) > 0) return false;
      node.name = original_.nodes[n].name;
      node.open = original_.nodes[n].open;
    }
    design.network.nodes.push_back(node);
  }
  for (size_t r = 0; r < roads; r++) {
    Road road;
    int flow = 0, height = 0, origin = 0;
    size_t points = 0;
    in >> road.a >> road.b >> road.lanes >> road.speed >> flow >> height >> origin >> points;
    auto isNode = [&](int n) { return n >= 0 && n < static_cast<int>(nodes); };
    if (!in || !isNode(road.a) || !isNode(road.b) || road.lanes < 1 || road.lanes > kMostLanes ||
        !(road.speed > 1 && road.speed < 30) || flow < 0 || flow > 2 || height < -1 || height > 1 ||
        origin >= static_cast<int>(original_.roads.size()) || points > 5000)
      return false;
    road.flow = static_cast<Flow>(flow);
    road.height = static_cast<Height>(height);
    road.via.resize(points);
    for (Vec2& p : road.via) point(p);
    if (withMasks) {
      for (auto& masks : road.turnMasks) {
        size_t count = 0;
        in >> count;
        if (!in || (count != 0 && count != static_cast<size_t>(road.lanes))) return false;
        masks.resize(count);
        for (int& mask : masks) {
          in >> mask;
          if (!in || mask < 1 || mask > (kTurnLeft | kTurnStraight | kTurnRight)) return false;
        }
      }
    }
    design.network.roads.push_back(road);
    design.origin.push_back(origin);
  }
  if (!in) return false;
  if (withMasks) {
    in >> std::ws;
    if (!in.eof()) return false;
  }
  // The roads off the map cannot change much, so they show whether it is the same scenario.
  const std::vector<int> count = countRoads(design.network), before = countRoads(original_);
  for (size_t n = 0; n < gates_.size(); n++)
    if (gates_[n] && count[n] != before[n]) return false;
  plan.built = design.network;
  if (!withRoundabouts(plan.built).empty() || !plan.built.build().empty()) return false;
  if (withMasks) {
    for (size_t r = 0; r < roads; r++)
      for (int end : {0, 1})
        if (design.network.roads[r].turnMasks[end] != plan.built.roads[r].turnMasks[end]) return false;
  }
  return commit(plan);
}

}  // namespace traffic
