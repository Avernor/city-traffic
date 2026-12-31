// The player's changes to the roads: what is allowed, what it costs, and undo.
#pragma once
#include <cstdint>
#include <string>
#include <vector>

#include "scenario.hpp"

namespace traffic {

// Money, for each metre. Balanced on the levels (docs/tasks/TASK-007-first-playable-junction.md, TASK-009).
constexpr double kRoadCost = 400, kLaneCost = 300;    // A new road, and each of its lanes.
constexpr double kWidenCost = 250, kNarrowCost = 50;  // For each lane.
constexpr double kDirectionCost = 100;                // Another direction for the traffic.
constexpr double kDemolishCost = 100;
constexpr double kBridgeFactor = 3, kTunnelFactor = 5;  // Times the price of building or widening a road.
// For each junction.
constexpr double kSignalCost = 50000, kRoundaboutCost = 120000, kSignsCost = 10000;
constexpr double kHouseCost = 100000;  // For each house for sale that a road needs the place of.

constexpr double kNewRoadSpeed = 50 / 3.6;  // Less in a tight bend.

// How a road is built. A one-way road leads the way it was drawn.
struct RoadKind {
  int lanes = 1;  // In each direction that may be used.
  Flow flow = Flow::kTwoWay;
  Height height = Height::kGround;
};

class Editor {
  struct Design {
    Network network;  // As planned: a roundabout is still one junction.
    // For each road: the original road it is a piece of, or for a new one a number below zero that all pieces
    // of one stroke share.
    std::vector<int> origin;
    int strokes = 0;  // Built so far.
  };

 public:
  // A change that has been worked out but not made.
  struct Plan {
    std::string problem;              // Why it is impossible, or empty.
    std::vector<Vec2> obstacle;       // The outline of the building or water that makes it impossible.
    std::vector<Vec2> line;           // The new road, or as much of it as is known when there is a problem.
    std::vector<Vec2> joins;          // Its ends, and the junctions on the way.
    std::vector<double> joinCosines;  // Of the smaller angle to an existing road, or -1 at an unjoined end.
    double speed = 0;                 // Of the new road, m/s.
    double cost = 0;                  // Of the whole design with this change.
    std::vector<int> bought;  // All houses that the design needs gone, as numbers of the scenario's blocks.
    bool made() const { return problem.empty() && !built.nodes.empty(); }

   private:
    friend class Editor;
    Design design;
    Network built;
  };

  explicit Editor(const Scenario& original);

  // With roundabouts as rings of roads. All numbers of roads and junctions below are those of this network.
  const Network& network() const { return built_; }
  // Of the finished design compared with the original roads, however it came about.
  double cost() const { return costOf(design_, bought().size()); }
  std::vector<int> bought() const { return boughtFor(design_, built_); }

  // Where a new road would start or end for a finger at `at`: a junction or a road within `reach`, or `at`.
  Vec2 snap(Vec2 at, double reach) const;

  // A road along the line a finger drew: one smooth curve, or straight if the finger nearly was. It bends a
  // little to pass through junctions very close to it, and joins every road it crosses.
  // A bridge or a tunnel only joins others at its ends.
  Plan planRoad(const std::vector<Vec2>& stroke, RoadKind kind, double reach, bool straight = false) const;
  Plan planRoad(const std::vector<Vec2>& stroke, int lanes, double reach) const {
    return planRoad(stroke, RoadKind{lanes, Flow::kTwoWay, Height::kGround}, reach);
  }
  Plan planRoad(Vec2 from, Vec2 to, int lanes, double reach) const {
    return planRoad(std::vector<Vec2>{from, to}, lanes, reach);
  }
  Plan planDemolition(int road) const;
  Plan planLanes(int road, int lanes, Flow flow = Flow::kTwoWay) const;
  // end is 0 for a or 1 for b. An empty list restores automatic turns at that end.
  Plan planLaneTurns(int road, int end, const std::vector<int>& masks) const;
  // A road of a street, and whether it runs from a to b the same way along the street as the first one.
  struct StreetRoad {
    int road = 0;
    bool along = true;
  };
  // This road first, and those that go on from it at both ends: two-way ones from a two-way road, and from a
  // one-way road those in the same direction.
  std::vector<StreetRoad> street(int road) const;
  // The same change as planLanes for all of them. Where the flow changes, each keeps its width, and roads
  // that lead off the map stay as they are.
  Plan planStreet(int road, int lanes, Flow flow = Flow::kTwoWay) const;
  // favoured: the direction of the roads that get a longer green, or priority without a signal, or zero.
  Plan planControl(int node, Control control, Vec2 favoured = {}, bool noLeft = false) const;
  // The junction as planned: a roundabout is one, also if `node` is on its ring.
  const Node& junction(int node) const { return design_.network.nodes[planned(node)]; }

  // The whole design as text, to go on with it another time. The history is not in it.
  std::string save() const;
  // Takes a saved design over as one change. Returns false, and changes nothing, if the text is damaged or
  // belongs to another scenario.
  bool restore(const std::string& text);

  // Makes a change that was planned since the last one. Does nothing if the plan has a problem.
  bool commit(const Plan& plan);

  bool canUndo() const { return !undone_.empty(); }
  bool canRedo() const { return !redone_.empty(); }
  bool undo() { return swap(undone_, redone_); }
  bool redo() { return swap(redone_, undone_); }

 private:
  uint64_t fingerprint() const;
  struct Spot {
    Vec2 position;
    int node = -1, road = -1;  // At most one of them.
  };

  bool isGate(int node) const { return node < static_cast<int>(gates_.size()) && gates_[node]; }
  Spot spotAt(const Network& network, Vec2 at, double reach) const;
  int nodeAt(Design& design, const Spot& spot) const;
  int planned(int node) const;
  bool isRing(int road) const { return road >= static_cast<int>(design_.network.roads.size()); }
  Plan refused(const char* problem) const;
  Plan finished(Design design, const std::vector<int>& changed) const;
  std::string blocked(const Network& network, int road, std::vector<Vec2>& by) const;
  void tidy(Design& design) const;
  double costOf(const Design& design, size_t houses) const;
  std::vector<int> boughtFor(const Design& design, const Network& built) const;
  bool swap(std::vector<Design>& from, std::vector<Design>& to);

  Network original_;
  std::vector<Block> blocks_;
  std::vector<std::vector<Vec2>> waters_;
  std::vector<bool> gates_;  // For each original node: its one road leads off the map.
  Design design_;
  Network built_;
  std::vector<Design> undone_, redone_;
};

}  // namespace traffic
