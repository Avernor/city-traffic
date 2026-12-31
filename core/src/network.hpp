// Roads and junctions, and everything derived from them: lanes, turns, conflicts, priorities.
// Traffic drives on the right.
#pragma once
#include <string>
#include <vector>

#include "geometry.hpp"

namespace traffic {

constexpr double kLaneWidth = 3.5;
constexpr double kVehicleLength = 4.5;
constexpr double kVehicleSpace = kVehicleLength + 3;  // Road one stopped vehicle needs, with its gap.

struct Path {
  std::vector<Vec2> points;
  double length = 0;
  Vec2 at(double fraction) const;
};

// A roundabout is only a plan: withRoundabouts() makes roads of it before traffic can use it.
enum class Control { kGiveWay, kSignal, kRoundabout };

struct Node {
  std::string name;
  Vec2 position;
  Control control = Control::kGiveWay;
  // The roads that point this way, or the opposite way, get a longer green, or priority without a signal.
  // Zero: none.
  Vec2 favoured;
  bool noLeft = false;  // Nobody may turn left here.
  bool open = false;    // Leads off the map. Any other road that ends without a junction carries nobody.
};

enum class Flow { kTwoWay, kForward, kBackward };  // Forward: only from a to b.
// Roads of different height do not meet. Bridges and tunnels reach the ground at both ends.
enum class Height { kTunnel = -1, kGround = 0, kBridge = 1 };

constexpr int kMostLanes = 4;  // In one direction.
constexpr int kTurnLeft = 1, kTurnStraight = 2, kTurnRight = 4;

struct Road {
  int a = 0, b = 0;
  int lanes = 1;          // In each direction that may be used.
  double speed = 0;       // m/s
  std::vector<Vec2> via;  // Points between the two ends.
  Flow flow = Flow::kTwoWay;
  Height height = Height::kGround;
  int ring = -1;  // The junction around which this road is part of a roundabout.
  // Incoming lanes at a and b, in order from the kerb. An empty list assigns turns automatically.
  std::vector<int> turnMasks[2]{{}, {}};

  int allLanes() const { return flow == Flow::kTwoWay ? 2 * lanes : lanes; }
  double halfWidth() const { return allLanes() * kLaneWidth / 2; }
};

// One direction of a road: link 2r runs from a to b, link 2r + 1 from b to a. Without lanes if nobody may
// drive that way.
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
  double green = 0;  // Seconds.
};

struct Junction {
  std::vector<int> approaches;  // The link of each road that leads here, also if nobody may use it.
  std::vector<int> turns;
  std::vector<Stage> stages;  // Empty without a signal.
  int ring = -1;              // The roundabout this is an entrance of: an index of rings.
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
  std::vector<Junction> junctions;      // One for each node.
  std::vector<Path> middles;            // For each road, from a to b: its centre line between the junctions.
  std::vector<std::vector<int>> rings;  // For each roundabout: its lanes.

  // Derives links and turns, removing lane rules invalidated by road or junction changes.
  // Returns what is wrong, or an empty string.
  std::string build();

  int roadCount(int node) const { return static_cast<int>(junctions[node].approaches.size()); }
  bool serves(int lane, int nextLink) const;
  bool leads(int link, int nextLink) const;  // From any of its lanes.
  int laneTurnMask(int lane) const;          // The movements this lane can make now.
  int turnOptions(int link) const;  // The movements the approach can offer before assigning its lanes.

 private:
  std::string buildLinks();
  void buildTurns(int node);
  void findRings();
  Vec2 heading(int link) const;  // At its end, for a driver on it.
  Vec2 leaving(int link) const;  // The same at its start.
  void rankTurns(int node);
  void planSignal(int node);
  void findConflicts(int node);
};

// The points of a road from node to node.
std::vector<Vec2> centreLine(const Network& network, int road);

// Turns each junction marked as a roundabout into a ring of one-way roads. Existing nodes and roads keep
// their numbers. The node in the middle has no road any more. Returns what is wrong, or an empty string.
std::string withRoundabouts(Network& network);

}  // namespace traffic
