// A design as a list of changes in a text file: the solutions in scenarios/solutions, and what search.cpp
// finds.
//
//   build two-way 1 X Y X Y ...          a road along these points, with 1 or 2 lanes each way
//   build one-way 2 bridge X Y X Y ...   or tunnel
//   lanes X Y two-way 2                  the road at X Y
//   lanes X Y one-way 2 east             the direction it leads in: north, south, east or west
//   demolish X Y
//   junction X Y give-way|lights|roundabout [longer DX DY] [no-left]
#pragma once
#include <algorithm>
#include <cmath>
#include <sstream>
#include <string>
#include <vector>

#include "editing.hpp"

namespace design {

using namespace traffic;

struct Change {
  enum Kind { kBuild, kLanes, kDemolish, kJunction } kind = kBuild;
  std::vector<Vec2> points;
  RoadKind road;
  Vec2 way;  // Direction of a one-way road, or of the longer green.
  Control control = Control::kGiveWay;
  bool noLeft = false;
};

inline bool allowed(const Scenario& s, const std::string& tool) {
  return s.tools.empty() || std::find(s.tools.begin(), s.tools.end(), tool) != s.tools.end();
}

// The first tool the change needs that the player does not have, or an empty string.
inline std::string missingTool(const Scenario& s, const Change& c) {
  std::vector<std::string> needed;
  switch (c.kind) {
    case Change::kBuild:
      needed.emplace_back("build");
      if (c.road.height == Height::kBridge) needed.emplace_back("bridge");
      if (c.road.height == Height::kTunnel) needed.emplace_back("tunnel");
      break;
    case Change::kLanes:
      needed.emplace_back("lanes");
      break;
    case Change::kDemolish:
      needed.emplace_back("demolish");
      break;
    case Change::kJunction:
      needed.emplace_back("lights");
      if (c.control == Control::kRoundabout) needed.emplace_back("roundabout");
      if (c.noLeft || norm(c.way) > 0) needed.emplace_back("signs");
  }
  if (c.kind <= Change::kLanes && c.road.flow != Flow::kTwoWay) needed.emplace_back("one-way");
  for (const std::string& tool : needed)
    if (!allowed(s, tool)) return tool;
  return "";
}

inline int roadAt(const Network& network, Vec2 at, double reach = 15) {
  int best = -1;
  double nearest = reach;
  for (size_t r = 0; r < network.roads.size(); r++) {
    const auto line = centreLine(network, static_cast<int>(r));
    for (size_t i = 1; i < line.size(); i++) {
      const Vec2 piece = line[i] - line[i - 1];
      const double t = std::max(0.0, std::min(1.0, dot(at - line[i - 1], piece) / dot(piece, piece)));
      const double away = norm(line[i - 1] + piece * t - at);
      if (away < nearest) nearest = away, best = static_cast<int>(r);
    }
  }
  return best;
}

inline int junctionAt(const Network& network, Vec2 at, double reach = 50) {
  int best = -1;
  double nearest = reach;
  for (size_t n = 0; n < network.nodes.size(); n++) {
    const double away = norm(network.nodes[n].position - at);
    if (away < nearest && network.roadCount(static_cast<int>(n)) > 2)
      nearest = away, best = static_cast<int>(n);
  }
  return best;
}

inline Editor::Plan plan(const Editor& editor, const Change& c) {
  Editor::Plan nothing;
  nothing.problem = "nothing there";
  const Network& network = editor.network();
  if (c.kind == Change::kBuild) return editor.planRoad(c.points, c.road, 12);
  if (c.kind == Change::kJunction) {
    const int node = junctionAt(network, c.points[0]);
    return node < 0 ? nothing : editor.planControl(node, c.control, c.way, c.noLeft);
  }
  const int road = roadAt(network, c.points[0]);
  if (road < 0) return nothing;
  if (c.kind == Change::kDemolish) return editor.planDemolition(road);
  if (c.road.flow == Flow::kTwoWay) return editor.planLanes(road, c.road.lanes);
  const auto line = centreLine(network, road);
  const bool forward = dot(line.back() - line.front(), c.way) >= 0;
  return editor.planLanes(road, c.road.lanes, forward ? Flow::kForward : Flow::kBackward);
}

// Returns what is wrong with a line, or an empty string.
inline std::string parse(const std::string& line, Change& c) {
  std::istringstream in(line);
  std::string word;
  in >> word;
  auto point = [&] {
    Vec2 p;
    if (in >> p.x >> p.y) c.points.push_back(p);
  };
  auto kind = [&] {
    in >> word >> c.road.lanes;
    c.road.flow = word == "one-way" ? Flow::kForward : Flow::kTwoWay;
    return static_cast<bool>(in);
  };
  c = {};
  if (word == "build") {
    if (!kind()) return "expected a kind of road";
    const auto here = in.tellg();
    if (in >> word && (word == "bridge" || word == "tunnel")) {
      c.road.height = word == "bridge" ? Height::kBridge : Height::kTunnel;
    } else {
      in.clear();
      in.seekg(here);
    }
    while (in) point();
    return c.points.size() < 2 ? "expected two points or more" : "";
  }
  point();
  if (c.points.empty()) return "expected a place";
  if (word == "demolish") {
    c.kind = Change::kDemolish;
  } else if (word == "lanes") {
    c.kind = Change::kLanes;
    if (!kind()) return "expected a kind of road";
    if (c.road.flow != Flow::kTwoWay) {
      in >> word;
      c.way = word == "north"   ? Vec2{0, -1}
              : word == "south" ? Vec2{0, 1}
              : word == "east"  ? Vec2{1, 0}
                                : Vec2{-1, 0};
    }
  } else if (word == "junction") {
    c.kind = Change::kJunction;
    in >> word;
    c.control = word == "lights"       ? Control::kSignal
                : word == "roundabout" ? Control::kRoundabout
                                       : Control::kGiveWay;
    while (in >> word) {
      if (word == "no-left") c.noLeft = true;
      if (word == "longer") in >> c.way.x >> c.way.y;
    }
  } else {
    return "unknown change " + word;
  }
  return "";
}

inline std::string text(const Change& c) {
  std::ostringstream out;
  auto kind = [&] {
    out << (c.road.flow == Flow::kTwoWay ? "two-way " : "one-way ") << c.road.lanes;
    if (c.road.height == Height::kBridge) out << " bridge";
    if (c.road.height == Height::kTunnel) out << " tunnel";
  };
  if (c.kind == Change::kBuild) {
    out << "build ";
    kind();
    for (Vec2 p : c.points) out << ' ' << p.x << ' ' << p.y;
    return out.str();
  }
  out << (c.kind == Change::kLanes      ? "lanes "
          : c.kind == Change::kDemolish ? "demolish "
                                        : "junction ")
      << c.points[0].x << ' ' << c.points[0].y;
  if (c.kind == Change::kLanes) {
    out << ' ';
    kind();
    if (c.road.flow != Flow::kTwoWay)
      out << (std::abs(c.way.x) > std::abs(c.way.y) ? (c.way.x > 0 ? " east" : " west")
              : c.way.y > 0                         ? " south"
                                                    : " north");
  } else if (c.kind == Change::kJunction) {
    out << (c.control == Control::kSignal       ? " lights"
            : c.control == Control::kRoundabout ? " roundabout"
                                                : " give-way");
    if (norm(c.way) > 0) out << " longer " << c.way.x << ' ' << c.way.y;
    if (c.noLeft) out << " no-left";
  }
  return out.str();
}

}  // namespace design
