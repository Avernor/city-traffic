#include "network.hpp"

#include <algorithm>
#include <cmath>
#include <tuple>

namespace traffic {
namespace {

constexpr double kMinLinkLength = 10;
constexpr double kMaxRoadLength = 20000;
constexpr double kSharpestAngleCos = 0.94;  // About 20 degrees.
constexpr double kConflictDistance = 2.4;   // Car width with a margin.
constexpr double kSideAcceleration = 2.0;   // Comfortable in a bend, m/s².
constexpr int kMaxRoadsAtNode = 8;

Vec2 operator+(Vec2 a, Vec2 b) { return {a.x + b.x, a.y + b.y}; }
Vec2 operator-(Vec2 a, Vec2 b) { return {a.x - b.x, a.y - b.y}; }
Vec2 operator*(Vec2 a, double s) { return {a.x * s, a.y * s}; }
double dot(Vec2 a, Vec2 b) { return a.x * b.x + a.y * b.y; }
double cross(Vec2 a, Vec2 b) { return a.x * b.y - a.y * b.x; }  // Positive: b is to the right of a.
double norm(Vec2 a) { return std::sqrt(dot(a, a)); }
Vec2 unit(Vec2 a) { return a * (1 / norm(a)); }
Vec2 rightOf(Vec2 d) { return {-d.y, d.x}; }

double measure(const std::vector<Vec2>& points) {
  double sum = 0;
  for (size_t i = 1; i < points.size(); i++) sum += norm(points[i] - points[i - 1]);
  return sum;
}

bool isStraight(Vec2 in, Vec2 out) { return dot(in, out) > 0 && std::abs(cross(in, out)) < dot(in, out); }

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

std::string Network::build() {
  links.clear();
  lanes.clear();
  turns.clear();
  junctions.assign(nodes.size(), {});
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
          needed = std::max(needed, (roads[other.road].lanes + roads[e.road].lanes * c) * kLaneWidth / s);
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
      shift[i] = road.lanes * kLaneWidth * std::abs(cross(before, after)) / (1 + dot(before, after));
    }
    for (size_t i = 1; i <= last; i++)
      if (norm(line[i] - line[i - 1]) < shift[i] + shift[i - 1] + 1)
        return name + ": bends too sharply too close to a junction or to another bend";
    for (int direction = 0; direction < 2; direction++) {
      const int link = static_cast<int>(links.size());
      links.push_back({direction ? road.b : road.a, direction ? road.a : road.b,
                       static_cast<int>(lanes.size()), road.lanes, measure(line), road.speed});
      junctions[links.back().to].approaches.push_back(link);
      for (int k = 0; k < road.lanes; k++) {
        const double offset = (road.lanes - k - 0.5) * kLaneWidth;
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
    const Vec2 inDirection = heading(in);
    struct Exit {
      double order;
      int link;
      Vec2 direction;
    };
    std::vector<Exit> exits;
    for (int back : junction.approaches) {
      if (back == in) continue;  // No U-turns.
      const auto& p = lanes[links[back ^ 1].firstLane].path.points;
      const Vec2 out = unit(p[1] - p[0]);
      exits.push_back({turnOrder(inDirection, out), back ^ 1, out});
    }
    std::sort(exits.begin(), exits.end(), [](const Exit& a, const Exit& b) {
      return std::tie(a.order, a.link) < std::tie(b.order, b.link);
    });

    const int inLanes = links[in].lanes;
    for (size_t e = 0; e < exits.size(); e++) {
      // The rightmost turn uses the kerb lane and the leftmost the inner lane. Straight on uses every lane.
      int low = 0, high = inLanes - 1;
      if (exits.size() > 1 && !isStraight(inDirection, exits[e].direction)) {
        if (e == 0) high = 0;
        if (e == exits.size() - 1) low = inLanes - 1;
      }
      const Link& out = links[exits[e].link];
      for (int from = low; from <= high; from++) {
        for (int to = 0; to < out.lanes; to++) {
          if (high > low && to != std::min(from, out.lanes - 1)) continue;
          Turn turn;
          turn.node = node;
          turn.fromLane = links[in].firstLane + from;
          turn.toLane = out.firstLane + to;
          turn.fromLink = in;
          turn.toLink = exits[e].link;
          turn.left =
              !isStraight(inDirection, exits[e].direction) && cross(inDirection, exits[e].direction) < 0;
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

Vec2 Network::heading(int link) const {
  const auto& points = lanes[links[link].firstLane].path.points;
  return unit(points.back() - points[points.size() - 2]);
}

void Network::planSignal(int node) {
  Junction& junction = junctions[node];
  std::vector<int> waiting = junction.approaches;
  while (!waiting.empty()) {
    Stage stage;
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
    bool anyLeft = false;
    for (int t : junction.turns) {
      Turn& turn = turns[t];
      if (!turn.left || (turn.fromLink != stage.first && turn.fromLink != stage.second)) continue;
      turn.rank = 2;
      anyLeft = true;
    }
    if (anyLeft) junction.stages.push_back(stage);
  }
}

// Priority at a give-way junction. The main road is the straightest pair of roads, preferring more lanes,
// then a higher speed limit. 1: main road straight on or right. 2: main road left, side road right.
// 3: side road straight on. 4: side road left.
void Network::rankTurns(int node) {
  const Junction& junction = junctions[node];
  const auto& in = junction.approaches;
  if (in.size() < 3) return;
  int mainA = -1, mainB = -1;
  std::tuple<bool, int, double, double> best;
  for (size_t i = 0; i < in.size(); i++) {
    for (size_t j = i + 1; j < in.size(); j++) {
      const Vec2 a = heading(in[i]), b = heading(in[j]) * -1;
      const std::tuple<bool, int, double, double> key = {isStraight(a, b),
                                                         links[in[i]].lanes + links[in[j]].lanes,
                                                         links[in[i]].speed + links[in[j]].speed, dot(a, b)};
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

}  // namespace traffic
