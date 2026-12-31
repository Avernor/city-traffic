#include "network.hpp"

#include <algorithm>
#include <cmath>
#include <tuple>
#include <utility>

namespace traffic {
namespace {

constexpr double kMinLinkLength = 10;
constexpr double kMaxRoadLength = 20000;
constexpr double kSharpestAngleCos = 0.94;  // About 20 degrees.
constexpr double kConflictDistance = 2.4;   // Car width with a margin.
constexpr double kSideAcceleration = 2.0;   // Comfortable in a bend, m/s².
constexpr int kMaxRoadsAtNode = 8;
constexpr double kGreen = 30, kLeftGreen = 6;        // Seconds.
constexpr double kLongGreen = 45, kShortGreen = 20;  // Where one direction is favoured.

bool isStraight(Vec2 in, Vec2 out) { return dot(in, out) > 0 && std::abs(cross(in, out)) < dot(in, out); }

int movement(Vec2 in, Vec2 out) {
  if (isStraight(in, out)) return kTurnStraight;
  return cross(in, out) < 0 ? kTurnLeft : kTurnRight;
}

// Orders directions from sharp right to sharp left without trigonometry: 0 to 4.
double turnOrder(Vec2 in, Vec2 out) { return cross(in, out) > 0 ? 1 + dot(in, out) : 3 - dot(in, out); }

}  // namespace

Vec2 Path::at(double fraction) const {
  double left = std::max(0.0, std::min(1.0, fraction)) * measure(points);
  for (size_t i = 1; i < points.size(); i++) {
    const double piece = norm(points[i] - points[i - 1]);
    if (left <= piece && piece > 0) return points[i - 1] + (points[i] - points[i - 1]) * (left / piece);
    left -= piece;
  }
  return points.back();
}

bool Network::serves(int lane, int nextLink) const {
  const auto& out = lanes[lane].turns;
  return std::any_of(out.begin(), out.end(), [&](int t) { return turns[t].toLink == nextLink; });
}

bool Network::leads(int link, int nextLink) const {
  for (int k = 0; k < links[link].lanes; k++)
    if (serves(links[link].firstLane + k, nextLink)) return true;
  return false;
}

int Network::laneTurnMask(int lane) const {
  if (lane < 0 || lane >= static_cast<int>(lanes.size())) return 0;
  const Vec2 in = heading(lanes[lane].link);
  int mask = 0;
  for (int turn : lanes[lane].turns) mask |= movement(in, leaving(turns[turn].toLink));
  return mask;
}

int Network::turnOptions(int link) const {
  if (link < 0 || link >= static_cast<int>(links.size()) || links[link].lanes == 0) return 0;
  const int node = links[link].to;
  const Vec2 in = heading(link);
  int mask = 0;
  for (int back : junctions[node].approaches)
    if (back != link && links[back ^ 1].lanes > 0) mask |= movement(in, leaving(back ^ 1));
  return nodes[node].noLeft ? mask & ~kTurnLeft : mask;
}

std::string Network::build() {
  links.clear();
  lanes.clear();
  turns.clear();
  junctions.assign(nodes.size(), {});
  middles.clear();
  rings.clear();
  if (std::string problem = buildLinks(); !problem.empty()) return problem;
  for (int n = 0; n < static_cast<int>(nodes.size()); n++) {
    if (nodes[n].control == Control::kSignal && roadCount(n) < 2)
      return "node " + nodes[n].name + ": a signal needs at least two roads";
    buildTurns(n);
    if (nodes[n].control == Control::kSignal)
      planSignal(n);
    else
      rankTurns(n);
    findConflicts(n);
  }
  findRings();
  return "";
}

std::string Network::buildLinks() {
  struct End {
    int road;
    Vec2 out;  // Direction leaving the node.
  };
  std::vector<std::vector<End>> ends(nodes.size());
  std::vector<std::vector<Vec2>> lines;
  for (size_t r = 0; r < roads.size(); r++) {
    const Road& road = roads[r];
    const std::string name = "road " + nodes[road.a].name + " " + nodes[road.b].name;
    if (road.a == road.b) return name + ": starts and ends at the same node";
    std::vector<Vec2> line = {nodes[road.a].position};
    line.insert(line.end(), road.via.begin(), road.via.end());
    line.push_back(nodes[road.b].position);
    for (size_t i = 1; i < line.size(); i++) {
      if (norm(line[i] - line[i - 1]) < 1) return name + ": two of its points are less than 1 m apart";
      if (i > 1 && dot(unit(line[i - 1] - line[i - 2]), unit(line[i] - line[i - 1])) < 0)
        return name + ": bends by more than 90 degrees at one point";
    }
    if (measure(line) > kMaxRoadLength) return name + ": longer than 20 km";
    ends[road.a].push_back({static_cast<int>(r), unit(line[1] - line[0])});
    ends[road.b].push_back({static_cast<int>(r), unit(line[line.size() - 2] - line.back())});
    lines.push_back(line);
  }

  // Roads stop short of the junction, far enough that neighbouring roads do not overlap.
  std::vector<double> setback(roads.size() * 2, 0);
  for (size_t n = 0; n < nodes.size(); n++) {
    if (ends[n].size() > kMaxRoadsAtNode) return "node " + nodes[n].name + ": more than 8 roads";
    if (ends[n].size() < 2) continue;
    for (const End& e : ends[n]) {
      double needed = 0;
      for (const End& other : ends[n]) {
        if (&e == &other) continue;
        const double c = dot(e.out, other.out), s = std::abs(cross(e.out, other.out));
        if (c > kSharpestAngleCos)
          return "node " + nodes[n].name + ": two roads meet at less than 20 degrees";
        if (c > -0.9)
          needed = std::max(needed, (roads[other.road].halfWidth() + roads[e.road].halfWidth() * c) / s);
      }
      const bool atA = roads[e.road].a == static_cast<int>(n);
      setback[e.road * 2 + (atA ? 0 : 1)] = needed + (ends[n].size() > 2 ? 3 : 1);
    }
  }

  for (size_t r = 0; r < roads.size(); r++) {
    const Road& road = roads[r];
    std::vector<Vec2>& line = lines[r];
    const size_t last = line.size() - 1;
    const std::string name = "road " + nodes[road.a].name + " " + nodes[road.b].name;
    const double startBack = setback[r * 2], endBack = setback[r * 2 + 1];
    if (measure(line) - startBack - endBack < kMinLinkLength || startBack >= norm(line[1] - line[0]) ||
        endBack >= norm(line[last] - line[last - 1]))
      return name + ": too short for the junctions at its ends";
    const Vec2 first = unit(line[1] - line[0]), final = unit(line[last - 1] - line[last]);
    line[0] = line[0] + first * startBack;
    line[last] = line[last] + final * endBack;
    // Offsetting a line to a lane shortens the pieces on the inside of a bend. None may shrink to nothing.
    std::vector<double> shift(line.size(), 0);
    for (size_t i = 1; i < last; i++) {
      const Vec2 before = unit(line[i] - line[i - 1]), after = unit(line[i + 1] - line[i]);
      shift[i] = road.halfWidth() * std::abs(cross(before, after)) / (1 + dot(before, after));
    }
    for (size_t i = 1; i <= last; i++)
      if (norm(line[i] - line[i - 1]) < shift[i] + shift[i - 1] + 1)
        return name + ": bends too sharply too close to a junction or to another bend";
    middles.push_back({line, measure(line)});
    for (int direction = 0; direction < 2; direction++) {
      const int link = static_cast<int>(links.size());
      const bool open = road.flow != (direction ? Flow::kForward : Flow::kBackward);
      links.push_back({direction ? road.b : road.a, direction ? road.a : road.b,
                       static_cast<int>(lanes.size()), open ? road.lanes : 0, measure(line), road.speed});
      junctions[links.back().to].approaches.push_back(link);
      for (int k = 0; k < links.back().lanes; k++) {
        const double offset = road.halfWidth() - (k + 0.5) * kLaneWidth;
        Lane lane;
        lane.link = link;
        for (size_t i = 0; i <= last; i++) {
          const Vec2 before = unit(line[std::max<size_t>(i, 1)] - line[std::max<size_t>(i, 1) - 1]);
          const Vec2 after = unit(line[std::min(i, last - 1) + 1] - line[std::min(i, last - 1)]);
          const Vec2 middle = unit(before + after);
          lane.path.points.push_back(line[i] + rightOf(middle) * (offset / dot(middle, after)));
        }
        // Lanes of one road count as equally long, so that vehicles side by side compare directly.
        lane.path.length = links.back().length;
        lanes.push_back(lane);
      }
      std::reverse(line.begin(), line.end());
    }
  }
  return "";
}

void Network::buildTurns(int node) {
  Junction& junction = junctions[node];
  for (int in : junction.approaches) {
    auto& masks = roads[in / 2].turnMasks[1 - in % 2];
    const int inLanes = links[in].lanes;
    if (inLanes == 0) {
      masks.clear();
      continue;
    }
    const Vec2 inDirection = heading(in);
    struct Exit {
      double order;
      int link;
      Vec2 direction;
      int movement;
    };
    std::vector<Exit> exits;
    int options = 0;
    for (int back : junction.approaches) {
      if (back == in || links[back ^ 1].lanes == 0) continue;  // No U-turns.
      const Vec2 out = leaving(back ^ 1);
      const int way = movement(inDirection, out);
      if (nodes[node].noLeft && way == kTurnLeft) continue;
      exits.push_back({turnOrder(inDirection, out), back ^ 1, out, way});
      options |= way;
    }
    std::sort(exits.begin(), exits.end(), [](const Exit& a, const Exit& b) {
      return std::tie(a.order, a.link) < std::tie(b.order, b.link);
    });

    if (!masks.empty()) {
      for (int& mask : masks) mask &= options;
      // Another edit may have closed a movement. Return to automatic if a lane would be left without an exit.
      if (roadCount(node) < 3 || masks.size() != static_cast<size_t>(inLanes) ||
          std::any_of(masks.begin(), masks.end(), [](int mask) { return mask == 0; }))
        masks.clear();
    }
    const bool automatic = masks.empty();
    const bool straightOn = (options & kTurnStraight) != 0;
    for (size_t e = 0; e < exits.size(); e++) {
      const int way = exits[e].movement;
      // The rightmost turn uses the kerb lane and the leftmost the inner lane. Straight on uses every lane.
      int low = 0, high = inLanes - 1;
      if (automatic && exits.size() > 1 && way != kTurnStraight) {
        // Where the road ends, they share the lanes.
        if (e == 0) high = straightOn ? 0 : (inLanes - 1) / 2;
        if (e == exits.size() - 1) low = straightOn ? inLanes - 1 : inLanes / 2;
      }
      const Link& out = links[exits[e].link];
      const bool left = way == kTurnLeft;
      const int count = automatic ? high - low + 1
                                  : static_cast<int>(std::count_if(masks.begin(), masks.end(),
                                                                   [&](int mask) { return mask & way; }));
      int order = 0;
      for (int from = low; from <= high; from++) {
        if (!automatic && !(masks[from] & way)) continue;
        // Side by side: left turns count the lanes from the inside, everyone else from the kerb.
        const int matched = left && (!automatic || low > 0)
                                ? std::max(0, out.lanes - count + order)
                                : std::min(automatic ? from : order, out.lanes - 1);
        order++;
        for (int to = 0; to < out.lanes; to++) {
          if (count > 1 && to != matched) continue;
          Turn turn;
          turn.node = node;
          turn.fromLane = links[in].firstLane + from;
          turn.toLane = out.firstLane + to;
          turn.fromLink = in;
          turn.toLink = exits[e].link;
          turn.left = left;
          turn.indexInNode = static_cast<int>(junction.turns.size());
          const Vec2 start = lanes[turn.fromLane].path.points.back(), end = lanes[turn.toLane].path.points[0];
          const double chord = norm(end - start);
          const Vec2 c1 = start + inDirection * (chord * 0.4), c2 = end - exits[e].direction * (chord * 0.4);
          for (int i = 0; i <= 16; i++) {
            const double u = i / 16.0, w = 1 - u;
            turn.path.points.push_back(start * (w * w * w) + c1 * (3 * w * w * u) + c2 * (3 * w * u * u) +
                                       end * (u * u * u));
          }
          turn.path.length = measure(turn.path.points);
          turn.speed = std::min(links[in].speed, out.speed);
          // On a circle, chord / |change of direction| is the radius.
          const double change = norm(exits[e].direction - inDirection);
          if (change > 0.1) turn.speed = std::min(turn.speed, std::sqrt(kSideAcceleration * chord / change));
          const int id = static_cast<int>(turns.size());
          junction.turns.push_back(id);
          lanes[turn.fromLane].turns.push_back(id);
          turns.push_back(turn);
        }
      }
    }
  }
}

Vec2 Network::heading(int link) const { return leaving(link ^ 1) * -1; }

Vec2 Network::leaving(int link) const {
  const auto& points = middles[link / 2].points;
  const size_t last = points.size() - 1;
  return link % 2 ? unit(points[last - 1] - points[last]) : unit(points[1] - points[0]);
}

void Network::findRings() {
  std::vector<int> centres;
  for (size_t r = 0; r < roads.size(); r++) {
    if (roads[r].ring < 0) continue;
    const auto known = std::find(centres.begin(), centres.end(), roads[r].ring);
    const size_t ring = static_cast<size_t>(known - centres.begin());
    if (known == centres.end()) {
      centres.push_back(roads[r].ring);
      rings.emplace_back();
    }
    junctions[roads[r].a].ring = junctions[roads[r].b].ring = static_cast<int>(ring);
    for (size_t l : {r * 2, r * 2 + 1})
      for (int k = 0; k < links[l].lanes; k++) rings[ring].push_back(links[l].firstLane + k);
  }
}

void Network::planSignal(int node) {
  Junction& junction = junctions[node];
  std::vector<int> waiting;
  for (int in : junction.approaches)
    if (links[in].lanes > 0) waiting.push_back(in);
  const Vec2 favoured = nodes[node].favoured;
  const bool favours = dot(favoured, favoured) > 0;
  // The stage that points most in the favoured direction.
  auto shareGreen = [&] {
    size_t longest = 0;
    double best = -1;
    for (size_t i = 0; i < junction.stages.size(); i++) {
      const double fit = std::abs(dot(heading(junction.stages[i].first), favoured));
      if (!junction.stages[i].leftOnly && fit > best) best = fit, longest = i;
    }
    for (size_t i = 0; i < junction.stages.size(); i++)
      if (!junction.stages[i].leftOnly) junction.stages[i].green = i == longest ? kLongGreen : kShortGreen;
  };
  while (!waiting.empty()) {
    Stage stage;
    stage.green = kGreen;
    stage.first = waiting.front();
    waiting.erase(waiting.begin());
    size_t opposite = waiting.size();
    double best = 0;
    for (size_t i = 0; i < waiting.size(); i++) {
      const Vec2 a = heading(stage.first), b = heading(waiting[i]) * -1;
      if (isStraight(a, b) && dot(a, b) > best) best = dot(a, b), opposite = i;
    }
    if (opposite < waiting.size()) {
      stage.second = waiting[opposite];
      waiting.erase(waiting.begin() + static_cast<std::ptrdiff_t>(opposite));
    }
    junction.stages.push_back(stage);
    if (stage.second < 0) continue;
    stage.leftOnly = true;
    stage.green = kLeftGreen;
    bool anyLeft = false;
    for (int t : junction.turns) {
      Turn& turn = turns[t];
      if (!turn.left || (turn.fromLink != stage.first && turn.fromLink != stage.second)) continue;
      turn.rank = 2;
      anyLeft = true;
    }
    if (anyLeft) junction.stages.push_back(stage);
  }
  if (favours && !junction.stages.empty()) shareGreen();
}

// Priority at a give-way junction. The main road is the straightest pair of roads, preferring more lanes,
// then a higher speed limit. 1: main road straight on or right. 2: main road left, side road right.
// 3: side road straight on. 4: side road left.
void Network::rankTurns(int node) {
  const Junction& junction = junctions[node];
  const auto& in = junction.approaches;
  if (in.size() < 3) return;
  int mainA = -1, mainB = -1;
  std::tuple<bool, bool, double, bool, int, double, double> best;
  const Vec2 favoured = nodes[node].favoured;
  // Whether a road leads off the map without coming back here first.
  auto useful = [&](int link) {
    std::vector<int> found = {links[link].from};
    std::vector<char> seen(nodes.size(), 0);
    seen[node] = seen[found[0]] = 1;
    for (size_t i = 0; i < found.size(); i++) {
      if (nodes[found[i]].open) return true;
      for (int way : junctions[found[i]].approaches) {
        const int next = links[way].from;
        if (!std::exchange(seen[next], char{1})) found.push_back(next);
      }
    }
    return false;
  };
  std::vector<char> leadsAway;
  leadsAway.reserve(in.size());
  for (int link : in) leadsAway.push_back(useful(link));
  for (size_t i = 0; i < in.size(); i++) {
    for (size_t j = i + 1; j < in.size(); j++) {
      const Vec2 a = heading(in[i]), b = heading(in[j]) * -1;
      const Road &first = roads[in[i] / 2], &second = roads[in[j] / 2];
      const std::tuple<bool, bool, double, bool, int, double, double> key = {
          first.ring >= 0 && second.ring >= 0,
          leadsAway[i] && leadsAway[j],
          std::abs(dot(a, favoured)) + std::abs(dot(b, favoured)),
          isStraight(a, b),
          first.allLanes() + second.allLanes(),
          first.speed + second.speed,
          dot(a, b)};
      if (mainA < 0 || key > best) std::tie(mainA, mainB, best) = std::tie(in[i], in[j], key);
    }
  }
  for (int t : junction.turns) {
    Turn& turn = turns[t];
    const bool main = turn.fromLink == mainA || turn.fromLink == mainB;
    const bool alongMain = main && ((turn.toLink ^ 1) == mainA || (turn.toLink ^ 1) == mainB);
    const Vec2 from = heading(turn.fromLink), to = heading(turn.toLink ^ 1) * -1;
    if (alongMain)
      turn.rank = 1;
    else if (main)
      turn.rank = turn.left ? 2 : 1;
    else
      turn.rank = turn.left ? 4 : isStraight(from, to) ? 3 : 2;
  }
}

void Network::findConflicts(int node) {
  Junction& junction = junctions[node];
  const size_t n = junction.turns.size();
  junction.conflictStart.assign(n * n, -1);
  junction.conflictEnd.assign(n * n, -1);
  struct Sampled {
    std::vector<Vec2> points;
    double spacing = 0;
    Vec2 low, high;  // Bounding box.
  };
  std::vector<Sampled> sampled(n);
  for (size_t i = 0; i < n; i++) {
    const Path& path = turns[junction.turns[i]].path;
    const int pieces = static_cast<int>(path.length * 2) + 1;
    Sampled& s = sampled[i];
    s.spacing = path.length / pieces;
    s.low = s.high = path.points[0];
    for (int k = 0; k <= pieces; k++) {
      const Vec2 p = path.at(static_cast<double>(k) / pieces);
      s.points.push_back(p);
      s.low = {std::min(s.low.x, p.x), std::min(s.low.y, p.y)};
      s.high = {std::max(s.high.x, p.x), std::max(s.high.y, p.y)};
    }
  }
  for (size_t i = 0; i < n; i++) {
    for (size_t j = 0; j < n; j++) {
      const Sampled &a = sampled[i], &b = sampled[j];
      if (i == j || a.low.x > b.high.x + kConflictDistance || b.low.x > a.high.x + kConflictDistance ||
          a.low.y > b.high.y + kConflictDistance || b.low.y > a.high.y + kConflictDistance)
        continue;
      for (size_t k = 0; k < b.points.size(); k++) {
        const Vec2 q = b.points[k];
        if (q.x < a.low.x - kConflictDistance || q.x > a.high.x + kConflictDistance ||
            q.y < a.low.y - kConflictDistance || q.y > a.high.y + kConflictDistance)
          continue;
        const bool near = std::any_of(a.points.begin(), a.points.end(), [&](Vec2 p) {
          return dot(p - q, p - q) < kConflictDistance * kConflictDistance;
        });
        if (!near) continue;
        double& start = junction.conflictStart[i * n + j];
        if (start < 0) start = k * b.spacing;
        junction.conflictEnd[i * n + j] = std::min(turns[junction.turns[j]].path.length, (k + 1) * b.spacing);
      }
    }
  }
}

std::vector<Vec2> centreLine(const Network& network, int road) {
  const Road& r = network.roads[road];
  std::vector<Vec2> line = {network.nodes[r.a].position};
  line.insert(line.end(), r.via.begin(), r.via.end());
  line.push_back(network.nodes[r.b].position);
  return line;
}

// ---------------------------------------------------------------- Roundabouts

namespace {

constexpr double kSmallestRing = 24, kLargestRing = 45;  // Radius in metres.
constexpr double kRingRoom = 2.2 * kVehicleSpace;        // Between two entrances.
constexpr double kRingSpeed = 30 / 3.6;
constexpr double kRingPiece = 13;  // Longer than any setback, because a road must be straight at a junction.

// A quarter of the way round, in the direction of the traffic.
Vec2 quarter(Vec2 u) { return rightOf(u * -1); }

// How far round `to` is from `from`: grows with the angle, 0 to 4.
double turnedBy(Vec2 from, Vec2 to) {
  const double x = dot(to, from), y = dot(to, quarter(from));
  if (y >= 0) return x >= 0 ? y : 1 - x;
  return x < 0 ? 2 - y : 3 + x;
}

// The way round a circle of radius 1.
Path arc(Vec2 from, Vec2 to) {
  Path path;
  path.points = {from};
  // Rounding can put an exact quarter turn just above 1, and one more quarter would then go round for ever.
  for (int i = 0; i < 3 && turnedBy(path.points.back(), to) > 1 + 1e-9; i++)
    path.points.push_back(quarter(path.points.back()));
  path.points.push_back(to);
  for (int i = 0; i < 5; i++) {
    std::vector<Vec2> finer = {from};
    for (size_t k = 1; k < path.points.size(); k++) {
      finer.push_back(unit(path.points[k - 1] + path.points[k]));
      finer.push_back(path.points[k]);
    }
    path.points = finer;
  }
  path.length = measure(path.points);
  return path;
}

std::string makeRing(Network& network, int centre) {
  struct Arm {
    int road = 0;
    double angle = 0;
    Vec2 out;
  };
  const Vec2 middle = network.nodes[centre].position;
  // Where a road crosses the circle, and the points beyond, going away from the middle.
  auto outside = [&](int road, double radius) {
    std::vector<Vec2> line = centreLine(network, road);
    if (network.roads[road].b == centre) std::reverse(line.begin(), line.end());
    std::vector<Vec2> beyond;
    for (size_t i = line.size() - 1; i > 0; i--) {
      beyond.push_back(line[i]);
      if (norm(line[i - 1] - middle) >= radius) continue;
      const Vec2 along = unit(line[i] - line[i - 1]), start = line[i - 1] - middle;
      const double half = dot(start, along);
      beyond.push_back(line[i - 1] +
                       along * (std::sqrt(half * half + radius * radius - dot(start, start)) - half));
      break;
    }
    std::reverse(beyond.begin(), beyond.end());
    return beyond;
  };
  std::vector<Arm> arms;
  double radius = kSmallestRing;
  for (int round = 0; round < 2; round++) {  // The directions depend a little on the size.
    arms.clear();
    for (size_t r = 0; r < network.roads.size(); r++) {
      const Road& road = network.roads[r];
      if (road.a != centre && road.b != centre) continue;
      const int other = road.a == centre ? road.b : road.a;
      if (norm(network.nodes[other].position - middle) < radius + 25)
        return "roundabout: another junction is too close";
      arms.push_back({static_cast<int>(r), 0, unit(outside(static_cast<int>(r), radius)[0] - middle)});
    }
    if (arms.size() < 3) return "roundabout: it needs at least three roads";
    for (Arm& arm : arms) arm.angle = turnedBy(arms[0].out, arm.out);
    arms[0].angle = 0;
    std::sort(arms.begin(), arms.end(), [](const Arm& a, const Arm& b) { return a.angle < b.angle; });
    for (size_t i = 0; i < arms.size(); i++) {
      const Arm &arm = arms[i], &next = arms[(i + 1) % arms.size()];
      const double room =
          kRingRoom + 8 + network.roads[arm.road].halfWidth() + network.roads[next.road].halfWidth();
      const double around = arc(arm.out, next.out).length;
      if (around * kLargestRing < room) return "roundabout: its roads are too close together";
      radius = std::max(radius, room / around);
    }
  }
  const int first = static_cast<int>(network.nodes.size());
  for (const Arm& arm : arms) {
    const std::vector<Vec2> line = outside(arm.road, radius);
    Road& road = network.roads[arm.road];
    const int node = static_cast<int>(network.nodes.size());
    Node entrance;
    entrance.name = network.nodes[centre].name + "-" + std::to_string(node - first);
    entrance.position = line[0];
    network.nodes.push_back(entrance);
    road.via.assign(line.begin() + 1, line.end() - 1);
    // A junction needs a straight piece of road.
    while (!road.via.empty() && norm(road.via.front() - line[0]) < kRingPiece)
      road.via.erase(road.via.begin());
    if (road.b == centre) std::reverse(road.via.begin(), road.via.end());
    road.turnMasks[road.b == centre ? 1 : 0].clear();
    (road.b == centre ? road.b : road.a) = node;
  }
  for (size_t i = 0; i < arms.size(); i++) {
    const size_t next = (i + 1) % arms.size();
    const Path way = arc(arms[i].out, arms[next].out);
    Road road;
    road.a = first + static_cast<int>(i);
    road.b = first + static_cast<int>(next);
    road.speed = kRingSpeed;
    road.flow = Flow::kForward;
    road.ring = centre;
    const int pieces = std::max(1, static_cast<int>(way.length * radius / kRingPiece));
    for (int k = 1; k < pieces; k++)
      road.via.push_back(middle + way.at(static_cast<double>(k) / pieces) * radius);
    network.roads.push_back(road);
  }
  network.nodes[centre].control = Control::kGiveWay;
  return "";
}

}  // namespace

std::string withRoundabouts(Network& network) {
  const int count = static_cast<int>(network.nodes.size());
  for (int n = 0; n < count; n++)
    if (network.nodes[n].control == Control::kRoundabout)
      if (std::string problem = makeRing(network, n); !problem.empty()) return problem;
  return "";
}

}  // namespace traffic
