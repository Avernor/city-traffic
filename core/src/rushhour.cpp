#include "rushhour.hpp"

#include <algorithm>

namespace traffic {
namespace {

bool measured(const Trip& trip) { return trip.due >= kMeasureFrom && trip.due < kMeasureUntil; }

struct TravelTime {
  double empty = 0, actual = 0;
  double congestion() const { return actual > 0 ? 100 * (1 - empty / actual) : 0; }
};

}  // namespace

RushHourResult judge(const Scenario& original, const Traffic& traffic) {
  RushHourResult result;
  result.connected = true;
  result.gridlocked = traffic.gridlocked();
  const Traffic untouched(original);
  TravelTime all, thirds[3];
  std::vector<int> count(original.demand.size(), 0);
  result.averageDelay.assign(original.demand.size(), 0);
  for (const Trip& trip : traffic.trips()) {
    if (!measured(trip)) continue;
    const double empty = untouched.emptyRoadTime(trip.demand);
    const double actual = std::max(empty, (trip.arrived >= 0 ? trip.arrived : traffic.time()) - trip.due);
    const int third = static_cast<int>((trip.due - kMeasureFrom) * 3 / (kMeasureUntil - kMeasureFrom));
    for (TravelTime* sum : {&all, &thirds[third]}) sum->empty += empty, sum->actual += actual;
    result.averageDelay[trip.demand] += actual - empty;
    count[trip.demand]++;
    result.trips++;
    if (trip.arrived >= 0) result.arrived++;
  }
  result.congestion = all.congestion();
  result.onTarget = result.delaysFair = true;
  for (int i = 0; i < 3; i++) {
    result.thirds[i] = thirds[i].congestion();
    result.onTarget = result.onTarget && result.thirds[i] <= original.target;
  }
  for (size_t d = 0; d < count.size(); d++) {
    if (count[d]) result.averageDelay[d] /= count[d];
    result.delaysFair = result.delaysFair && result.averageDelay[d] <= original.delayLimit;
  }
  result.everyoneArrived = result.arrived == result.trips;
  return result;
}

bool rushHourOver(const Traffic& traffic) {
  // Adding up steps leaves a rounding error.
  if (traffic.time() > kRushHourEnd - 0.001) return true;
  auto onTheWay = [](const Trip& trip) { return measured(trip) && trip.arrived < 0; };
  return traffic.time() > kMeasureUntil - 0.001 &&
         std::none_of(traffic.trips().begin(), traffic.trips().end(), onTheWay);
}

double congestionNow(const Traffic& traffic, const Network& network) {
  double speed = 0;  // As a share of full speed, added up over the cars.
  int cars = traffic.waitingOutside();
  for (const Vehicle& v : traffic.vehicles()) {
    if (v.trip < 0) continue;
    cars++;
    const double full =
        v.lane >= 0 ? network.links[network.lanes[v.lane].link].speed : network.turns[v.turn].speed;
    speed += std::min(1.0, v.v / full);
  }
  return cars ? 100 * (1 - speed / cars) : 0;
}

void Waits::look(const Traffic& traffic, const Network& network, double seconds) {
  wayOf_.resize(traffic.trips().size(), -1);
  std::map<std::pair<int, int>, int> standing;
  for (const Vehicle& v : traffic.vehicles()) {
    if (v.trip < 0 || v.lane < 0) continue;
    const Trip& trip = traffic.trips()[v.trip];
    const int link = network.lanes[v.lane].link;
    const double lost = seconds * std::max(0.0, 1 - v.v / network.links[link].speed);
    int& way = wayOf_[v.trip];
    if (way < 0) {
      way = static_cast<int>(
          std::find_if(ways_.begin(), ways_.end(),
                       [&](const Way& w) { return w.demand == trip.demand && w.links == v.route; }) -
          ways_.begin());
      if (way == static_cast<int>(ways_.size())) ways_.push_back({trip.demand, v.route, {}});
    }
    ways_[way].lost[link] += lost;
    queues_[{trip.demand, link}].lost += lost;
    if (v.v < 1) standing[{trip.demand, link}]++;
  }
  for (const auto& [where, cars] : standing) {
    Queue& queue = queues_[where];
    if (cars > queue.longest) queue.longest = cars, queue.time = traffic.time();
  }
}

SlowWay Waits::slowWay(int demand) const {
  SlowWay slow;
  double most = 0;
  for (const auto& [where, queue] : queues_)
    if (where.first == demand && queue.longest && queue.lost > most)
      most = queue.lost, slow.worst = where.second, slow.time = queue.time;
  const int fullest = slow.worst;
  most = -1;
  for (const Way& way : ways_) {
    const auto there = way.lost.find(fullest);
    if (way.demand != demand || there == way.lost.end() || there->second <= most) continue;
    most = there->second;
    slow.links = way.links;
  }
  // A long queue fills several roads. What holds it up is at its front.
  const double much = fullest < 0 ? 0 : queues_.at({demand, fullest}).lost / 2;
  for (auto link = std::find(slow.links.begin(), slow.links.end(), fullest); link != slow.links.end();
       ++link) {
    const auto queue = queues_.find({demand, *link});
    if (queue == queues_.end() || !queue->second.longest || queue->second.lost < much) break;
    slow.worst = *link, slow.time = queue->second.time;
  }
  return slow;
}

RushHourResult rushHourTest(const Scenario& original, const Network& design, double step) {
  Scenario changed = original;
  changed.network = design;
  RushHourResult result;
  result.missing = changed.missingRoutes();
  if (result.missing.empty()) result.missing = original.missingRoutes();
  if (!result.missing.empty()) return result;

  Traffic traffic(changed, step, kRushHourEnd);
  const int minute = static_cast<int>(60 / step + 0.5);
  traffic.run(static_cast<int>(kMeasureUntil / 60 + 0.5) * minute);
  while (!rushHourOver(traffic)) traffic.run(minute);
  return judge(original, traffic);
}

}  // namespace traffic
