// Roads and junctions, and everything derived from them: lanes, turns, conflicts, priorities.
#pragma once
#include <string>
#include <vector>

namespace traffic {

constexpr double kLaneWidth = 3.5;
constexpr double kVehicleLength = 4.5;
constexpr double kVehicleSpace = kVehicleLength + 3;  // Road one stopped vehicle needs, with its gap.

// Screen axes: x to the right, y down. Traffic drives on the right.
struct Vec2 {
  double x = 0, y = 0;
};

struct Path {
  std::vector<Vec2> points;
  double length = 0;
  Vec2 at(double fraction) const;
};

enum class Control { kGiveWay, kSignal };

struct Node {
  std::string name;
  Vec2 position;
  Control control = Control::kGiveWay;
};

// Always two-way, with the same number of lanes in each direction.
struct Road {
  int a = 0, b = 0;
  int lanes = 1;
  double speed = 0;       // m/s
  std::vector<Vec2> via;  // Points between the two ends.
};

// One direction of a road: link 2r runs from a to b, link 2r + 1 from b to a.
struct Link {
  int from = 0, to = 0;
  int firstLane = 0, lanes = 1;  // Lane 0 is at the kerb.
  double length = 0, speed = 0;
};

struct Lane {
  int link = 0;
  Path path;
  std::vector<int> turns;
};

// The path one lane follows through a junction into one lane of the next road.
struct Turn {
  int node = 0;
  int fromLane = 0, toLane = 0;
  int fromLink = 0, toLink = 0;
  int indexInNode = 0;
  bool left = false;
  int rank = 1;  // A higher rank waits for a lower one.
  double speed = 0;
  Path path;
};

// One green in the signal cycle. Opposite roads share it, and their left turns wait for oncoming traffic.
// A short green for those left turns only follows.
struct Stage {
  int first = -1, second = -1;  // Links. The second is -1 for a road without an opposite.
  bool leftOnly = false;
};

struct Junction {
  std::vector<int> approaches;  // Incoming links.
  std::vector<int> turns;
  std::vector<Stage> stages;  // Empty without a signal.
  // conflictEnd[i * turns + j]: how far along turn j a vehicle must be clear before turn i is free of it.
  // Negative if the two never meet.
  std::vector<double> conflictStart, conflictEnd;
};

class Network {
 public:
  std::vector<Node> nodes;
  std::vector<Road> roads;

  // Derived by build(). Read only.
  std::vector<Link> links;
  std::vector<Lane> lanes;
  std::vector<Turn> turns;
  std::vector<Junction> junctions;  // One for each node.

  // Derives the rest from nodes and roads. Returns what is wrong, or an empty string.
  std::string build();

  int roadCount(int node) const { return static_cast<int>(junctions[node].approaches.size()); }
  bool serves(int lane, int nextLink) const;

 private:
  std::string buildLinks();
  void buildTurns(int node);
  Vec2 heading(int link) const;  // At its end.
  void rankTurns(int node);
  void planSignal(int node);
  void findConflicts(int node);
};

}  // namespace traffic
