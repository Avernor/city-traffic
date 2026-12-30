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
