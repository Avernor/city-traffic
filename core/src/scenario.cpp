#include "scenario.hpp"

#include <algorithm>
#include <map>
#include <optional>

namespace traffic {
namespace {

// Plain decimals only, up to 15 digits. The standard parsers depend on the locale or are missing on some
// phone toolchains. This one is correctly rounded because both operands of the division are exact.
std::optional<double> number(std::string_view word) {
  const bool negative = !word.empty() && word[0] == '-';
  if (negative) word.remove_prefix(1);
  double digits = 0, scale = 1;
  size_t count = 0;
  bool point = false;
  for (char c : word) {
    if (c == '.' && !point && count > 0) {
      point = true;
    } else if (c >= '0' && c <= '9' && ++count <= 15) {
      digits = digits * 10 + (c - '0');
      if (point) scale *= 10;
    } else {
      return std::nullopt;
    }
  }
  if (count == 0 || word.back() == '.') return std::nullopt;
  return (negative ? -digits : digits) / scale;
}

std::vector<std::string_view> split(std::string_view line) {
  std::vector<std::string_view> words;
  line = line.substr(0, line.find('#'));
  while (true) {
    const size_t start = line.find_first_not_of(" \t\r");
    if (start == std::string_view::npos) return words;
    line.remove_prefix(start);
    const size_t end = std::min(line.size(), line.find_first_of(" \t\r"));
    words.push_back(line.substr(0, end));
    line.remove_prefix(end);
  }
}

class Parser {
 public:
  explicit Parser(Scenario& scenario) : s_(scenario) {}

  std::string line(const std::vector<std::string_view>& w) {
    if (w[0] == "seed") return seed(w);
    if (w[0] == "target") return limit(w, "expected: target PERCENT(1 to 99)", 99, s_.target);
    if (w[0] == "delay-limit")
      return limit(w, "expected: delay-limit SECONDS(1 to 3600)", 3600, s_.delayLimit);
    if (w[0] == "budget") return budget(w);
    if (w[0] == "block" || w[0] == "house") return block(w);
    if (w[0] == "water") return water(w);
    if (w[0] == "tools") {
      for (size_t i = 1; i < w.size(); i++) s_.tools.emplace_back(w[i]);
      return "";
    }
    if (w[0] == "node") return node(w);
    if (w[0] == "road") return road(w);
    if (w[0] == "demand") return demand(w);
    if (w[0] == "required") return required(w);
    return "unknown word \"" + std::string(w[0]) + "\"";
  }

 private:
  using Words = std::vector<std::string_view>;

  static std::optional<double> within(std::string_view word, double low, double high) {
    const auto value = number(word);
    return value && *value >= low && *value <= high ? value : std::nullopt;
  }

  std::optional<Vec2> point(std::string_view x, std::string_view y) const {
    const auto px = within(x, -1e5, 1e5), py = within(y, -1e5, 1e5);
    if (!px || !py) return std::nullopt;
    return Vec2{*px, *py};
  }

  std::string ends(const Words& w, int& from, int& to) const {
    for (int i : {1, 2}) {
      const auto found = names_.find(std::string(w[i]));
      if (found == names_.end()) return "unknown node \"" + std::string(w[i]) + "\"";
      (i == 1 ? from : to) = found->second;
    }
    return from == to ? "both ends are the same node" : "";
  }

  std::string seed(const Words& w) {
    const auto value = w.size() == 2 ? within(w[1], 0, 1e9) : std::nullopt;
    if (!value || *value != static_cast<double>(static_cast<uint64_t>(*value)))
      return "expected: seed WHOLE_NUMBER";
    s_.seed = static_cast<uint64_t>(*value);
    return "";
  }

  static std::string limit(const Words& w, const char* expected, double most, double& result) {
    const auto value = w.size() == 2 ? within(w[1], 1, most) : std::nullopt;
    if (!value) return expected;
    result = *value;
    return "";
  }

  std::string budget(const Words& w) {
    std::vector<double> budgets;
    for (size_t i = 1; i < w.size(); i++) {
      const auto value = within(w[i], 1, budgets.empty() ? 1e9 : budgets.back());
      if (value) budgets.push_back(*value);
    }
    if (w.size() != 4 || budgets.size() != 3)
      return "expected: budget EASY NORMAL HARD, in money, none more than the one before";
    s_.budgets = budgets;
    return "";
  }

  std::string block(const Words& w) {
    const auto from = w.size() == 5 ? point(w[1], w[2]) : std::nullopt;
    const auto to = w.size() == 5 ? point(w[3], w[4]) : std::nullopt;
    if (!from || !to || from->x >= to->x || from->y >= to->y)
      return "expected: " + std::string(w[0]) + " LEFT TOP RIGHT BOTTOM";
    s_.blocks.push_back({from->x, from->y, to->x, to->y, w[0] == "house"});
    return "";
  }

  std::string water(const Words& w) {
    std::vector<Vec2> outline;
    for (size_t i = 1; i + 1 < w.size(); i += 2)
      if (const auto p = point(w[i], w[i + 1])) outline.push_back(*p);
    if (w.size() < 7 || outline.size() * 2 + 1 != w.size()) return "expected: water X Y X Y X Y ...";
    s_.waters.push_back(outline);
    return "";
  }

  std::string node(const Words& w) {
    const bool signal = w.size() == 5 && w[4] == "signal";
    const auto position = w.size() == 4 || signal ? point(w[2], w[3]) : std::nullopt;
    if (!position) return "expected: node NAME X Y [signal]";
    if (!names_.emplace(w[1], static_cast<int>(s_.network.nodes.size())).second)
      return "node \"" + std::string(w[1]) + "\" is defined twice";
    Node node;
    node.name = std::string(w[1]);
    node.position = *position;
    node.control = signal ? Control::kSignal : Control::kGiveWay;
    s_.network.nodes.push_back(node);
    return "";
  }

  std::string road(const Words& w) {
    std::string expected =
        "expected: road FROM TO lanes 1|2 speed KMH(10 to 90) [one-way] [bridge|tunnel] [via X Y ...], with "
        "a "
        "node's name for each end; one-way roads have up to 4 lanes";
    if (w.size() < 7 || w[3] != "lanes" || w[5] != "speed") return expected;
    Road road;
    if (std::string problem = ends(w, road.a, road.b); !problem.empty()) return problem;
    size_t i = 7;
    if (i < w.size() && w[i] == "one-way") road.flow = Flow::kForward, i++;
    if (i < w.size() && (w[i] == "bridge" || w[i] == "tunnel"))
      road.height = w[i++] == "bridge" ? Height::kBridge : Height::kTunnel;
    const auto lanes = within(w[4], 1, road.flow == Flow::kTwoWay ? 2 : kMostLanes),
               speed = within(w[6], 10, 90);
    if (!lanes || !speed || *lanes != static_cast<double>(static_cast<int>(*lanes))) return expected;
    road.lanes = static_cast<int>(*lanes);
    road.speed = *speed / 3.6;
    if (i < w.size() && (w[i] != "via" || w.size() < i + 3 || (w.size() - i) % 2 != 1)) return expected;
    for (i++; i + 1 < w.size(); i += 2) {
      const auto p = point(w[i], w[i + 1]);
      if (!p) return expected;
      road.via.push_back(*p);
    }
    s_.network.roads.push_back(road);
    return "";
  }

  std::string demand(const Words& w) {
    const auto rate = w.size() == 4 ? within(w[3], 0, 10000) : std::nullopt;
    if (!rate) return "expected: demand FROM TO TRIPS_PER_HOUR(0 to 10000)";
    Demand d;
    d.perHour = *rate;
    if (std::string problem = ends(w, d.from, d.to); !problem.empty()) return problem;
    s_.demand.push_back(d);
    return "";
  }

  std::string required(const Words& w) {
    if (w.size() != 3) return "expected: required FROM TO";
    Route r;
    if (std::string problem = ends(w, r.from, r.to); !problem.empty()) return problem;
    s_.required.push_back(r);
    return "";
  }

  Scenario& s_;
  std::map<std::string, int> names_;
};

}  // namespace

std::string Scenario::load(std::string_view text) {
  *this = {};
  if (text.substr(0, 3) == "\xEF\xBB\xBF") text.remove_prefix(3);  // Some Windows editors add this mark.
  Parser parser(*this);
  bool versioned = false;
  for (int lineNumber = 1; !text.empty(); lineNumber++) {
    const size_t end = std::min(text.size(), text.find('\n'));
    const auto words = split(text.substr(0, end));
    text.remove_prefix(std::min(text.size(), end + 1));
    if (words.empty()) continue;
    std::string problem;
    if (versioned) {
      problem = parser.line(words);
    } else if (words.size() == 2 && words[0] == "traffic-scenario" && words[1] == "1") {
      versioned = true;
    } else {
      problem = "expected \"traffic-scenario 1\" first";
    }
    if (!problem.empty()) return "line " + std::to_string(lineNumber) + ": " + problem;
  }
  if (!versioned) return "expected \"traffic-scenario 1\" first";
  for (const Demand& d : demand) network.nodes[d.from].open = network.nodes[d.to].open = true;
  for (const Route& r : required) network.nodes[r.from].open = network.nodes[r.to].open = true;
  if (std::string problem = network.build(); !problem.empty()) return problem;
  auto notGate = [&](int node) { return network.roadCount(node) != 1; };
  for (const Demand& d : demand)
    for (int n : {d.from, d.to})
      if (notGate(n)) return "demand at node " + network.nodes[n].name + ": it must have exactly one road";
  for (const Route& r : required)
    for (int n : {r.from, r.to})
      if (notGate(n))
        return "required route at node " + network.nodes[n].name + ": it must have exactly one road";
  return "";
}

std::vector<Route> Scenario::missingRoutes() const {
  std::vector<Route> routes = required, missing;
  for (const Demand& d : demand)
    if (std::none_of(required.begin(), required.end(),
                     [&](const Route& r) { return r.from == d.from && r.to == d.to; }))
      routes.push_back({d.from, d.to});
  for (const Route& route : routes) {
    // Follow turns, not nodes: a car cannot make a U-turn.
    std::vector<bool> seen(network.links.size(), false);
    std::vector<int> open;
    bool connected = false;
    auto visit = [&](int link) {
      if (seen[link] || network.links[link].lanes == 0) return;
      seen[link] = true;
      open.push_back(link);
      connected = connected || network.links[link].to == route.to;
    };
    for (size_t l = 0; l < network.links.size(); l++)
      if (network.links[l].from == route.from) visit(static_cast<int>(l));
    while (!open.empty() && !connected) {
      const int link = open.back();
      open.pop_back();
      for (int k = 0; k < network.links[link].lanes; k++)
        for (int t : network.lanes[network.links[link].firstLane + k].turns) visit(network.turns[t].toLink);
    }
    if (!connected || network.roadCount(route.from) != 1 || network.roadCount(route.to) != 1)
      missing.push_back(route);
  }
  return missing;
}

}  // namespace traffic
