// Looks for designs that win a level, by changing the best one so far at random. For balancing: shows how
// cheap a win can be, and with `only` or `without` whether other kinds of change win too.
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <set>
#include <sstream>

#include "design.hpp"
#include "rushhour.hpp"

namespace {

using namespace design;

uint64_t state = 1;
double random(double most) {
  state = state * 6364136223846793005ULL + 1442695040888963407ULL;
  return static_cast<double>(state >> 33) / 2147483648.0 * most;
}
int pick(int count) { return static_cast<int>(random(count)); }

struct Design {
  std::vector<Change> changes;
  double cost = 0, score = 1e9;  // Below zero: it wins with every seed.
  double worst = 100;            // Congestion.
  double least = 100;            // The same for the kindest seed.
  int wins = 0;                  // How many seeds it wins, if all were tried.
};

constexpr size_t kUsers = 20;  // Cars in half an hour that make a road worth building.

struct Search {
  Scenario level;
  double budget = 0;
  std::vector<uint64_t> seeds;
  int tests = 0;
  bool thorough = false;
  bool picky = true;  // Refuses wins by luck or by a trick.

  double score(const RushHourResult& r, double& worst) const {
    worst = std::max({r.thirds[0], r.thirds[1], r.thirds[2]});
    double over = std::max(0.0, worst - level.target) + 0.3 * std::max(0.0, r.congestion - level.target);
    for (double delay : r.averageDelay) over += std::max(0.0, delay - level.delayLimit) / 60;
    return over;
  }

  // A look at the first 25 minutes in big steps: three times as fast as the real test, and close to it.
  double glance(const Network& network) {
    Scenario s = level;
    s.network = network;
    if (!s.missingRoutes().empty()) return 1000;
    Traffic traffic(s, 0.4, kRushHourEnd);
    traffic.run(static_cast<int>(kMeasureUntil / 0.4 + 0.5));
    double worst = 0;
    return score(judge(level, traffic), worst);
  }

  double test(const Network& network, uint64_t seed, double& worst) {
    Scenario s = level;
    s.seed = seed;
    const RushHourResult r = rushHourTest(s, network);
    if (!r.connected) return 1000;
    const double over = score(r, worst);
    return r.won() ? 0 : 1 + over + 20.0 * (r.trips - r.arrived) / r.trips + (r.gridlocked ? 5 : 0);
  }

  // Whether road `road` of a design was not there before.
  bool isNew(const Network& n, int road) const {
    if (n.roads[road].ring >= 0) return false;
    Path path;
    path.points = centreLine(n, road);
    for (double t : {0.35, 0.5, 0.65})
      if (design::roadAt(level.network, path.at(t), 1) < 0) return true;
    return false;
  }

  // What makes a winning design a trick that no player would think of, or an empty string. The hints and the
  // Hard budget come from these designs.
  std::string trick(const Network& n) const {
    std::vector<int> count(n.nodes.size(), 0);
    for (const Road& road : n.roads) count[road.a]++, count[road.b]++;
    if (std::find(count.begin() + static_cast<long>(level.network.nodes.size()), count.end(), 1) !=
        count.end())
      return "has a road that leads nowhere";
    std::vector<std::set<int>> users(n.roads.size());
    Scenario s = level;
    s.network = n;
    Traffic traffic(s, 0.4, kRushHourEnd);
    for (int i = 0; i < 30 * 30; i++) {
      traffic.run(5);
      for (const Vehicle& v : traffic.vehicles())
        if (v.lane >= 0) users[n.lanes[v.lane].link / 2].insert(v.trip);
    }
    for (int r = 0; r < static_cast<int>(n.roads.size()); r++)
      if (isNew(n, r) && users[r].size() < kUsers) return "has a new road that hardly anyone uses";
    return "";
  }

  // Leaves out the changes that are impossible.
  void evaluate(Design& d, double toBeat) {
    Editor editor(level);
    std::vector<Change> made;
    for (const Change& c : d.changes) {
      if (!missingTool(level, c).empty()) continue;
      // Building a road only to take it away again splits the roads it touched, which looks like a glitch.
      if (c.kind == Change::kDemolish) {
        const int road = design::roadAt(editor.network(), c.points[0]);
        if (road >= 0 && isNew(editor.network(), road)) continue;
      }
      if (editor.commit(plan(editor, c))) made.push_back(c);
    }
    d.changes = made;
    d.cost = editor.cost();
    d.score = 1e9;
    if (d.cost > budget) return;
    tests++;
    // Money left keeps other ways open, until a design wins.
    d.score = 5 + glance(editor.network()) + 8 * d.cost / budget;
    if (d.score > toBeat || (d.score > 25 && !thorough)) return;
    double sum = 0;
    d.worst = 0;
    d.least = 100;
    d.wins = 0;
    for (uint64_t seed : seeds) {
      double worst = 100;
      const double missing = test(editor.network(), seed, worst);
      sum += missing;
      d.wins += missing == 0;
      d.worst = std::max(d.worst, worst);
      d.least = std::min(d.least, worst);
      if (sum > 0 && !thorough) return;
    }
    if (sum == 0 && picky) {  // Such a win must not be luck: it also has to hold on most other days.
      int more = 0;
      double unused = 0;
      for (uint64_t seed = 101; seed <= 105; seed++) more += test(editor.network(), seed, unused) == 0;
      if (more < 3) sum = 5 + 3 - more;
      if (sum == 0 && !trick(editor.network()).empty()) sum = 9;
      if (sum > 0) d.wins = 0;
    }
    d.score = sum > 0 ? std::max(sum, 5.0) : -1 + d.cost / 1e10;
  }

  Vec2 somewhere(const Network& n, double off) {
    const int road = pick(static_cast<int>(n.roads.size()));
    Path path;
    path.points = centreLine(n, road);
    const double t = random(1);
    Vec2 p = t < 0.25 ? path.points.front() : t < 0.5 ? path.points.back() : path.at(random(1));
    if (random(1) < off) p = p + Vec2{random(200) - 100, random(200) - 100};
    return {std::floor(p.x + 0.5), std::floor(p.y + 0.5)};
  }

  Change change(const Network& n) {
    const Vec2 ways[] = {{1, 0}, {-1, 0}, {0, 1}, {0, -1}};
    while (true) {
      Change c;
      c.kind = static_cast<Change::Kind>(random(1) < 0.4 ? 0 : 1 + pick(3));
      c.points = {somewhere(n, c.kind == Change::kBuild ? 0.2 : 0)};
      if (c.kind == Change::kBuild) {
        const Vec2 end = somewhere(n, 0.2);
        if (norm(end - c.points[0]) > 900) continue;
        if (random(1) < 0.4) {
          const Vec2 across = rightOf(end - c.points[0]) * (random(0.8) - 0.4);
          const Vec2 middle = (c.points[0] + end) * 0.5 + across;
          c.points.push_back({std::floor(middle.x), std::floor(middle.y)});
        }
        c.points.push_back(end);
        c.road.height = random(1) < 0.7 ? Height::kGround : static_cast<Height>(pick(2) * 2 - 1);
      }
      if (c.kind <= Change::kLanes) {
        c.road.lanes = 1 + pick(2);
        if (random(1) < 0.5) c.road.flow = Flow::kForward;
        if (c.road.flow != Flow::kTwoWay && random(1) < 0.2) c.road.lanes += pick(3);
        if (c.kind == Change::kLanes && c.road.flow != Flow::kTwoWay) c.way = ways[pick(4)];
      }
      if (c.kind == Change::kJunction) {
        c.control = static_cast<Control>(pick(3));
        if (c.control == Control::kSignal && random(1) < 0.4) c.way = ways[pick(4)];
        c.noLeft = c.control != Control::kRoundabout && random(1) < 0.25;
      }
      if (missingTool(level, c).empty()) return c;
    }
  }

  Design mutated(const Design& from) {
    Design d = from;
    for (int i = 0; i < 1 + pick(3); i++) {
      const int count = static_cast<int>(d.changes.size());
      const double what = random(1);
      if (count == 0 || what < 0.45) {
        Editor editor(level);
        for (const Change& c : d.changes) editor.commit(plan(editor, c));
        d.changes.push_back(change(editor.network()));
      } else if (what < 0.7) {
        d.changes.erase(d.changes.begin() + pick(count));
      } else {
        Change& c = d.changes[pick(count)];
        if (c.kind == Change::kBuild && random(1) < 0.7) {
          Vec2& p = c.points[pick(static_cast<int>(c.points.size()))];
          const double far = random(1) < 0.5 ? 20 : 120;
          p = {std::floor(p.x + random(far) - far / 2), std::floor(p.y + random(far) - far / 2)};
        } else if (c.kind <= Change::kLanes && c.road.flow == Flow::kTwoWay) {
          c.road.lanes = 3 - std::min(2, c.road.lanes);
        } else if (c.kind == Change::kLanes) {
          c.way = c.way * -1;
        } else if (c.kind == Change::kBuild) {
          std::reverse(c.points.begin(), c.points.end());
        } else if (c.kind == Change::kJunction) {
          c.control = static_cast<Control>(pick(3));
          c.way = {};
        }
      }
    }
    return d;
  }
};

bool readDesign(const char* name, std::vector<Change>& changes) {
  std::ifstream file(name);
  std::string line;
  while (std::getline(file, line)) {
    line = line.substr(0, line.find('#'));
    if (line.find_first_not_of(" \t\r") == std::string::npos) continue;
    Change c;
    if (const std::string problem = parse(line, c); !problem.empty()) {
      std::fprintf(stderr, "%s: %s: %s\n", name, line.c_str(), problem.c_str());
      return false;
    }
    changes.push_back(c);
  }
  return true;
}

// What the player sees on the dial, smoothed: how jammed the roads are after ten minutes, and with a design
// twelve minutes after it was built.
double seenJam(const Scenario& level, const Network* design) {
  Traffic traffic(level, 0.2);
  double seen = 0;
  auto watch = [&](const Network& network, int minutes) {
    seen = 0;
    for (int i = 0; i < minutes * 6; i++) {
      traffic.run(50);
      if (i >= minutes * 6 - 12) seen += congestionNow(traffic, network) / 12;
    }
  };
  watch(level.network, 10);
  if (design) {
    traffic.changeRoads(*design);
    watch(*design, 12);
  }
  return seen;
}

bool readLevel(const std::string& name, Scenario& level) {
  std::ifstream file(name, std::ios::binary);
  std::stringstream text;
  text << file.rdbuf();
  const std::string problem = level.load(text.str());
  if (!problem.empty()) std::fprintf(stderr, "%s: %s\n", name.c_str(), problem.c_str());
  return problem.empty();
}

// Whether a level is as it should be: lost with the roads as they are, won by every stored design
// (solutions/LEVEL-1.txt and so on) for three rush hours, and at least one of them within the Hard budget.
bool sound(const std::string& name) {
  Search search;
  if (!readLevel(name, search.level)) return false;
  const Scenario& level = search.level;
  search.picky = false;
  search.seeds = {level.seed, 1, 2};
  auto wrong = [&](const std::string& what) {
    std::printf("%s: %s\n", name.c_str(), what.c_str());
    return false;
  };
  if (level.budgets.empty()) return wrong("has no budgets");
  search.budget = level.budgets[0];
  Design nothing;
  search.thorough = true;
  search.evaluate(nothing, 1e9);
  search.thorough = false;
  if (nothing.wins > 0) return wrong("can be won by doing nothing");
  const size_t slash = name.find_last_of("/\\");
  const std::string folder = name.substr(0, slash + 1) + "solutions/";
  const std::string key = name.substr(slash + 1, name.size() - slash - 5);
  if (!allowed(level, "lights") && (allowed(level, "signs") || allowed(level, "roundabout")))
    return wrong("has a tool that needs lights, too");
  // Taking lights away costs nothing, so everybody tries it. One early level is meant to be won with it.
  std::vector<int> lights;
  for (int n = 0; n < static_cast<int>(level.network.nodes.size()); n++)
    if (level.network.nodes[n].control == Control::kSignal) lights.push_back(n);
  const bool intended = key == "redlights" || !allowed(level, "lights");
  for (int choice = 1; !intended && choice < 1 << lights.size(); choice++) {
    Editor dark(level);
    std::string which;
    for (size_t i = 0; i < lights.size(); i++) {
      if (!(choice >> i & 1)) continue;
      dark.commit(dark.planControl(lights[i], Control::kGiveWay));
      which += " " + level.network.nodes[lights[i]].name;
    }
    double unused = 100;
    if (search.test(dark.network(), level.seed, unused) == 0)
      return wrong("can be won for free, without the lights at" + which);
  }
  if (seenJam(level, nullptr) < level.target + 5) return wrong("opens without a jam to see");
  double cheapest = 1e18;
  int found = 0;
  for (;; found++) {
    const std::string stored = folder + key + "-" + std::to_string(found + 1) + ".txt";
    if (!std::ifstream(stored)) break;
    Design d;
    if (!readDesign(stored.c_str(), d.changes)) return false;
    const size_t changes = d.changes.size();
    search.evaluate(d, 1e9);
    if (d.changes.size() != changes) return wrong("design " + std::to_string(found + 1) + " cannot be built");
    if (d.score >= 0) return wrong("design " + std::to_string(found + 1) + " does not win");
    Editor built(level);
    for (const Change& c : d.changes) built.commit(plan(built, c));
    if (const std::string why = search.trick(built.network()); !why.empty())
      return wrong("design " + std::to_string(found + 1) + " " + why);
    cheapest = std::min(cheapest, d.cost);
  }
  if (found == 0) return wrong("has no stored design");
  return cheapest <= level.budgets[2] || wrong("nothing stored is within the Hard budget");
}

}  // namespace

int main(int argc, char** argv) {
  if (argc > 2 && std::string(argv[1]) == "check") {
    int bad = 0;
    for (int i = 2; i < argc; i++) bad += !sound(argv[i]);
    return bad ? 1 : 0;
  }
  if (argc < 4) {
    std::fprintf(stderr,
                 "usage: traffic_search LEVEL_FILE BUDGET SECONDS [seed N] [scale DEMAND] [only TOOL,TOOL] "
                 "[without TOOL,TOOL] [scale DEMAND] [from "
                 "DESIGN_FILE]\n       traffic_search check LEVEL_FILE...\n  0 seconds: only judges the "
                 "design of `from`\n");
    return 2;
  }
  Search search;
  if (!readLevel(argv[1], search.level)) return 2;
  Scenario& level = search.level;
  search.budget = std::atof(argv[2]);
  const double seconds = std::atof(argv[3]);
  search.seeds = {level.seed, 1, 2};
  Design best;
  for (int i = 4; i + 1 < argc; i += 2) {
    const std::string option = argv[i], value = argv[i + 1];
    if (option == "seed") state = std::strtoull(argv[i + 1], nullptr, 10) * 7919 + 1;
    if (option == "scale")
      for (Demand& d : level.demand) d.perHour *= std::atof(argv[i + 1]);
    if (option == "from" && !readDesign(argv[i + 1], best.changes)) return 2;
    if (option != "only" && option != "without") continue;
    std::vector<std::string> tools;
    for (const char* tool :
         {"build", "bridge", "tunnel", "demolish", "lanes", "one-way", "lights", "roundabout", "signs"}) {
      const bool named = ("," + value + ",").find("," + std::string(tool) + ",") != std::string::npos;
      if (named == (option == "only") && allowed(level, tool)) tools.emplace_back(tool);
    }
    tools.emplace_back("none");  // An empty list would allow everything.
    level.tools = tools;
  }
  Editor trial(level);
  for (const Change& c : best.changes) {
    const std::string tool = missingTool(level, c);
    const Editor::Plan made = plan(trial, c);
    if (!tool.empty() || !trial.commit(made))
      std::printf("not possible: %s: %s\n", design::text(c).c_str(),
                  tool.empty() ? made.problem.c_str() : ("no " + tool).c_str());
  }
  search.thorough = true;
  search.evaluate(best, 1e9);
  search.thorough = false;
  const auto start = std::chrono::steady_clock::now();
  auto elapsed = [&] {
    return std::chrono::duration<double>(std::chrono::steady_clock::now() - start).count();
  };
  Design now = best;
  const Design first = best;
  const int rounds = 3;  // Of trying from the start again. The last one goes on from the best.
  for (int round = 0; elapsed() < seconds;) {
    const double part = elapsed() / seconds * (rounds + 1);
    if (static_cast<int>(part) > round) now = ++round < rounds ? first : best;
    // Now and then a worse one, less and less, to get out of dead ends.
    const double slack = now.score < 0 ? 0 : 12 * std::max(0.0, 0.8 - (part - round)) * random(1);
    Design next = search.mutated(now);
    search.evaluate(next, now.score < 0 ? 0 : now.score + slack);
    if (next.score > now.score + slack) continue;
    now = next;
    if (now.score < best.score) best = now;
  }
  std::printf("%s $%.0fk, congestion %.0f, score %.2f, %d tests, least %.0f\n",
              best.score < 0 ? "WON" : "lost", best.cost / 1000, best.worst, best.score, search.tests,
              best.least);
  for (const Change& c : best.changes) std::printf("%s\n", design::text(c).c_str());
  Editor editor(level);
  for (const Change& c : best.changes) editor.commit(plan(editor, c));
  std::printf("# the dial shows %.0f before and %.0f after\n", seenJam(level, nullptr),
              seenJam(level, &editor.network()));
  return best.score < 0 ? 0 : 1;
}
