#include "traffic.hpp"

#include <algorithm>
#include <cmath>
#include <cstring>
#include <functional>
#include <limits>
#include <queue>
#include <tuple>
#include <utility>

namespace traffic {
namespace {

// Intelligent Driver Model.
constexpr double kHeadway = 1.0;       // Seconds kept to the vehicle ahead.
constexpr double kMinGap = 2.0;        // Metres kept when stopped.
constexpr double kAcceleration = 1.8;  // m/s²
constexpr double kBraking = 2.5;       // Comfortable, m/s²
constexpr double kMaxBraking = 8.0;
const double kSpeedDifferenceScale = 2 * std::sqrt(kAcceleration * kBraking);

// Lane changes (simplified MOBIL).
constexpr double kPoliteness = 0.2;
constexpr double kChangeGain = 0.3;     // m/s²
constexpr double kSafeBraking = 3.0;    // Most a change may ask of anyone.
constexpr double kForcedBraking = 4.0;  // The same, when the driver needs the other lane.
constexpr double kChangeInterval = 5.0;

// Junctions.
constexpr double kStopBeforeLine = 1.0;
constexpr double kGiveWayGap =
    5.0;  // Seconds until the next vehicle with priority arrives. Gives gaps of 6 to 7 s.
constexpr double kRingGap = 4.2;           // The same for a car going round a roundabout, which is slower.
constexpr double kLightBraking = 4.0;      // Drivers who can stop for amber at this rate do.
constexpr double kAmber = 4, kAllRed = 1;  // Enough amber for 90 km/h.
constexpr double kMissedTurnWait = 10;

// Routes.
constexpr double kReconsiderShare = 0.3;
constexpr double kReconsiderGain =
    0.8;  // Change only if the new route takes less than this share of the time.
constexpr double kReconsiderInterval = 60;
constexpr double kRouteInterval = 15;
constexpr double kMeasureInterval = 5;
constexpr double kSmoothing = 0.1;

constexpr double kTripBlock = 300;
constexpr double kNever = std::numeric_limits<double>::infinity();

double nextRandom(uint64_t& state) {  // SplitMix64, 0 <= result < 1.
  uint64_t z = state += 0x9e3779b97f4a7c15ULL;
  z = (z ^ (z >> 30)) * 0xbf58476d1ce4e5b9ULL;
  z = (z ^ (z >> 27)) * 0x94d049bb133111ebULL;
  return static_cast<double>((z ^ (z >> 31)) >> 11) / 9007199254740992.0;
}

// The braking part of the Intelligent Driver Model.
double followTerm(double v, double gap, double leaderSpeed) {
  const double wanted = kMinGap + std::max(0.0, v * kHeadway + v * (v - leaderSpeed) / kSpeedDifferenceScale);
  const double ratio = wanted / std::max(gap, 0.1);
  return kAcceleration * ratio * ratio;
}

double freeAcceleration(double v, double wantedSpeed) {
  const double r = v / wantedSpeed;
  return std::max(kAcceleration * (1 - r * r * r * r), -kSafeBraking);
}

// How far ahead a driver starts to deal with the next junction: the distance to stop there comfortably.
double lookAhead(double v) { return kMinGap + v * kHeadway + v * v / kSpeedDifferenceScale; }

void eraseValue(std::vector<int>& list, int value) {
  list.erase(std::remove(list.begin(), list.end(), value), list.end());
}

}  // namespace

Traffic::Traffic(const Scenario& scenario, double step, double demandEnd)
    : network_(scenario.network),
      demand_(scenario.demand),
      dt_(step),
      demandEnd_(demandEnd),
      random_(scenario.seed),
      tripRemainder_(scenario.demand.size(), 0.5),
      lanes_(network_.lanes.size()),
      inJunction_(network_.nodes.size()),
      blocked_(network_.links.size(), 0) {
  for (const Demand& d : demand_) {
    const int in = network_.junctions[d.to].approaches[0];
    const int out = network_.junctions[d.from].approaches[0] ^ 1;
    const auto destination = std::find(destinationLink_.begin(), destinationLink_.end(), in);
    demandDestination_.push_back(static_cast<int>(destination - destinationLink_.begin()));
    if (destination == destinationLink_.end()) destinationLink_.push_back(in);
    const auto gate =
        std::find_if(gates_.begin(), gates_.end(), [&](const Gate& g) { return g.link == out; });
    demandGate_.push_back(static_cast<int>(gate - gates_.begin()));
    if (gate == gates_.end()) gates_.push_back({out, {}});
  }
  cost_.resize(destinationLink_.size());
  next_.resize(destinationLink_.size());
  planRoutes();
}

// For roads without traffic.
void Traffic::planRoutes() {
  links_.assign(network_.links.size(), {});
  for (size_t l = 0; l < links_.size(); l++)
    links_[l].time = network_.links[l].length / network_.links[l].speed;
  turnsInto_.assign(links_.size(), {});
  for (size_t t = 0; t < network_.turns.size(); t++)
    turnsInto_[network_.turns[t].toLink].push_back(static_cast<int>(t));
  for (size_t d = 0; d < cost_.size(); d++) updateRoutes(static_cast<int>(d));
  emptyRoadTime_.clear();
  for (size_t i = 0; i < demand_.size(); i++) {
    const int link = gates_[demandGate_[i]].link;
    const double seconds = links_[link].time + cost_[demandDestination_[i]][link];
    emptyRoadTime_.push_back(seconds < kNever ? seconds : -1);
  }
}

bool Traffic::every(double seconds, int offset) const {
  return (steps_ + offset) % std::max(1, static_cast<int>(seconds / dt_ + 0.5)) == 0;
}

void Traffic::run(int steps) {
  for (int i = 0; i < steps; i++) {
    createTrips();
    enterVehicles();
    changeLanes();
    clearVehicles();
    accelerate();
    move();
    if (every(kMeasureInterval)) measureLinks();
    for (size_t d = 0; d < cost_.size(); d++)  // Spread out, so that no step has to do them all.
      if (every(kRouteInterval, static_cast<int>(d))) updateRoutes(static_cast<int>(d));
    reconsiderRoutes();
    if (every(kMeasureInterval)) findGridlock();
    steps_++;
  }
}

// ---------------------------------------------------------------- Trips

// Each five-minute block has exactly its share of trips, at random moments.
void Traffic::createTrips() {
  while (tripBlock_ * kTripBlock <= time() && tripBlock_ * kTripBlock < demandEnd_) {
    const size_t first = trips_.size();
    for (size_t d = 0; d < demand_.size(); d++) {
      tripRemainder_[d] += demand_[d].perHour * kTripBlock / 3600;
      for (; tripRemainder_[d] >= 1; tripRemainder_[d] -= 1) {
        Trip trip;
        trip.demand = static_cast<int>(d);
        trip.due = (tripBlock_ + nextRandom(random_)) * kTripBlock;
        trip.reconsiders = nextRandom(random_) < kReconsiderShare;
        if (trip.due < demandEnd_) trips_.push_back(trip);
      }
    }
    std::sort(
        trips_.begin() + static_cast<std::ptrdiff_t>(first), trips_.end(),
        [](const Trip& a, const Trip& b) { return std::tie(a.due, a.demand) < std::tie(b.due, b.demand); });
    tripBlock_++;
  }
  for (; nextTrip_ < trips_.size() && trips_[nextTrip_].due <= time(); nextTrip_++) {
    gates_[demandGate_[trips_[nextTrip_].demand]].waiting.push_back(static_cast<int>(nextTrip_));
    counts_.due++;
  }
}

void Traffic::enterVehicles() {
  for (Gate& gate : gates_) {
    while (!gate.waiting.empty()) {
      const int trip = gate.waiting.front();
      const int destination = demandDestination_[trips_[trip].demand];
      if (cost_[destination][gate.link] == kNever) {
        gate.waiting.pop_front();
        counts_.stranded++;
        continue;
      }
      const Link& link = network_.links[gate.link];
      const std::vector<int> route = bestRoute(gate.link, destination);
      int best = -1;
      double bestGap = kMinGap + 1;
      for (int lane = link.firstLane; lane < link.firstLane + link.lanes; lane++) {
        if (route.size() > 1 && !network_.serves(lane, route[1])) continue;
        const auto& list = lanes_[lane].vehicles;
        const double gap = list.empty() ? link.length : vehicles_[list.back()].x - kVehicleLength;
        if (gap >= bestGap && (best < 0 || gap > bestGap)) best = lane, bestGap = gap;
      }
      if (best < 0) break;
      int id = static_cast<int>(vehicles_.size());
      if (freeSlots_.empty()) {
        vehicles_.emplace_back();
      } else {
        id = freeSlots_.back();
        freeSlots_.pop_back();
      }
      Vehicle& vehicle = vehicles_[id];
      vehicle = {};
      vehicle.trip = trip;
      vehicle.lane = best;
      vehicle.route = route;
      vehicle.v = link.speed;
      // On a short road, slow enough to stop at its end. This is lookAhead() solved for the speed.
      if (route.size() > 1) {
        const double t = kHeadway, room = std::max(0.0, link.length - kMinGap);
        vehicle.v = std::min(
            vehicle.v, (std::sqrt(t * t + 4 * room / kSpeedDifferenceScale) - t) * kSpeedDifferenceScale / 2);
      }
      auto& list = lanes_[best].vehicles;
      if (!list.empty()) {
        const double ahead = vehicles_[list.back()].v, room = bestGap - kMinGap;
        vehicle.v = std::min({vehicle.v, room / kHeadway, std::sqrt(ahead * ahead + 2 * kBraking * room)});
      }
      list.push_back(id);
      trips_[trip].entered = time();
      counts_.entered++;
      gate.waiting.pop_front();
    }
  }
}

// ---------------------------------------------------------------- Lane changes

void Traffic::changeLanes() {
  const int second = std::max(1, static_cast<int>(1 / dt_ + 0.5));  // Everyone looks once a second.
  for (size_t id = 0; id < vehicles_.size(); id++) {
    const Vehicle& v = vehicles_[id];
    if ((steps_ + v.trip) % second != 0 || v.trip < 0 || v.lane < 0 || v.turn >= 0 || v.leaving >= 0)
      continue;
    const Link& link = network_.links[v.route[0]];
    if (link.lanes < 2) continue;
    if (v.route.size() > 1) {
      if (const int side = towards(v.lane, v.route[1]); side != 0) {
        changeLane(static_cast<int>(id), v.lane + side);
        continue;
      }
    }
    for (const int other : {v.lane - 1, v.lane + 1})
      if (other >= link.firstLane && other < link.firstLane + link.lanes &&
          changeLane(static_cast<int>(id), other))
        break;
  }
}

// Which way a driver has to change lanes to get to the nearest one that leads to a road: -1, 1, or 0 if this
// one does, or none.
int Traffic::towards(int lane, int nextLink) const {
  if (network_.serves(lane, nextLink)) return 0;
  const Link& link = network_.links[network_.lanes[lane].link];
  for (int away = 1; away < link.lanes; away++)
    for (const int side : {-1, 1})
      if (const int other = lane + side * away;
          other >= link.firstLane && other < link.firstLane + link.lanes && network_.serves(other, nextLink))
        return side;
  return 0;
}

// Whether a lane on the first road of a route goes the right way at the next two junctions. Drivers who only
// sort themselves out on the last road cut in there, and hold everyone up.
bool Traffic::leadsOn(int lane, const std::vector<int>& route) const {
  if (route.size() < 2) return true;
  const auto& turns = network_.lanes[lane].turns;
  return std::any_of(turns.begin(), turns.end(), [&](int t) {
    return network_.turns[t].toLink == route[1] &&
           (route.size() < 3 || network_.serves(network_.turns[t].toLane, route[2]));
  });
}

// Returns whether the driver changed to the lane beside.
bool Traffic::changeLane(int id, int other) {
  Vehicle& me = vehicles_[id];
  const bool last = me.route.size() == 1;
  const bool forced = !last && !network_.serves(me.lane, me.route[1]);
  if (!last && !forced && !network_.serves(other, me.route[1])) return false;
  const bool early = !forced && leadsOn(other, me.route) && !leadsOn(me.lane, me.route);
  if (!forced && !early && (steps_ < me.laneChangeAfter || !leadsOn(other, me.route))) return false;
  auto& from = lanes_[me.lane].vehicles;
  auto& to = lanes_[other].vehicles;
  const auto& expected = lanes_[other].expected;
  if (!expected.empty() && !hasSpace(other, 1))
    return false;  // That space is promised to someone in the junction.

  const auto mine = std::find(from.begin(), from.end(), id);
  const auto place = std::find_if(to.begin(), to.end(), [&](int o) { return vehicles_[o].x <= me.x; });
  const double limit = forced ? kForcedBraking : kSafeBraking;
  const double line = toLine(me);
  auto term = [&](int lane, const Vehicle* leader) {
    if (leader) return followTerm(me.v, leader->x - kVehicleLength - me.x, leader->v);
    double worst =
        !last && line < lookAhead(me.v) ? followTerm(me.v, line + kMinGap - kStopBeforeLine, 0) : 0;
    visitDeparted(lane, -1, -line,
                  [&](double gap, double speed) { worst = std::max(worst, followTerm(me.v, gap, speed)); });
    return worst;
  };
  const Vehicle* newLeader = place == to.begin() ? nullptr : &vehicles_[*(place - 1)];
  const double newTerm = term(other, newLeader);
  if (newTerm > limit + kAcceleration) return false;

  double followerLoss = 0;
  if (place != to.end() || !expected.empty()) {
    const Vehicle& follower = vehicles_[place != to.end() ? *place : expected.front()];
    if (place != to.end() && follower.turn >= 0)
      return false;  // Already cleared to pass the junction before me.
    const double followerX = place != to.end()
                                 ? follower.x
                                 : along(follower, follower.turn) - network_.turns[follower.turn].path.length;
    const double gap = me.x - kVehicleLength - followerX;
    const double after = followTerm(follower.v, gap, me.v);
    if (after > limit + kAcceleration) return false;
    const double before =
        newLeader ? followTerm(follower.v, newLeader->x - kVehicleLength - followerX, newLeader->v) : 0;
    followerLoss = std::max(0.0, after - before);
  }
  const double oldTerm = term(me.lane, mine == from.begin() ? nullptr : &vehicles_[*(mine - 1)]);
  if (!forced && !early && oldTerm - newTerm - kPoliteness * followerLoss < kChangeGain) return false;

  to.insert(place, id);
  from.erase(mine);
  me.lane = other;
  me.waitingSteps = 0;
  me.laneChangeAfter = steps_ + static_cast<int>(kChangeInterval / dt_);
  return true;
}

// ---------------------------------------------------------------- Junctions
//
// A vehicle needs clearance to pass the stop line. It is given only if the road beyond has space for it and
// for everyone cleared before it, and every crossing path is free. A cleared vehicle therefore waits only for
// vehicles cleared earlier, so nobody can get stuck inside a junction.

Light Traffic::light(int turnId) const {
  const Turn& turn = network_.turns[turnId];
  const auto& stages = network_.junctions[turn.node].stages;
  if (stages.empty()) return Light::kGreen;
  auto steps = [&](double seconds) { return static_cast<int>(seconds / dt_ + 0.5); };
  const int amber = steps(kAmber), clearing = amber + steps(kAllRed);
  int cycle = 0;
  for (const Stage& stage : stages) cycle += steps(stage.green) + clearing;
  int now = steps_ % cycle;
  for (const Stage& stage : stages) {
    const int length = steps(stage.green);
    if (now >= length + clearing) {
      now -= length + clearing;
      continue;
    }
    const bool mine =
        (turn.fromLink == stage.first || turn.fromLink == stage.second) && (turn.left || !stage.leftOnly);
    if (!mine || now >= length + amber) return Light::kRed;
    return now < length ? Light::kGreen : Light::kAmber;
  }
  return Light::kRed;
}

bool Traffic::hasSpace(int lane, int more) const {
  const size_t count = lanes_[lane].vehicles.size() + lanes_[lane].expected.size() + more;
  return static_cast<double>(count) * kVehicleSpace <= network_.lanes[lane].path.length;
}

// For one more vehicle from a junction. The space someone beside needs is not given away.
bool Traffic::hasSpace(int lane) const { return hasSpace(lane, waitingBeside(lane) >= 0 ? 2 : 1); }

// The driver who is first in line in the lane beside this one and can only go on from this one, or -1.
int Traffic::waitingBeside(int lane) const {
  const Link& link = network_.links[network_.lanes[lane].link];
  for (const int beside : {lane - 1, lane + 1}) {
    if (beside < link.firstLane || beside >= link.firstLane + link.lanes) continue;
    if (lanes_[beside].vehicles.empty()) continue;
    const int id = lanes_[beside].vehicles.front();
    const Vehicle& vehicle = vehicles_[id];
    if (vehicle.turn >= 0 || vehicle.v > 0.1 || toLine(vehicle) > 5 || vehicle.route.size() < 2) continue;
    if (beside + towards(beside, vehicle.route[1]) == lane) return id;
  }
  return -1;
}

// Whether one more car from outside could fill a roundabout so that nobody in it can move. One free space is
// enough: the cars behind it move up one after the other.
bool Traffic::ringFull(int node, int toLane) const {
  const int ring = network_.junctions[node].ring;
  if (ring < 0) return false;
  const auto& all = network_.rings[ring];
  if (std::find(all.begin(), all.end(), toLane) == all.end()) return false;
  int space = 0;
  for (int lane : all)
    space += static_cast<int>(network_.lanes[lane].path.length / kVehicleSpace) -
             static_cast<int>(lanes_[lane].vehicles.size() + lanes_[lane].expected.size());
  return space < 2;
}

// Distance to the tail of a driver waiting beside `lane` whom this one lets in, or a negative number. x: its
// front bumper along the lane, negative before it. The first driver who can comfortably stop behind that tail
// does so, which opens a gap in even the steadiest stream.
double Traffic::roomToLeave(const Vehicle& vehicle, int lane, double x) const {
  const int waiting = waitingBeside(lane);
  if (waiting < 0) return -1;
  // Everyone cleared to enter this lane must still fit behind.
  if (!lanes_[lane].expected.empty() && !hasSpace(lane, 1)) return -1;
  const double gap = vehicles_[waiting].x - kVehicleLength - x;
  return gap > 0 && followTerm(vehicle.v, gap, 0) <= kForcedBraking ? gap : -1;
}

// Front bumper relative to the start of a turn that the vehicle is making, has left or is cleared to make.
double Traffic::along(const Vehicle& vehicle, int turn) const {
  if (vehicle.lane < 0) return vehicle.x;
  if (vehicle.leaving == turn) return network_.turns[turn].path.length + vehicle.x;
  return -toLine(vehicle);
}

void Traffic::clearVehicles() {
  for (size_t node = 0; node < network_.nodes.size(); node++) clearJunction(static_cast<int>(node));
}

void Traffic::clearJunction(int node) {
  std::vector<std::tuple<int, int, int, int>> candidates;  // Rank, last clearance, lane, vehicle.
  for (int link : network_.junctions[node].approaches) {
    if (blocked_[link] || !network_.junctions[node].stages.empty()) withdrawClearances(link);
    for (int lane = network_.links[link].firstLane;
         lane < network_.links[link].firstLane + network_.links[link].lanes; lane++) {
      const auto& list = lanes_[lane].vehicles;
      const auto next =
          std::find_if(list.begin(), list.end(), [&](int id) { return vehicles_[id].turn < 0; });
      if (next == list.end()) continue;
      const Vehicle& vehicle = vehicles_[*next];
      if (vehicle.route.size() < 2 || toLine(vehicle) > lookAhead(vehicle.v)) continue;
      if (roomToLeave(vehicle, vehicle.lane, vehicle.x) >= 0) continue;
      const auto& turns = network_.lanes[lane].turns;
      const auto turn = std::find_if(turns.begin(), turns.end(),
                                     [&](int t) { return network_.turns[t].toLink == vehicle.route[1]; });
      if (turn == turns.end())
        leaveWrongLane(*next);
      else if (!blocked_[link] && light(*turn) == Light::kGreen)
        candidates.emplace_back(network_.turns[*turn].rank, lanes_[lane].lastCleared, lane, *next);
    }
  }
  // Equal ranks go in turn: the lane that has waited longest comes first.
  std::sort(candidates.begin(), candidates.end());
  for (const auto& candidate : candidates) {
    if (tryClear(std::get<3>(candidate))) lanes_[std::get<2>(candidate)].lastCleared = steps_;
  }
}

// The light is no longer green, or the road is blocked: everyone who can still stop does.
void Traffic::withdrawClearances(int link) {
  for (int lane = network_.links[link].firstLane;
       lane < network_.links[link].firstLane + network_.links[link].lanes; lane++) {
    bool stopping = false;
    for (int id : lanes_[lane].vehicles) {
      Vehicle& vehicle = vehicles_[id];
      if (vehicle.turn < 0) break;
      const bool canStop = vehicle.v * vehicle.v / (2 * kLightBraking) < toLine(vehicle);
      stopping = stopping || (canStop && (blocked_[link] || light(vehicle.turn) != Light::kGreen));
      if (!stopping) continue;
      eraseValue(lanes_[network_.turns[vehicle.turn].toLane].expected, id);
      eraseValue(inJunction_[network_.links[link].to], id);
      vehicle.turn = -1;
    }
  }
}

bool Traffic::tryClear(int id) {
  Vehicle& vehicle = vehicles_[id];
  int best = -1;
  std::pair<bool, size_t> bestScore;
  for (int t : network_.lanes[vehicle.lane].turns) {
    const Turn& turn = network_.turns[t];
    if (turn.toLink != vehicle.route[1] || !hasSpace(turn.toLane)) continue;
    if (network_.roads[turn.fromLink / 2].ring < 0 && ringFull(turn.node, turn.toLane)) continue;
    // Prefer the lane that goes the right way after that, then the emptier one.
    const LaneState& lane = lanes_[turn.toLane];
    const std::pair<bool, size_t> score = {
        vehicle.route.size() > 2 && !network_.serves(turn.toLane, vehicle.route[2]),
        lane.vehicles.size() + lane.expected.size()};
    if (best >= 0 && score >= bestScore) continue;
    if (!conflictFree(id, turn) || mustGiveWay(vehicle, turn)) continue;
    best = t;
    bestScore = score;
  }
  if (best < 0) return false;
  vehicle.turn = best;
  vehicle.waitingSteps = 0;
  lanes_[network_.turns[best].toLane].expected.push_back(id);
  inJunction_[network_.turns[best].node].push_back(id);
  return true;
}

bool Traffic::conflictFree(int id, const Turn& turn) const {
  const Junction& junction = network_.junctions[turn.node];
  const Vehicle& me = vehicles_[id];
  const double remaining = toLine(me) + turn.path.length;
  for (int otherId : inJunction_[turn.node]) {
    const Vehicle& other = vehicles_[otherId];
    const int otherTurnId =
        other.leaving >= 0 && network_.turns[other.leaving].node == turn.node ? other.leaving : other.turn;
    const Turn& otherTurn = network_.turns[otherTurnId];
    if (otherTurn.fromLane == turn.fromLane) continue;  // It is ahead of me in my lane: I follow it.
    const double tail = along(other, otherTurnId) - kVehicleLength;
    if (otherTurn.toLane == turn.toLane) {
      // It goes first and I follow it into the lane, so it must already be ahead of me.
      const double gap = remaining - otherTurn.path.length + tail;
      if (gap < kMinGap || followTerm(me.v, gap, other.v) > kForcedBraking + kAcceleration) return false;
    } else {
      const double end =
          junction.conflictEnd[turn.indexInNode * junction.turns.size() + otherTurn.indexInNode];
      if (end >= 0 && tail < end) return false;
    }
  }
  return true;
}

// shortcut: looks at the road next to the junction only, so where that is shorter than about 90 m a priority
// vehicle can appear late and has to brake. Upgrade if short blocks play badly.
bool Traffic::mustGiveWay(const Vehicle& vehicle, const Turn& turn) const {
  const Junction& junction = network_.junctions[turn.node];
  const double needed = junction.ring < 0 ? kGiveWayGap : kRingGap;
  for (int t : junction.turns) {
    const Turn& other = network_.turns[t];
    if (other.rank >= turn.rank || other.fromLane == vehicle.lane) continue;
    const size_t pair = turn.indexInNode * junction.turns.size() + other.indexInNode;
    if (junction.conflictEnd[pair] < 0 || light(t) != Light::kGreen) continue;
    for (int id : lanes_[other.fromLane].vehicles) {
      const Vehicle& coming = vehicles_[id];
      const double distance = toLine(coming) + junction.conflictStart[pair];
      if (distance > needed * network_.links[other.fromLink].speed) break;
      if (coming.turn >= 0 || coming.route.size() < 2 || coming.route[1] != other.toLink) continue;
      if (coming.v < 1) continue;  // It is waiting too.
      if (distance < needed * coming.v) return true;
    }
  }
  return false;
}

// First in a lane that does not go the right way. If the first driver in the other lane has the same problem,
// they trade places: neither could ever move otherwise.
void Traffic::leaveWrongLane(int id) {
  Vehicle& me = vehicles_[id];
  if (me.v > 0.1 || toLine(me) > 5) return;
  const Link& link = network_.links[me.route[0]];
  for (int lane = link.firstLane; lane < link.firstLane + link.lanes; lane++) {
    if (lane == me.lane || lanes_[lane].vehicles.empty() || !network_.serves(lane, me.route[1])) continue;
    Vehicle& other = vehicles_[lanes_[lane].vehicles.front()];
    if (other.v > 0.1 || toLine(other) > 5 || other.turn >= 0 || other.leaving >= 0 || me.leaving >= 0 ||
        other.route.size() < 2 || network_.serves(lane, other.route[1]) ||
        !network_.serves(me.lane, other.route[1]))
      continue;
    std::swap(lanes_[lane].vehicles.front(), lanes_[me.lane].vehicles.front());
    std::swap(me.lane, other.lane);
    std::swap(me.x, other.x);
    me.waitingSteps = other.waitingSteps = 0;
    return;
  }
  takeMissedTurn(id);
}

// A driver who never got into the right lane takes another turn instead of holding everyone up.
void Traffic::takeMissedTurn(int id) {
  Vehicle& vehicle = vehicles_[id];
  if (++vehicle.waitingSteps * dt_ < kMissedTurnWait) return;
  const int destination = destinationOf(vehicle);
  int best = -1;
  double bestCost = kNever;
  for (int t : network_.lanes[vehicle.lane].turns) {
    const int link = network_.turns[t].toLink;
    const double cost = turnTime(t) + links_[link].time + cost_[destination][link];
    if (cost < bestCost) best = link, bestCost = cost;
  }
  if (best < 0) return;
  const int current = vehicle.route[0];
  vehicle.route = bestRoute(best, destination);
  vehicle.route.insert(vehicle.route.begin(), current);
  vehicle.waitingSteps = 0;
}

// ---------------------------------------------------------------- Driving

void Traffic::accelerate() {
  for (const LaneState& lane : lanes_) {
    int leader = -1;
    for (int id : lane.vehicles) {
      vehicles_[id].a = acceleration(id, leader);
      leader = id;
    }
  }
  for (const auto& list : inJunction_)
    for (int id : list)
      if (vehicles_[id].lane < 0) vehicles_[id].a = acceleration(id, -1);
}

// Visits the vehicles that left a lane for the junction and still have their tail where they share the path
// of `turn`, or in the lane itself if turn is -1. x: my position, relative to the start of the junction.
template <class Visit>
void Traffic::visitDeparted(int lane, int turn, double x, Visit visit) const {
  const int node = network_.links[network_.lanes[lane].link].to;
  const Junction& junction = network_.junctions[node];
  for (int id : inJunction_[node]) {
    const Vehicle& other = vehicles_[id];
    if (other.lane == lane) continue;  // Cleared, but still in the lane.
    const int otherTurn =
        other.leaving >= 0 && network_.turns[other.leaving].node == node ? other.leaving : other.turn;
    if (network_.turns[otherTurn].fromLane != lane) continue;
    const double front = along(other, otherTurn);
    if (front < 0 || front <= x) continue;
    double shared = 0;
    if (turn == otherTurn)
      shared = kNever;
    else if (turn >= 0)
      shared = std::max(0.0, junction.conflictEnd[network_.turns[turn].indexInNode * junction.turns.size() +
                                                  network_.turns[otherTurn].indexInNode]);
    if (front - kVehicleLength < shared) visit(front - kVehicleLength - x, other.v);
  }
}

double Traffic::acceleration(int id, int leader) const {
  const Vehicle& me = vehicles_[id];
  double wantedSpeed = network_.links[me.route[0]].speed;
  double braking = 0;
  auto follow = [&](double gap, double speed) { braking = std::max(braking, followTerm(me.v, gap, speed)); };
  auto stopAt = [&](double distance) {
    if (distance < lookAhead(me.v)) follow(distance + kMinGap - kStopBeforeLine, 0);
  };

  const size_t left =
      me.route.size() - (me.lane >= 0 && me.turn >= 0 ? 1 : 0);  // Links from the next one on.
  if (me.lane >= 0) {
    const double line = toLine(me);
    if (leader >= 0) {
      follow(vehicles_[leader].x - kVehicleLength - me.x, vehicles_[leader].v);
    } else {
      visitDeparted(me.lane, me.turn, -line, follow);
    }
    if (me.turn < 0) {
      if (me.route.size() > 1 || blocked_[me.route[0]]) stopAt(line);
      if (const double room = roomToLeave(me, me.lane, me.x); room >= 0) follow(room, 0);
    } else {
      const double turnSpeed = network_.turns[me.turn].speed;
      wantedSpeed =
          std::min(wantedSpeed, std::sqrt(turnSpeed * turnSpeed + 2 * kBraking * std::max(0.0, line)));
    }
  } else {
    wantedSpeed = network_.turns[me.turn].speed;
    visitDeparted(network_.turns[me.turn].fromLane, me.turn, me.x, follow);
  }

  if (me.turn >= 0) {
    const Turn& turn = network_.turns[me.turn];
    const double remaining = turn.path.length - along(me, me.turn);
    const LaneState& target = lanes_[turn.toLane];
    const auto mine = std::find(target.expected.begin(), target.expected.end(), id);
    if (mine != target.expected.begin()) {
      const Vehicle& other = vehicles_[*(mine - 1)];
      const double otherRemaining = network_.turns[other.turn].path.length - along(other, other.turn);
      follow(remaining - otherRemaining - kVehicleLength, other.v);
    } else if (!target.vehicles.empty()) {
      const Vehicle& other = vehicles_[target.vehicles.back()];
      follow(remaining + other.x - kVehicleLength, other.v);
    }
    if (const double room = roomToLeave(me, turn.toLane, -remaining); room >= 0) follow(room, 0);
    if (left > 1 || blocked_[turn.toLink]) stopAt(remaining + network_.lanes[turn.toLane].path.length);
  }
  return std::max(freeAcceleration(me.v, wantedSpeed) - braking, -kMaxBraking);
}

void Traffic::move() {
  for (Vehicle& vehicle : vehicles_) {
    if (vehicle.trip < 0) continue;
    const double speed = vehicle.v + vehicle.a * dt_;
    if (speed < 0) {
      vehicle.x -= vehicle.v * vehicle.v / (2 * vehicle.a);
      vehicle.v = 0;
    } else {
      vehicle.x += (vehicle.v + speed) / 2 * dt_;
      vehicle.v = speed;
    }
  }
  for (size_t l = 0; l < lanes_.size(); l++) {
    const auto& list = lanes_[l].vehicles;
    while (!list.empty() && toLine(vehicles_[list.front()]) <= 0) {
      const int id = list.front();
      Vehicle& vehicle = vehicles_[id];
      if (vehicle.route.size() == 1) {  // Even if just blocked: then it was too close to stop.
        arrive(id);
      } else if (vehicle.turn >= 0) {
        enterJunction(id);
      } else {
        // Cannot happen while the braking rules hold. The tests fail if it does.
        vehicle.x = network_.lanes[l].path.length;
        vehicle.v = 0;
        break;
      }
    }
  }
  for (LaneState& lane : lanes_) {
    while (!lane.expected.empty()) {
      const int id = lane.expected.front();
      const Vehicle& vehicle = vehicles_[id];
      if (vehicle.lane >= 0 || vehicle.x < network_.turns[vehicle.turn].path.length) break;
      enterLane(id);
    }
  }
  for (size_t id = 0; id < vehicles_.size(); id++)
    if (vehicles_[id].leaving >= 0 && vehicles_[id].x >= kVehicleLength) leaveJunction(static_cast<int>(id));
}

void Traffic::enterJunction(int id) {
  Vehicle& vehicle = vehicles_[id];
  if (vehicle.leaving >= 0) leaveJunction(id);
  LaneState& lane = lanes_[vehicle.lane];
  vehicle.x = -toLine(vehicle);
  lane.vehicles.erase(lane.vehicles.begin());
  vehicle.lane = -1;
  vehicle.route.erase(vehicle.route.begin());
}

void Traffic::enterLane(int id) {
  Vehicle& vehicle = vehicles_[id];
  const Turn& turn = network_.turns[vehicle.turn];
  LaneState& lane = lanes_[turn.toLane];
  lane.expected.erase(lane.expected.begin());
  lane.vehicles.push_back(id);
  vehicle.x -= turn.path.length;
  vehicle.lane = turn.toLane;
  vehicle.leaving = vehicle.turn;
  vehicle.turn = -1;
}

void Traffic::leaveJunction(int id) {
  Vehicle& vehicle = vehicles_[id];
  const Turn& turn = network_.turns[vehicle.leaving];
  eraseValue(inJunction_[turn.node], id);
  vehicle.leaving = -1;
}

void Traffic::arrive(int id) {
  Vehicle& vehicle = vehicles_[id];
  if (vehicle.leaving >= 0) leaveJunction(id);
  // The moment it passed the end, which is a little before the end of this step.
  trips_[vehicle.trip].arrived = time() + dt_ + toLine(vehicle) / std::max(vehicle.v, 0.1);
  auto& list = lanes_[vehicle.lane].vehicles;
  list.erase(list.begin());
  vehicle = {};
  freeSlots_.push_back(id);
  counts_.arrived++;
}

// ---------------------------------------------------------------- Routes

// Half an imaginary vehicle at full speed keeps this finite and gives empty roads their free time.
double Traffic::expectedTime(const Link& link, const LinkState& state) {
  return link.length * (state.count + 0.5) / (state.speedSum + 0.5 * link.speed);
}

double Traffic::slowness(int link) const {
  const LinkState& state = links_[link];
  if (state.count <= 0) return 0;
  const double slow = 1 - state.speedSum / (state.count * network_.links[link].speed);
  return std::max(0.0, slow) * std::min(1.0, state.count);  // One car at a red light is no jam.
}

void Traffic::measureLinks() {
  for (size_t l = 0; l < links_.size(); l++) {
    const Link& link = network_.links[l];
    double count = 0, speedSum = 0;
    for (int lane = link.firstLane; lane < link.firstLane + link.lanes; lane++) {
      for (int id : lanes_[lane].vehicles) {
        count += 1;
        speedSum += vehicles_[id].v;
      }
    }
    LinkState& state = links_[l];
    state.count += kSmoothing * (count - state.count);
    state.speedSum += kSmoothing * (speedSum - state.speedSum);
    state.time = expectedTime(link, state);
  }
}

void Traffic::updateRoutes(int destination) {
  auto& cost = cost_[destination];
  auto& next = next_[destination];
  cost.assign(links_.size(), kNever);
  next.assign(links_.size(), -1);
  using Entry = std::pair<double, int>;
  std::priority_queue<Entry, std::vector<Entry>, std::greater<>> open;
  cost[destinationLink_[destination]] = 0;
  open.emplace(0, destinationLink_[destination]);
  while (!open.empty()) {
    const auto [atEnd, link] = open.top();
    open.pop();
    if (atEnd > cost[link]) continue;
    for (int t : turnsInto_[link]) {
      const Turn& turn = network_.turns[t];
      const double total = turnTime(t) + links_[link].time + atEnd;
      if (total >= cost[turn.fromLink]) continue;
      cost[turn.fromLink] = total;
      next[turn.fromLink] = link;
      open.emplace(total, turn.fromLink);
    }
  }
}

std::vector<int> Traffic::bestRoute(int link, int destination) const {
  std::vector<int> route = {link};
  while (next_[destination][route.back()] >= 0) route.push_back(next_[destination][route.back()]);
  return route;
}

void Traffic::reconsiderRoutes() {
  for (Vehicle& vehicle : vehicles_) {
    if (vehicle.trip < 0 || !trips_[vehicle.trip].reconsiders || !every(kReconsiderInterval, vehicle.trip))
      continue;
    if (vehicle.lane < 0 || vehicle.turn >= 0 || vehicle.route.size() < 2 || toLine(vehicle) < 50) continue;
    double current = 0;
    for (size_t i = 1; i < vehicle.route.size(); i++) {
      const auto& turns = network_.junctions[network_.links[vehicle.route[i]].from].turns;
      const auto turn = std::find_if(turns.begin(), turns.end(), [&](int t) {
        return network_.turns[t].fromLink == vehicle.route[i - 1] &&
               network_.turns[t].toLink == vehicle.route[i];
      });
      current += turnTime(*turn) + links_[vehicle.route[i]].time;
    }
    const int destination = destinationOf(vehicle);
    if (cost_[destination][vehicle.route[0]] < kReconsiderGain * current)
      vehicle.route = bestRoute(vehicle.route[0], destination);
  }
}

// A lane is stuck if its first vehicle finds no space beyond the junction and every lane it could use is
// stuck too. A first vehicle in the wrong lane is stuck if the lane beside it is. Whatever is left after
// removing the lanes that can still move contains a closed ring.
void Traffic::findGridlock() {
  std::vector<char> stuck(lanes_.size(), 0);
  auto options = [&](size_t lane, auto test) {
    const Vehicle& front = vehicles_[lanes_[lane].vehicles.front()];
    if (!network_.serves(static_cast<int>(lane), front.route[1])) {
      const Link& link = network_.links[front.route[0]];
      for (int beside = link.firstLane; beside < link.firstLane + link.lanes; beside++)
        if (beside != static_cast<int>(lane) && !test(beside, true)) return false;
      return true;
    }
    const auto& turns = network_.lanes[lane].turns;
    return std::all_of(turns.begin(), turns.end(), [&](int t) {
      return network_.turns[t].toLink != front.route[1] || test(network_.turns[t].toLane, false);
    });
  };
  for (size_t l = 0; l < lanes_.size(); l++) {
    if (lanes_[l].vehicles.empty() || blocked_[network_.lanes[l].link]) continue;
    const Vehicle& front = vehicles_[lanes_[l].vehicles.front()];
    stuck[l] = front.route.size() > 1 && front.turn < 0 && front.v < 0.5 &&
               options(l, [&](int to, bool beside) { return beside || !hasSpace(to); });
  }
  bool any = false;
  for (bool changed = true; changed;) {
    changed = any = false;
    for (size_t l = 0; l < lanes_.size(); l++) {
      if (!stuck[l]) continue;
      if (options(l, [&](int to, bool) { return stuck[to] != 0; }))
        any = true;
      else
        stuck[l] = 0, changed = true;
    }
  }
  if (!any)
    ringSince_ = -1;
  else if (ringSince_ < 0)
    ringSince_ = time();
}

// ---------------------------------------------------------------- Changed roads

namespace {

bool sameLink(const Network& a, int i, const Network& b, int j) {
  const Link &k = a.links[i], &m = b.links[j];
  if (k.lanes != m.lanes || k.speed != m.speed || k.length != m.length) return false;
  if (a.roads[i / 2].height != b.roads[j / 2].height) return false;
  if (k.lanes == 0) return b.links[j ^ 1].lanes > 0 && sameLink(a, i ^ 1, b, j ^ 1);
  for (int lane = 0; lane < k.lanes; lane++) {
    const auto &p = a.lanes[k.firstLane + lane].path.points, &q = b.lanes[m.firstLane + lane].path.points;
    if (!std::equal(p.begin(), p.end(), q.begin(), q.end(),
                    [](Vec2 u, Vec2 v) { return u.x == v.x && u.y == v.y; }))
      return false;
  }
  return true;
}

// The middle of the road, along a link.
Path middle(const Network& network, int link) {
  Path path = network.middles[link / 2];
  if (link % 2) std::reverse(path.points.begin(), path.points.end());
  return path;
}

struct Place {
  int link = -1;
  double x = 0;  // Below zero or beyond the end where a junction is now.
};

// Where a point of one network is in another, in which roads may have been split, joined or widened.
Place findPlace(const Network& from, int link, double x, const Network& to) {
  const Path path = middle(from, link);
  const Vec2 here = path.at(x / path.length);
  const Vec2 ahead = unit(path.at((x + 0.5) / path.length) - path.at((x - 0.5) / path.length));
  Place best;
  double nearest = 0.5;
  for (size_t r = 0; r < to.roads.size(); r++) {
    const Road& road = to.roads[r];
    if (road.height != from.roads[link / 2].height) continue;
    std::vector<Vec2> line = {to.nodes[road.a].position};
    line.insert(line.end(), road.via.begin(), road.via.end());
    line.push_back(to.nodes[road.b].position);
    double before = 0;
    for (size_t i = 1; i < line.size(); i++) {
      const Vec2 piece = line[i] - line[i - 1];
      const double length = norm(piece), along = dot(piece, ahead) / length;
      const double t = std::max(0.0, std::min(1.0, dot(here - line[i - 1], piece) / (length * length)));
      const double away = norm(line[i - 1] + piece * t - here);
      if (away < nearest && std::abs(along) > 0.5) {
        nearest = away;
        best.link = static_cast<int>(r) * 2 + (along < 0 ? 1 : 0);
        best.x = before + t * length;
      }
      before += length;
    }
    if (best.link < 0 || best.link / 2 != static_cast<int>(r)) continue;
    if (best.link % 2) best.x = before - best.x;
  }
  if (best.link >= 0)  // Lanes start some way from the middle of the junction.
    best.x -= norm(middle(to, best.link).points[0] - to.nodes[to.links[best.link].from].position);
  return best;
}

}  // namespace

// Vehicles on roads and junctions that stay exactly as they were notice nothing. The others are put in the
// same place on the changed road. Those in a changed junction move on to the start of the road they were
// taking.
void Traffic::changeRoads(const Network& next) {
  const Network old = std::exchange(network_, next);
  const std::vector<LaneState> oldLanes = std::exchange(lanes_, {});
  const std::vector<LinkState> oldLinks = links_;
  const std::vector<std::vector<int>> oldInJunction = std::exchange(inJunction_, {});
  const std::vector<char> oldBlocked = std::exchange(blocked_, {});
  lanes_.resize(network_.lanes.size());
  inJunction_.resize(network_.nodes.size());
  blocked_.resize(network_.links.size(), 0);
  ringSince_ = -1;

  // The new numbers of links and junctions that have not changed, or -1.
  std::vector<int> link(old.links.size(), -1), source(network_.links.size(), -1), node(old.nodes.size(), -1);
  for (size_t l = 0; l < link.size(); l++) {
    for (size_t m = 0; m < source.size() && link[l] < 0; m++) {
      if (!sameLink(old, static_cast<int>(l), network_, static_cast<int>(m))) continue;
      link[l] = static_cast<int>(m);
      source[m] = static_cast<int>(l);
      blocked_[m] = oldBlocked[l];
      for (int k = 0; k < old.links[l].lanes; k++)
        lanes_[network_.links[m].firstLane + k].lastCleared =
            oldLanes[old.links[l].firstLane + k].lastCleared;
    }
  }
  for (size_t n = 0; n < node.size(); n++) {
    const auto& in = old.junctions[n].approaches;
    if (in.empty() || link[in[0]] < 0) continue;
    const int same = network_.links[link[in[0]]].to;
    if (network_.junctions[same].approaches.size() == in.size() &&
        std::all_of(in.begin(), in.end(), [&](int l) {
          return link[l] >= 0 && link[l ^ 1] >= 0 && network_.links[link[l]].to == same;
        }))
      node[n] = same;
  }
  auto newLane = [&](int lane) {
    const int l = old.lanes[lane].link;
    return network_.links[link[l]].firstLane + lane - old.links[l].firstLane;
  };
  auto newTurn = [&](int turn) {
    if (turn < 0 || node[old.turns[turn].node] < 0) return -1;
    const int to = newLane(old.turns[turn].toLane);
    for (int t : network_.lanes[newLane(old.turns[turn].fromLane)].turns)
      if (network_.turns[t].toLane == to) return t;
    return -1;
  };

  // Routes, with the traffic seen so far.
  for (size_t i = 0; i < demand_.size(); i++) {
    gates_[demandGate_[i]].link = network_.junctions[demand_[i].from].approaches[0] ^ 1;
    destinationLink_[demandDestination_[i]] = network_.junctions[demand_[i].to].approaches[0];
  }
  planRoutes();
  std::vector<std::vector<std::pair<double, int>>> pieces(old.links.size());  // What each road is now.
  for (size_t m = 0; m < links_.size(); m++) {
    const Link& now = network_.links[m];
    Place place;
    place.link = source[m];
    if (source[m] < 0) place = findPlace(network_, static_cast<int>(m), now.length / 2, old);
    const int l = place.link;
    if (l < 0) continue;
    pieces[l].emplace_back(place.x, static_cast<int>(m));
    const double share = now.length / old.links[l].length;
    links_[m].count = oldLinks[l].count * share;
    links_[m].speedSum = oldLinks[l].speedSum * share;
    links_[m].time = expectedTime(now, links_[m]);
  }
  for (auto& list : pieces) std::sort(list.begin(), list.end());
  for (size_t d = 0; d < cost_.size(); d++) updateRoutes(static_cast<int>(d));

  // Completes a route with the roads that are now where the planned ones were. False if they do not connect.
  auto keepPlan = [&](const std::vector<int>& planned, std::vector<int>& route, int last) {
    std::vector<int> all;
    for (int l : planned)
      for (const auto& piece : pieces[l]) all.push_back(piece.second);
    const auto here = std::find(all.begin(), all.end(), route[0]);
    if (here != all.end()) all.erase(all.begin(), here + 1);
    all.insert(all.begin(), route[0]);
    for (size_t i = 1; i < all.size(); i++)
      if (!network_.leads(all[i - 1], all[i])) return false;
    if (all.back() != last) return false;
    route = all;
    return true;
  };
  auto strand = [&](int id) {
    vehicles_[id] = {};
    freeSlots_.push_back(id);
    counts_.entered--;
    counts_.stranded++;
  };
  std::vector<char> disturbed(lanes_.size(), 0);
  std::vector<double> order(vehicles_.size(), 0);  // Along the lane, also for vehicles still in the junction.
  for (int id = 0; id < static_cast<int>(vehicles_.size()); id++) {
    Vehicle& vehicle = vehicles_[id];
    if (vehicle.trip < 0) continue;
    const bool inLane = vehicle.lane >= 0;
    const std::vector<int> planned = std::exchange(vehicle.route, {});
    // A rule such as "no left turns" can take away the turn that a vehicle is making.
    const bool turnGone =
        (!inLane && newTurn(vehicle.turn) < 0) || (vehicle.leaving >= 0 && newTurn(vehicle.leaving) < 0);
    if (!turnGone && (inLane ? link[planned[0]] >= 0 : node[old.turns[vehicle.turn].node] >= 0)) {
      const bool cleared = inLane && vehicle.turn >= 0;
      if (inLane) vehicle.lane = newLane(vehicle.lane);
      vehicle.turn = newTurn(vehicle.turn);
      vehicle.leaving = newTurn(vehicle.leaving);
      vehicle.route = {link[planned[0]]};
      if (cleared && vehicle.turn < 0) disturbed[vehicle.lane] = 1;
      order[id] = vehicle.x;
    } else {
      const int lane = inLane ? vehicle.lane : old.turns[vehicle.turn].toLane;
      const Place place = findPlace(old, planned[0], inLane ? vehicle.x : 0, network_);
      if (place.link < 0 || network_.links[place.link].lanes == 0) {
        strand(id);
        continue;
      }
      const Link& road = network_.links[place.link];
      order[id] = place.x + (inLane ? 0 : vehicle.x - old.turns[vehicle.turn].path.length);
      vehicle.x = std::max(0.0, std::min(road.length - kStopBeforeLine, order[id]));
      vehicle.lane = road.firstLane + std::min(lane - old.links[planned[0]].firstLane, road.lanes - 1);
      vehicle.turn = vehicle.leaving = -1;
      vehicle.waitingSteps = 0;
      vehicle.route = {place.link};
      disturbed[vehicle.lane] = 1;
    }
    // Whoever can still drive as planned does.
    if (keepPlan(planned, vehicle.route, destinationLink_[destinationOf(vehicle)])) continue;
    const bool cleared = vehicle.lane >= 0 && vehicle.turn >= 0;
    const int from = cleared ? network_.turns[vehicle.turn].toLink : vehicle.route[0];
    if (cost_[destinationOf(vehicle)][from] == kNever) {
      strand(id);
      continue;
    }
    const std::vector<int> route = bestRoute(from, destinationOf(vehicle));
    vehicle.route.insert(vehicle.route.end(), route.begin() + (cleared ? 0 : 1), route.end());
  }

  // Where junctions are close, a vehicle can be leaving one while it is cleared for the next, and lose only
  // one.
  auto turnsAt = [&](int turn, int junction) { return turn >= 0 && network_.turns[turn].node == junction; };
  for (size_t n = 0; n < node.size(); n++)
    for (int id : oldInJunction[n])
      if (const Vehicle& vehicle = vehicles_[id];
          node[n] >= 0 && vehicle.trip >= 0 &&
          (turnsAt(vehicle.turn, node[n]) || turnsAt(vehicle.leaving, node[n])))
        inJunction_[node[n]].push_back(id);
  for (const LaneState& lane : oldLanes)
    for (int id : lane.expected)
      if (vehicles_[id].trip >= 0 && vehicles_[id].turn >= 0)
        lanes_[network_.turns[vehicles_[id].turn].toLane].expected.push_back(id);
  for (int id = 0; id < static_cast<int>(vehicles_.size()); id++)
    if (vehicles_[id].trip >= 0 && vehicles_[id].lane >= 0) lanes_[vehicles_[id].lane].vehicles.push_back(id);
  for (size_t l = 0; l < lanes_.size(); l++) {
    auto& list = lanes_[l].vehicles;
    std::sort(list.begin(), list.end(),
              [&](int a, int b) { return std::tie(order[b], a) < std::tie(order[a], b); });
    if (!disturbed[l]) continue;
    // Close up where vehicles overlap: backwards first, then forwards from the start of the lane.
    const double space = kVehicleLength + kMinGap;
    const double end = network_.lanes[l].path.length - kStopBeforeLine;
    for (; !list.empty() && static_cast<double>(list.size() - 1) * space > end; list.pop_back())
      strand(list.back());
    if (list.empty()) continue;
    double limit = std::max(end, vehicles_[list[0]].x);
    for (int id : list) limit = std::min(limit, vehicles_[id].x), vehicles_[id].x = limit, limit -= space;
    limit = 0;
    for (auto id = list.rbegin(); id != list.rend(); ++id)
      limit = std::max(limit, vehicles_[*id].x), vehicles_[*id].x = limit, limit += space;
    // Slow enough to stop in time for what is ahead now.
    double room = kNever, ahead = 0;
    auto slowDown = [&](Vehicle& vehicle, double gap) {
      vehicle.v = std::min(vehicle.v, std::sqrt(ahead * ahead + 2 * kLightBraking * std::max(0.0, gap)));
      ahead = vehicle.v;
    };
    if (vehicles_[list[0]].turn < 0 && vehicles_[list[0]].route.size() > 1) room = end;
    for (int id : list) {
      slowDown(vehicles_[id], room - vehicles_[id].x);
      room = vehicles_[id].x - space;
    }
    for (int id : lanes_[l].expected) {
      const double x =
          along(vehicles_[id], vehicles_[id].turn) - network_.turns[vehicles_[id].turn].path.length;
      slowDown(vehicles_[id], room - x);
      room = x - space;
    }
  }
}

// ---------------------------------------------------------------- Results

Vec2 Traffic::position(const Vehicle& vehicle, double back) const {
  double x = vehicle.x - back;
  int lane = vehicle.lane;
  const int turn = lane < 0 ? vehicle.turn : x < 0 ? vehicle.leaving : -1;
  if (turn >= 0) {
    const Path& path = network_.turns[turn].path;
    if (lane >= 0) x += path.length;
    if (x >= 0) return path.at(x / path.length);
    lane = network_.turns[turn].fromLane;
    x += network_.lanes[lane].path.length;
  }
  return network_.lanes[lane].path.at(x / network_.lanes[lane].path.length);
}

uint64_t Traffic::checksum() const {
  uint64_t hash = 14695981039346656037ULL;
  auto add = [&](double value) {
    uint64_t bits = 0;
    std::memcpy(&bits, &value, sizeof bits);
    for (int i = 0; i < 64; i += 8) hash = (hash ^ ((bits >> i) & 255)) * 1099511628211ULL;
  };
  for (const Vehicle& v : vehicles_)
    for (double value : {v.x, v.v, v.a, static_cast<double>(v.trip), static_cast<double>(v.lane),
                         static_cast<double>(v.turn), static_cast<double>(v.route.size())})
      add(value);
  for (const Trip& t : trips_)
    for (double value : {t.due, t.entered, t.arrived}) add(value);
  return hash;
}

}  // namespace traffic
