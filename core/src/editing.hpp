// The player's changes to the roads: what is allowed, what it costs, and undo.
#pragma once
#include <string>
#include <vector>

#include "scenario.hpp"

namespace traffic {

// Money, for each metre. Balanced on scenarios/junction.txt (docs/tasks/TASK-007-first-playable-junction.md).
constexpr double kRoadCost = 1000, kSecondLaneCost = 600;  // A new road, with one or two lanes each way.
constexpr double kWidenCost = 500, kNarrowCost = 100, kDemolishCost = 100;
constexpr double kSignalCost = 50000;  // For each junction.

constexpr double kNewRoadSpeed = 50 / 3.6;  // Less in a tight bend.

class Editor {
  struct Design {
    Network network;
    // For each road: the original road it is a piece of, or for a new one a number below zero that all pieces
    // of one stroke share.
    std::vector<int> origin;
    int strokes = 0;  // Built so far.
  };

 public:
  // A change that has been worked out but not made.
  struct Plan {
    std::string problem;      // Why it is impossible, or empty.
    std::vector<Vec2> line;   // The new road, or as much of it as is known when there is a problem.
    std::vector<Vec2> joins;  // Its ends, and the junctions on the way.
    double speed = 0;         // Of the new road, m/s.
    double cost = 0;          // Of the whole design with this change.

   private:
    friend class Editor;
    Design design;
  };

  explicit Editor(const Scenario& original);

  const Network& network() const { return design_.network; }
  // Of the finished design compared with the original roads, however it came about.
  double cost() const { return costOf(design_); }

  // Where a new road would start or end for a finger at `at`: a junction or a road within `reach`, or `at`.
  Vec2 snap(Vec2 at, double reach) const;

  // A road along the line a finger drew: one smooth curve, or straight if the finger nearly was. It bends a
  // little to pass through junctions very close to it, and joins every road it crosses.
  Plan planRoad(const std::vector<Vec2>& stroke, int lanes, double reach) const;
  Plan planRoad(Vec2 from, Vec2 to, int lanes, double reach) const {
    return planRoad(std::vector<Vec2>{from, to}, lanes, reach);
  }
  Plan planDemolition(int road) const;
  Plan planLanes(int road, int lanes) const;
  Plan planControl(int node, Control control) const;

  // Makes a change that was planned since the last one. Does nothing if the plan has a problem.
  bool commit(const Plan& plan);

  bool canUndo() const { return !undone_.empty(); }
  bool canRedo() const { return !redone_.empty(); }
  bool undo() { return swap(undone_, redone_); }
  bool redo() { return swap(redone_, undone_); }

 private:
  struct Spot {
    Vec2 position;
    int node = -1, road = -1;  // At most one of them.
  };

  bool isGate(int node) const { return node < static_cast<int>(gates_.size()) && gates_[node]; }
  Spot spotAt(const Network& network, Vec2 at, double reach) const;
  int nodeAt(Design& design, const Spot& spot) const;
  Plan finished(Design design, const std::vector<int>& changed) const;
  void tidy(Design& design) const;
  double costOf(const Design& design) const;
  bool swap(std::vector<Design>& from, std::vector<Design>& to);

  Network original_;
  std::vector<Block> blocks_;
  std::vector<bool> gates_;  // For each original node: its one road leads off the map.
  Design design_;
  std::vector<Design> undone_, redone_;  // Without the derived parts of the networks.
};

// The points of a road from node to node.
std::vector<Vec2> centreLine(const Network& network, int road);

}  // namespace traffic
