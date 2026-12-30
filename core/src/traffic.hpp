// The simulation: every vehicle, its route, the signals and the queues at the edge of the map.
#pragma once
#include <cstdint>
#include <deque>
#include <vector>

#include "scenario.hpp"

namespace traffic {

struct Trip {
  int demand = 0;
  double due = 0;  // Seconds from the start. The schedule never depends on the roads.
  double entered = -1, arrived = -1;
  bool reconsiders = false;  // This driver may change route on the way.
};

struct Vehicle {
  int trip = -1;     // -1: free slot.
  int lane = -1;     // Current lane, or -1 inside a junction.
  int turn = -1;     // The turn it is making, or has been cleared to make.
  int leaving = -1;  // The turn its tail is still on after the front has entered a lane.
  double x = 0;      // Front bumper, metres along the lane or turn.
  double v = 0, a = 0;
  std::vector<int> route;   // Links from here to the destination. route[0] is the current link.
  int laneChangeAfter = 0;  // Step.
  int waitingSteps = 0;     // Stopped at the junction in a lane that does not go its way.
};

enum class Light { kGreen, kAmber, kRed };

struct Counts {
  int due = 0, entered = 0, arrived = 0;
  int stranded = 0;  // Had no route when they wanted to leave, or lost it to changed roads. Not in `entered`.
};

class Traffic {
 public:
  // step: seconds. Trips are due from 0 until demandEnd. The scenario must have loaded without error.
  explicit Traffic(const Scenario& scenario, double step = 0.2, double demandEnd = 1e9);

  void run(int steps);

  // Stops vehicles from leaving the end of a link, as after a breakdown there.
  void setBlocked(int link, bool blocked) { blocked_[link] = blocked; }

  // Goes on with other roads, such as those of an Editor for the same scenario. Its first nodes must be the
  // same ones, and nodes with demand must have exactly one road. Vehicles that lose their road, their way or
  // the space they stood on are taken away and count as stranded.
  void changeRoads(const Network& next);

  double time() const { return steps_ * dt_; }
  const Counts& counts() const { return counts_; }
  int inNetwork() const { return counts_.entered - counts_.arrived; }
  int waitingOutside() const { return counts_.due - counts_.entered - counts_.stranded; }
  // Vehicles have blocked each other in a closed ring for at least a minute.
  bool gridlocked() const { return ringSince_ >= 0 && time() - ringSince_ >= 60; }

  // How slow the cars on a link are, averaged over about a minute: 0 at full speed or empty, 1 at a
  // standstill.
  double slowness(int link) const;

  Light light(int turn) const;  // Green at a give-way junction.
  const std::vector<Vehicle>& vehicles() const { return vehicles_; }
  const std::vector<Trip>& trips() const { return trips_; }
  const std::vector<int>& laneVehicles(int lane) const { return lanes_[lane].vehicles; }
  // Position of the point `back` metres behind a vehicle's front bumper.
  Vec2 position(const Vehicle& vehicle, double back) const;
  // Seconds for a demand's best route on empty roads, or a negative number without a route.
  double emptyRoadTime(int demand) const { return emptyRoadTime_[demand]; }
  // Equal for two runs that are identical to the last bit.
  uint64_t checksum() const;

 private:
  struct LaneState {
    std::vector<int> vehicles;  // Front first.
    std::vector<int> expected;  // Cleared to enter from a junction, in the order they will arrive.
    int lastCleared = 0;        // Step at which a vehicle was last cleared to leave.
  };
  struct LinkState {
    double count = 0, speedSum = 0;  // Smoothed over time.
    double time = 0;                 // Expected seconds to drive it.
  };
  struct Gate {
    int link = 0;
    std::deque<int> waiting;  // Trips.
  };

  void createTrips();
  void enterVehicles();
  void changeLanes();
  bool leadsOn(int lane, const std::vector<int>& route) const;
  bool changeLane(int id, int other);
  void clearVehicles();
  void clearJunction(int node);
  void withdrawClearances(int link);
  bool tryClear(int id);
  bool conflictFree(int id, const Turn& turn) const;
  bool mustGiveWay(const Vehicle& vehicle, const Turn& turn) const;
  void leaveWrongLane(int id);
  void takeMissedTurn(int id);
  void accelerate();
  double acceleration(int id, int leader) const;
  template <class Visit>
  void visitDeparted(int lane, int turn, double x, Visit visit) const;
  void move();
  void enterJunction(int id);
  void enterLane(int id);
  static double expectedTime(const Link& link, const LinkState& state);
  void measureLinks();
  void planRoutes();
  void updateRoutes(int destination);
  void reconsiderRoutes();
  void findGridlock();

  bool hasSpace(int lane, int more) const;
  bool hasSpace(int lane) const;
  int waitingBeside(int lane) const;
  bool ringFull(int node, int toLane) const;
  int towards(int lane, int nextLink) const;
  double roomToLeave(const Vehicle& vehicle, int lane, double x) const;
  double toLine(const Vehicle& vehicle) const { return network_.lanes[vehicle.lane].path.length - vehicle.x; }
  int destinationOf(const Vehicle& vehicle) const { return demandDestination_[trips_[vehicle.trip].demand]; }
  std::vector<int> bestRoute(int link, int destination) const;
  double turnTime(int turn) const { return network_.turns[turn].path.length / network_.turns[turn].speed; }
  double along(const Vehicle& vehicle, int turn) const;
  void leaveJunction(int id);
  void arrive(int id);
  bool every(double seconds, int offset = 0) const;

  Network network_;
  std::vector<Demand> demand_;
  double dt_, demandEnd_;
  int steps_ = 0;

  uint64_t random_;
  int tripBlock_ = 0;
  size_t nextTrip_ = 0;
  std::vector<double> tripRemainder_;

  std::vector<Trip> trips_;
  std::vector<Vehicle> vehicles_;
  std::vector<int> freeSlots_;
  std::vector<LaneState> lanes_;
  std::vector<LinkState> links_;
  std::vector<std::vector<int>> inJunction_;  // For each node: cleared vehicles until their tail is out.
  std::vector<Gate> gates_;
  std::vector<int> demandGate_, demandDestination_;
  std::vector<int> destinationLink_;
  std::vector<std::vector<double>> cost_;  // [destination][link]: seconds after the end of the link.
  std::vector<std::vector<int>> next_;     // [destination][link]: link to take next, or -1.
  std::vector<double> emptyRoadTime_;
  std::vector<std::vector<int>> turnsInto_;  // For each link.
  std::vector<char> blocked_;
  double ringSince_ = -1;
  Counts counts_;
};

}  // namespace traffic
