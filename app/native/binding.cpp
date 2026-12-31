// Lets Godot run the traffic core and draw it. Everything kept here beside the core only smooths the drawing.
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <memory>
#include <vector>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/typed_array.hpp>

#include "design.hpp"
#include "editing.hpp"
#include "rushhour.hpp"
#include "traffic.hpp"

using namespace godot;

namespace {

constexpr double kStep = 0.2;   // Seconds. main.gd counts in the same steps.
constexpr int kSlideSteps = 9;  // A lane change takes 1.8 s to draw.
constexpr int kTailDelay = 3;   // The tail follows the nose, so the car steers.
constexpr int kFedUp = 300;  // Steps of standing still, a minute, after which a driver has had enough.
constexpr int kWaitSamples = 3;  // Where cars wait is noted at every third of them.
constexpr int kSampleSteps = 5;  // Congestion is measured every second...
constexpr double kSampleWeight = 1.0 / 90;  // ...and averaged over about a minute and a half, longer than a signal cycle.
constexpr double kFade = 25;    // Metres over which vehicles appear and disappear at the edge of the map.

Vector2 screen(traffic::Vec2 p) { return Vector2(float(p.x), float(p.y)); }

double smooth(double t) {
	t = std::clamp(t, 0.0, 1.0);
	return t * t * (3 - 2 * t);
}

}  // namespace

class TrafficCore : public RefCounted {
	GDCLASS(TrafficCore, RefCounted)

	// How a vehicle looks after one step.
	struct Pose {
		int trip = -1;
		Vector2 nose, tail;
		float visible = 1;
	};
	// A sideways movement in progress: how far the drawing started from the true place.
	struct Slide {
		Vector2 nose, tail;
		int steps = kSlideSteps + kTailDelay;
	};
	// A coloured bar at a stop line. turn is -1 at a give-way line, which never changes.
	struct Bar {
		int turn;
		Vector2 centre, across;
	};

	traffic::Scenario original;  // As loaded. The rush-hour test judges against it.
	traffic::Scenario scenario;  // With the roads as they are now.
	std::unique_ptr<traffic::Traffic> traffic;
	std::unique_ptr<traffic::Editor> editor;
	traffic::Waits waits;  // In a test.
	int samples = 0;
	traffic::Editor::Plan plan;  // The last one that was asked for.
	int cut_off = 0;  // Routes that the roads do not connect.
	double congestion = 0;  // Of the last minutes, in percent.
	int since_sample = 0;  // Steps since it was last measured.
	bool testing = false;  // The traffic is that of a rush-hour test, and the roads must not change.
	std::vector<Pose> before, now;
	std::vector<Slide> slides;
	std::vector<Vector2> freed;  // Drivers who can go on after a long wait, since relieved() was asked.
	std::vector<int> standing;  // Steps each vehicle has stood still, less what it has recovered since.
	std::vector<int> lanes;  // At the last step, to notice lane changes.
	std::vector<Bar> stop_bars;

	Pose pose(const traffic::Vehicle &v) const {
		Pose p;
		p.trip = v.trip;
		if (v.trip < 0) return p;
		p.nose = screen(traffic->position(v, 0));
		p.tail = screen(traffic->position(v, traffic::kVehicleLength));
		if (v.lane < 0) return p;
		const traffic::Lane &lane = scenario.network.lanes[v.lane];
		const traffic::Link &link = scenario.network.links[lane.link];
		// Behind the start of its first road there is nothing, so the tail of a new vehicle has no place there.
		if (v.leaving < 0 && v.x < traffic::kVehicleLength) {
			const Vector2 ahead = (screen(lane.path.points[1]) - screen(lane.path.points[0])).normalized();
			p.tail = p.nose - ahead * float(traffic::kVehicleLength);
		}
		if (scenario.network.roadCount(link.from) == 1) p.visible = float(smooth(v.x / kFade));
		if (scenario.network.roadCount(link.to) == 1) p.visible *= float(smooth((lane.path.length - v.x) / kFade));
		// In a tunnel only a hint of it is seen through the ground.
		if (scenario.network.roads[lane.link / 2].height == traffic::Height::kTunnel)
			p.visible *= float(1 - 0.65 * smooth(std::min(v.x, lane.path.length - v.x) / kFade));
		return p;
	}

	float level(const traffic::Vehicle &v) const {
		if (v.lane < 0) return 0;
		const traffic::Height height = scenario.network.roads[scenario.network.lanes[v.lane].link / 2].height;
		return height == traffic::Height::kBridge ? 2.0f : height == traffic::Height::kTunnel ? 4.0f : 0.0f;
	}

	// Takes the state of the core over for drawing. Without `follow`, nothing moves smoothly from the state before.
	void take_poses(bool follow, int steps = 0) {
		const auto &vehicles = traffic->vehicles();
		before = now;
		now.resize(vehicles.size());
		slides.resize(vehicles.size());
		lanes.resize(vehicles.size(), -1);
		standing.resize(vehicles.size(), 0);
		for (size_t i = 0; i < vehicles.size(); i++) {
			const traffic::Vehicle &v = vehicles[i];
			Pose next = pose(v);
			const bool known = follow && i < before.size() && before[i].trip == v.trip;
			Slide &slide = slides[i];
			if (!known) {
				slide = {};
			} else if (v.lane != lanes[i] && v.lane >= 0 && lanes[i] >= 0 && scenario.network.lanes[v.lane].link == scenario.network.lanes[lanes[i]].link) {
				// Start where it would have been drawn without the change.
				const Vector2 moved = (next.nose - next.tail).normalized() * float(v.v * kStep);
				slide = { before[i].nose + moved - next.nose, before[i].tail + moved - next.tail, 0 };
			} else {
				slide.steps++;
			}
			next.nose += slide.nose * float(1 - smooth(double(slide.steps) / kSlideSteps));
			next.tail += slide.tail * float(1 - smooth(double(slide.steps - kTailDelay) / kSlideSteps));
			lanes[i] = v.lane;
			if (i >= before.size() || before[i].trip != v.trip)
				standing[i] = 0;
			else  // Creeping on in a queue does not help, but an open road does, and quickly.
			{
				const int waited = standing[i];
				standing[i] = std::clamp(waited + (v.v < 1 ? steps : v.v > 6 ? -4 * steps : 0), 0, kFedUp);
				if (waited > kFedUp / 2 && standing[i] <= kFedUp / 2) freed.push_back((next.nose + next.tail) / 2);
			}
			now[i] = next;
		}
		if (!follow) before = now;
		before.resize(now.size());
		for (size_t i = 0; i < now.size(); i++)
			if (before[i].trip != now[i].trip) before[i] = now[i];
	}

	// One bar for each direction a lane leads to, side by side, so that a green arrow for left turns can be seen.
	void place_bars() {
		stop_bars.clear();
		const traffic::Network &network = scenario.network;
		for (const traffic::Lane &lane : network.lanes) {
			const int node = network.links[lane.link].to;
			if (lane.turns.empty() || network.roadCount(node) < 2) continue;
			const auto &points = lane.path.points;
			const Vector2 end = screen(points.back()), ahead = (end - screen(points[points.size() - 2])).normalized();
			const Vector2 right(-ahead.y, ahead.x);
			const float width = float(traffic::kLaneWidth) - 0.5f;
			if (network.junctions[node].stages.empty()) {
				const bool waits = std::all_of(lane.turns.begin(), lane.turns.end(), [&](int t) { return network.turns[t].rank > 1; });
				if (waits) stop_bars.push_back({ -1, end - ahead * 0.5f, right * width });
				continue;
			}
			std::vector<int> directions;  // One turn for each, from right to left, as the core lists them.
			for (int t : lane.turns)
				if (directions.empty() || network.turns[t].toLink != network.turns[directions.back()].toLink) directions.push_back(t);
			const float share = width / float(directions.size());
			for (size_t i = 0; i < directions.size(); i++)
				stop_bars.push_back({ directions[i], end - ahead * 0.5f + right * (width / 2 - share * (float(i) + 0.5f)), right * share });
		}
	}

	// What the last plan would do. cost: what it adds to the design, which can be less than nothing.
	Dictionary planned() const {
		PackedVector2Array line, joins;
		for (traffic::Vec2 p : plan.line) line.push_back(screen(p));
		for (traffic::Vec2 p : plan.joins) joins.push_back(screen(p));
		PackedFloat64Array join_cosines;
		for (double cosine : plan.joinCosines) join_cosines.push_back(cosine);
		Dictionary d;
		d["problem"] = String(plan.problem.c_str());
		d["cost"] = plan.cost - editor->cost();
		PackedVector2Array obstacle;  // The outline of the building or water in the way, or nothing.
		for (traffic::Vec2 p : plan.obstacle) obstacle.push_back(screen(p));
		d["obstacle"] = obstacle;
		d["line"] = line;
		d["joins"] = joins;
		d["join_cosines"] = join_cosines;
		d["speed"] = Math::round(plan.speed * 3.6);  // km/h
		return d;
	}

	static traffic::Flow flow_of(int flow) { return flow == 0 ? traffic::Flow::kTwoWay : flow > 0 ? traffic::Flow::kForward : traffic::Flow::kBackward; }
	static bool kind_exists(int lanes, int flow) { return lanes >= 1 && lanes <= (flow ? traffic::kMostLanes : 2); }

	void start_traffic(double until) {
		traffic = std::make_unique<traffic::Traffic>(scenario, kStep, until);
		waits = {};
		samples = 0;
		congestion = 0;
		since_sample = 0;
		take_poses(false);
	}

	void take_roads() {
		scenario.network = editor->network();
		traffic->changeRoads(scenario.network);
		cut_off = int(scenario.missingRoutes().size());
		plan = {};
		place_bars();
		take_poses(false);
	}

public:
	// Returns what is wrong with the scenario, or an empty string.
	String load(const String &text) {
		freed.clear();
		traffic.reset();
		editor.reset();
		plan = {};
		before.clear();
		now.clear();
		stop_bars.clear();
		const CharString utf8 = text.utf8();
		const std::string problem = scenario.load(std::string_view(utf8.get_data(), size_t(utf8.length())));
		if (!problem.empty()) {
			scenario = {};  // It may hold roads without lanes.
			return problem.c_str();
		}
		original = scenario;
		testing = false;
		place_bars();
		editor = std::make_unique<traffic::Editor>(scenario);
		cut_off = int(scenario.missingRoutes().size());
		start_traffic(1e9);
		return "";
	}

	// Runs the steps and returns the time the core took in milliseconds. A single step is drawn smoothly.
	double run(int steps) {
		ERR_FAIL_COND_V(!traffic, 0);
		const auto start = std::chrono::steady_clock::now();
		for (int left = steps; left > 0;) {
			const int some = std::min(left, kSampleSteps - since_sample);
			traffic->run(some);
			left -= some;
			since_sample = (since_sample + some) % kSampleSteps;
			if (since_sample == 0 && testing && ++samples % kWaitSamples == 0)
				waits.look(*traffic, scenario.network, kWaitSamples * kSampleSteps * kStep);
			if (since_sample == 0) congestion += (traffic::congestionNow(*traffic, scenario.network) - congestion) * kSampleWeight;
		}
		const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start).count();
		take_poses(steps == 1, steps);
		return ms;
	}

	// MultiMesh buffer: 2D transform and colour, 12 floats a vehicle. t is the position between the last two steps.
	// The transform turns a square of size 1 into the car. Colour: a number to pick the paint, brake light, impatience, opacity.
	// On a bridge the opacity is 2 more, in a tunnel 4 more.
	// Free slots stay zero, which draws nothing, and the size grows in blocks so that the MultiMesh rarely has to.
	PackedFloat32Array vehicles(double t) const {
		PackedFloat32Array out;
		if (!traffic) return out;
		const auto &all = traffic->vehicles();
		out.resize((int64_t(all.size()) + 255) / 256 * 256 * 12);
		out.fill(0);
		float *p = out.ptrw();
		for (size_t i = 0; i < all.size(); i++, p += 12) {
			if (all[i].trip < 0) continue;
			const Vector2 nose = before[i].nose.lerp(now[i].nose, float(t)), tail = before[i].tail.lerp(now[i].tail, float(t));
			const Vector2 ahead = (nose - tail).normalized(), centre = nose - ahead * float(traffic::kVehicleLength / 2);
			const Vector2 x = ahead * float(traffic::kVehicleLength), y = Vector2(-ahead.y, ahead.x) * 2.0f;
			const bool braking = all[i].v < 0.5 || all[i].a < -1;
			const float values[12] = { x.x, y.x, 0, centre.x, x.y, y.y, 0, centre.y,
				float(uint32_t(all[i].trip) * 2654435761u >> 16) / 65536.0f, braking ? 1.0f : 0.0f, float(standing[i]) / kFedUp,
				before[i].visible + (now[i].visible - before[i].visible) * float(t) + level(all[i]) };
			std::copy(values, values + 12, p);
		}
		return out;
	}

	// Where drivers got going after a long wait, since the last time this was asked.
	PackedVector2Array relieved() {
		PackedVector2Array out;
		for (Vector2 p : freed) out.push_back(p);
		freed.clear();
		return out;
	}
	// Where the drivers are who have had enough: one in three of them, so that the map stays readable.
	PackedVector2Array fed_up() const {
		PackedVector2Array out;
		if (!traffic) return out;
		for (size_t i = 0; i < now.size(); i++)
			if (now[i].trip >= 0 && now[i].trip % 3 == 0 && standing[i] == kFedUp && now[i].visible > 0.9f) out.push_back((now[i].nose + now[i].tail) / 2);
		return out;
	}

	// For each place, whether a road or its kerb is within `room` metres of it.
	PackedByteArray on_roads(const PackedVector2Array &places, double room) const {
		PackedByteArray out;
		out.resize(places.size());
		out.fill(0);
		uint8_t *hit = out.ptrw();
		for (int r = 0; r < road_count(); r++) {
			const auto line = traffic::centreLine(scenario.network, r);
			if (scenario.network.roads[r].height == traffic::Height::kTunnel) continue;
			const float needed = float(scenario.network.roads[r].halfWidth() + room);
			for (size_t i = 1; i < line.size(); i++) {
				const Vector2 a = screen(line[i - 1]), piece = screen(line[i]) - a;
				for (int64_t p = 0; p < places.size(); p++) {
					const Vector2 at = places[p] - a;
					const float t = std::clamp(at.dot(piece) / piece.length_squared(), real_t(0), real_t(1));
					if ((at - piece * t).length_squared() < needed * needed) hit[p] = 1;
				}
			}
		}
		return out;
	}

	// MultiMesh buffer of the stop lines: 2D transform and colour, 12 floats each.
	PackedFloat32Array bars() const {
		static const float kColors[4][3] = { { 0.30f, 0.86f, 0.52f }, { 1.0f, 0.76f, 0.25f }, { 0.95f, 0.30f, 0.30f }, { 0.75f, 0.80f, 0.82f } };
		PackedFloat32Array out;
		if (!traffic) return out;
		out.resize(int64_t(stop_bars.size()) * 12);
		float *p = out.ptrw();
		for (const Bar &bar : stop_bars) {
			const float *c = kColors[bar.turn < 0 ? 3 : int(traffic->light(bar.turn))];
			const Vector2 x = bar.across, y = Vector2(-x.y, x.x).normalized() * (bar.turn < 0 ? 0.5f : 1.0f);
			const float values[12] = { x.x, y.x, 0, bar.centre.x, x.y, y.y, 0, bar.centre.y, c[0], c[1], c[2], 1 };
			std::copy(values, values + 12, p);
			p += 12;
		}
		return out;
	}

	// The turn each bar stands for, or -1.
	PackedInt32Array bar_turns() const {
		PackedInt32Array out;
		for (const Bar &bar : stop_bars) out.push_back(bar.turn);
		return out;
	}

	// 0: green, 1: amber, 2: red.
	int light(int turn) const {
		ERR_FAIL_COND_V(!traffic || turn < 0 || turn >= int(scenario.network.turns.size()), 2);
		return int(traffic->light(turn));
	}

	int road_count() const { return int(scenario.network.roads.size()); }
	int road_lanes(int road) const {
		ERR_FAIL_INDEX_V(road, road_count(), 1);
		return scenario.network.roads[road].lanes;
	}

	// The middle of a road, from junction to junction.
	PackedVector2Array road_line(int road) const {
		PackedVector2Array out;
		ERR_FAIL_INDEX_V(road, road_count(), out);
		for (traffic::Vec2 p : scenario.network.middles[road].points) out.push_back(screen(p));
		return out;
	}
	// 0: two-way, 1: only from the start of road_line() to its end, -1: only back. road_lanes() counts one direction.
	int road_flow(int road) const {
		ERR_FAIL_INDEX_V(road, road_count(), 0);
		const traffic::Flow flow = scenario.network.roads[road].flow;
		return flow == traffic::Flow::kTwoWay ? 0 : flow == traffic::Flow::kForward ? 1 : -1;
	}
	// From kerb to kerb, in metres.
	double road_width(int road) const {
		ERR_FAIL_INDEX_V(road, road_count(), 7);
		return 2 * scenario.network.roads[road].halfWidth();
	}
	// 0: on the ground, 1: a bridge, -1: a tunnel.
	int road_height(int road) const {
		ERR_FAIL_INDEX_V(road, road_count(), 0);
		return int(scenario.network.roads[road].height);
	}
	// Whether it is part of a roundabout.
	bool road_ring(int road) const {
		ERR_FAIL_INDEX_V(road, road_count(), false);
		return scenario.network.roads[road].ring >= 0;
	}
	// For each road, how slow its traffic is: 0 at full speed or empty, 1 at a standstill.
	PackedFloat32Array road_loads() const {
		PackedFloat32Array out;
		for (int r = 0; traffic && r < road_count(); r++) out.push_back(float(std::max(traffic->slowness(2 * r), traffic->slowness(2 * r + 1))));
		return out;
	}
	TypedArray<Dictionary> roundabouts() const {
		TypedArray<Dictionary> out;
		int last = -1;
		for (const traffic::Road &road : scenario.network.roads) {
			if (road.ring < 0 || road.ring == last) continue;
			last = road.ring;
			Dictionary d;
			d["centre"] = screen(scenario.network.nodes[road.ring].position);
			d["radius"] = traffic::norm(scenario.network.nodes[road.a].position - scenario.network.nodes[road.ring].position);
			out.push_back(d);
		}
		return out;
	}
	// Outlines of the water.
	TypedArray<PackedVector2Array> waters() const {
		TypedArray<PackedVector2Array> out;
		for (const auto &outline : original.waters) {
			PackedVector2Array points;
			for (traffic::Vec2 p : outline) points.push_back(screen(p));
			out.push_back(points);
		}
		return out;
	}

	// Whether the road ends at the edge of the map, at its start (0) or its end (1).
	bool road_open(int road, int end) const {
		ERR_FAIL_INDEX_V(road, road_count(), false);
		const traffic::Road &r = scenario.network.roads[road];
		const int node = end ? r.b : r.a;
		return std::any_of(scenario.demand.begin(), scenario.demand.end(), [&](const traffic::Demand &d) { return d.from == node || d.to == node; });
	}

	// For each junction: its centre, the two corners of each road that ends there, and the paths through it.
	TypedArray<Dictionary> junctions() const {
		TypedArray<Dictionary> out;
		const traffic::Network &network = scenario.network;
		for (size_t node = 0; node < network.junctions.size(); node++) {
			const traffic::Junction &junction = network.junctions[node];
			if (junction.approaches.size() < 2) continue;
			PackedVector2Array corners;
			for (int in : junction.approaches) {
				const auto &line = network.middles[in / 2].points;
				const size_t last = line.size() - 1;
				const Vector2 end = screen(in % 2 ? line[0] : line[last]), before = screen(in % 2 ? line[1] : line[last - 1]);
				const Vector2 ahead = (end - before).normalized(), across = Vector2(-ahead.y, ahead.x) * float(network.roads[in / 2].halfWidth());
				corners.push_back(end + across);
				corners.push_back(end - across);
			}
			TypedArray<PackedVector2Array> paths;
			for (int t : junction.turns) {
				PackedVector2Array path;
				// The core's paths are finer than anyone can see.
				const traffic::Path &fine = network.turns[t].path;
				const size_t last = fine.points.size() - 1;
				const bool straight = fine.length - traffic::norm(fine.points[last] - fine.points[0]) < 0.01;
				for (size_t i = 0; i <= last; i += straight ? last : 2) path.push_back(screen(fine.points[i]));
				paths.push_back(path);
			}
			Dictionary d;
			d["centre"] = screen(network.nodes[node].position);
			d["corners"] = corners;
			d["paths"] = paths;
			out.push_back(d);
		}
		return out;
	}

	// Changing the roads: plan a change, look at it, then commit() it. `reach` is how far a finger may miss, in metres.
	// flow and height: as in road_flow() and road_height(). A one-way road leads the way it was drawn.
	Dictionary plan_road(const PackedVector2Array &stroke, int lanes, double reach, int flow, int height, bool straight) {
		ERR_FAIL_COND_V(!editor || testing || stroke.size() < 2 || !kind_exists(lanes, flow) || height < -1 || height > 1, Dictionary());
		std::vector<traffic::Vec2> points;
		for (const Vector2 &p : stroke) points.push_back({ p.x, p.y });
		plan = editor->planRoad(points, traffic::RoadKind{ lanes, flow_of(flow), traffic::Height(height) }, reach, straight);
		return planned();
	}
	Dictionary plan_demolition(int road) {
		ERR_FAIL_COND_V(!editor || testing || road < 0 || road >= road_count(), Dictionary());
		plan = editor->planDemolition(road);
		return planned();
	}
	Dictionary plan_lanes(int road, int lanes, int flow) {
		ERR_FAIL_COND_V(!editor || testing || road < 0 || road >= road_count() || !kind_exists(lanes, flow), Dictionary());
		plan = editor->planLanes(road, lanes, flow_of(flow));
		return planned();
	}
	Dictionary plan_lane_turns(int road, int end, const PackedInt32Array &masks) {
		ERR_FAIL_COND_V(!editor || testing || road < 0 || road >= road_count() || end < 0 || end > 1, Dictionary());
		std::vector<int> choices;
		for (int i = 0; i < masks.size(); ++i) choices.push_back(masks[i]);
		plan = editor->planLaneTurns(road, end, choices);
		return planned();
	}
	Dictionary plan_street(int road, int lanes, int flow) {
		ERR_FAIL_COND_V(!editor || testing || road < 0 || road >= road_count() || !kind_exists(lanes, flow), Dictionary());
		plan = editor->planStreet(road, lanes, flow_of(flow));
		return planned();
	}
	PackedInt32Array street(int road) const {
		PackedInt32Array out;
		ERR_FAIL_COND_V(!editor || road < 0 || road >= road_count(), out);
		for (const auto &piece : editor->street(road)) out.push_back(piece.road);
		return out;
	}
	// control: 0 give way, 1 lights, 2 roundabout. favoured: the direction of the roads that get a longer green, or zero.
	Dictionary plan_junction(int node, int control, Vector2 favoured, bool no_left) {
		ERR_FAIL_COND_V(!editor || testing || node < 0 || node >= int(scenario.network.nodes.size()) || control < 0 || control > 2, Dictionary());
		plan = editor->planControl(node, traffic::Control(control), { favoured.x, favoured.y }, no_left);
		return planned();
	}
	// The design as text, for another day.
	String save() const { return editor ? String(editor->save().c_str()) : String(); }
	bool restore(const String &text) {
		if (!editor || testing || !editor->restore(text.utf8().get_data())) return false;
		take_roads();
		return true;
	}
	bool commit() {
		if (!editor || testing || !editor->commit(plan)) return false;
		take_roads();
		return true;
	}
	bool undo() {
		if (!editor || testing || !editor->undo()) return false;
		take_roads();
		return true;
	}
	bool redo() {
		if (!editor || testing || !editor->redo()) return false;
		take_roads();
		return true;
	}
	bool can_undo() const { return editor && editor->canUndo(); }
	bool can_redo() const { return editor && editor->canRedo(); }
	double cost() const { return editor ? editor->cost() : 0; }
	int routes_cut_off() const { return cut_off; }
	// The first of those routes: "from" and "to" are names, "from_at" and "to_at" places. Empty if there is none.
	Dictionary cut_off_pair() const {
		Dictionary d;
		const auto missing = scenario.missingRoutes();
		if (missing.empty()) return d;
		const auto &from = scenario.network.nodes[missing[0].from], &to = scenario.network.nodes[missing[0].to];
		d["from"] = String(from.name.c_str()), d["from_at"] = screen(from.position);
		d["to"] = String(to.name.c_str()), d["to_at"] = screen(to.position);
		return d;
	}

	// The level: money for Easy, Normal and Hard (empty in free play), and the most congestion for a win.
	PackedFloat64Array budgets() const {
		PackedFloat64Array out;
		for (double b : original.budgets) out.push_back(b);
		return out;
	}
	double target() const { return original.target; }
	double congestion_now() const { return congestion; }
	TypedArray<Rect2> blocks() const {
		TypedArray<Rect2> out;
		for (const traffic::Block &b : original.blocks) out.push_back(Rect2(screen({ b.x1, b.y1 }), screen({ b.x2 - b.x1, b.y2 - b.y1 })));
		return out;
	}

	// The houses that the roads, and the plan if there is a good one, need the place of. Each costs HOUSE_COST.
	TypedArray<Rect2> bought(bool with_plan) const {
		TypedArray<Rect2> out;
		if (!editor) return out;
		for (int i : with_plan && plan.made() ? plan.bought : editor->bought()) {
			const traffic::Block &b = original.blocks[i];
			out.push_back(Rect2(screen({ b.x1, b.y1 }), screen({ b.x2 - b.x1, b.y2 - b.y1 })));
		}
		return out;
	}

	// The rush-hour test, on empty roads. run() it until test_over(), asking after every whole minute, as the core's own
	// test does. Returns why it cannot start, or an empty string.
	String start_test(double budget) {
		ERR_FAIL_COND_V(!editor, "no map");
		if (cut_off) return "some cars cannot reach their destination";
		if (editor->cost() > budget) return "the roads cost more than the budget";
		plan = {};
		start_traffic(traffic::kRushHourEnd);
		testing = true;
		return "";
	}
	bool test_over() const { return testing && traffic::rushHourOver(*traffic); }
	Dictionary test_result() const {
		Dictionary d;
		ERR_FAIL_COND_V(!testing, d);
		const traffic::RushHourResult r = traffic::judge(original, *traffic);
		d["won"] = r.won();
		d["congestion"] = *std::max_element(r.thirds, r.thirds + 3);  // The worst part of the period counts.
		d["on_target"] = r.onTarget;
		d["trips"] = r.trips;
		d["arrived"] = r.arrived;
		d["everyone_arrived"] = r.everyoneArrived;
		d["gridlocked"] = r.gridlocked;
		const size_t slowest = size_t(std::max_element(r.averageDelay.begin(), r.averageDelay.end()) - r.averageDelay.begin());
		const traffic::Demand &route = original.demand[slowest];
		d["delay"] = r.averageDelay[slowest];
		d["delay_limit"] = original.delayLimit;
		d["delays_fair"] = r.delaysFair;
		d["from"] = String(original.network.nodes[route.from].name.c_str());
		d["from_at"] = screen(original.network.nodes[route.from].position);
		d["to"] = String(original.network.nodes[route.to].name.c_str());
		d["to_at"] = screen(original.network.nodes[route.to].position);
		// The way those cars take, and where and when most of them stood.
		const traffic::SlowWay slow = waits.slowWay(int(slowest));
		PackedVector2Array way;
		for (int link : slow.links) {
			PackedVector2Array line = road_line(link / 2);
			if (link % 2) line.reverse();
			way.append_array(line);
			if (link == slow.worst) d["wait_at"] = line[line.size() - 1];
		}
		d["way"] = way;
		d["wait_steps"] = int(slow.time / kStep + 0.5);
		return d;
	}
	// Ordinary traffic again, on empty roads.
	void end_test() {
		if (!testing) return;
		testing = false;
		start_traffic(1e9);
	}

	// The nearest road, or -1. Found as in the design files, so that the hints mean the same road.
	int road_at(Vector2 at, double reach) const { return design::roadAt(scenario.network, {at.x, at.y}, reach); }
	// The nearest junction of three or more roads, or -1.
	int junction_at(Vector2 at, double reach) const { return design::junctionAt(scenario.network, {at.x, at.y}, reach); }
	Vector2 junction_place(int node) const {
		ERR_FAIL_INDEX_V(node, int(scenario.network.nodes.size()), Vector2());
		return screen(editor->junction(node).position);
	}
	// 0: give way, 1: lights, 2: roundabout, also for a junction on its ring.
	int junction_control(int node) const {
		ERR_FAIL_COND_V(!editor || node < 0 || node >= int(scenario.network.nodes.size()), 0);
		return int(editor->junction(node).control);
	}
	Vector2 junction_favoured(int node) const {
		ERR_FAIL_COND_V(!editor || node < 0 || node >= int(scenario.network.nodes.size()), Vector2());
		return screen(editor->junction(node).favoured);
	}
	bool junction_no_left(int node) const {
		ERR_FAIL_COND_V(!editor || node < 0 || node >= int(scenario.network.nodes.size()), false);
		return editor->junction(node).noLeft;
	}
	// The directions in which roads lead through a junction, each only once.
	PackedVector2Array junction_ways(int node) const {
		PackedVector2Array out;
		ERR_FAIL_INDEX_V(node, int(scenario.network.nodes.size()), out);
		for (int link : scenario.network.junctions[node].approaches) {
			const auto &points = scenario.network.middles[link / 2].points;
			const size_t last = points.size() - 1;
			const Vector2 way = (link % 2 ? screen(points[1]) - screen(points[0]) : screen(points[last]) - screen(points[last - 1])).normalized();
			bool known = false;
			for (const Vector2 &w : out) known = known || std::abs(w.dot(way)) > 0.8;
			if (!known) out.push_back(way);
		}
		return out;
	}
	// An approach is an incoming direction of a road at this junction. Lanes run from the kerb inwards.
	TypedArray<Dictionary> lane_approaches(int node) const {
		TypedArray<Dictionary> out;
		const auto &network = scenario.network;
		if (!editor || node < 0 || node >= int(network.nodes.size()) || editor->junction(node).control == traffic::Control::kRoundabout) return out;
		for (int link : network.junctions[node].approaches) {
			const auto &incoming = network.links[link];
			const auto &road = network.roads[link / 2];
			if (incoming.lanes == 0 || road.ring >= 0) continue;
			const int available = network.turnOptions(link);
			if (available == 0) continue;
			const int end = 1 - link % 2;
			const auto &line = network.middles[link / 2];
			const size_t last = line.points.size() - 1;
			const auto away = end ? line.points[last - 1] - line.points[last] : line.points[1] - line.points[0];
			const double inset = std::min(0.5, 55.0 / line.length);
			PackedInt32Array masks;
			for (int lane = 0; lane < incoming.lanes; ++lane) masks.push_back(network.laneTurnMask(incoming.firstLane + lane));
			Dictionary entry;
			entry["road"] = link / 2;
			entry["end"] = end;
			entry["direction"] = screen(away);
			entry["marker"] = screen(line.at(end ? 1 - inset : inset));
			entry["available"] = available;
			entry["masks"] = masks;
			entry["automatic"] = road.turnMasks[end].empty();
			out.push_back(entry);
		}
		return out;
	}
	bool has_lights(int node) const { return junction_control(node) == 1; }
	// The names of the player's tools on this map. Empty: all.
	PackedStringArray tools() const {
		PackedStringArray out;
		for (const std::string &t : original.tools) out.push_back(t.c_str());
		return out;
	}

	double time() const { return traffic ? traffic->time() : 0; }
	int driving() const { return traffic ? traffic->inNetwork() : 0; }
	int waiting() const { return traffic ? traffic->waitingOutside() : 0; }
	int arrived() const { return traffic ? traffic->counts().arrived : 0; }
	int stranded() const { return traffic ? traffic->counts().stranded : 0; }
	bool gridlocked() const { return traffic && traffic->gridlocked(); }

	// Written like the command-line core writes it.
	String checksum() const {
		char text[17] = "";
		if (traffic) std::snprintf(text, sizeof text, "%016llx", static_cast<unsigned long long>(traffic->checksum()));
		return text;
	}

	// Memory of this process in MB: the proportional share of shared pages, or -1 when the system does not say.
	double memory_mb() const {
		FILE *file = std::fopen("/proc/self/smaps_rollup", "r");
		if (!file) return -1.0;
		char line[256];
		long kb = -1;
		while (kb < 0 && std::fgets(line, sizeof line, file)) std::sscanf(line, "Pss: %ld kB", &kb);
		std::fclose(file);
		return kb < 0 ? -1.0 : kb / 1024.0;
	}

protected:
	static void _bind_methods() {
		ClassDB::bind_method(D_METHOD("load", "text"), &TrafficCore::load);
		ClassDB::bind_method(D_METHOD("run", "steps"), &TrafficCore::run);
		ClassDB::bind_method(D_METHOD("vehicles", "t"), &TrafficCore::vehicles);
		ClassDB::bind_method(D_METHOD("relieved"), &TrafficCore::relieved);
		ClassDB::bind_method(D_METHOD("fed_up"), &TrafficCore::fed_up);
		ClassDB::bind_method(D_METHOD("on_roads", "places", "room"), &TrafficCore::on_roads);
		ClassDB::bind_method(D_METHOD("bars"), &TrafficCore::bars);
		ClassDB::bind_method(D_METHOD("bar_turns"), &TrafficCore::bar_turns);
		ClassDB::bind_method(D_METHOD("light", "turn"), &TrafficCore::light);
		ClassDB::bind_method(D_METHOD("road_count"), &TrafficCore::road_count);
		ClassDB::bind_method(D_METHOD("road_lanes", "road"), &TrafficCore::road_lanes);
		ClassDB::bind_method(D_METHOD("road_line", "road"), &TrafficCore::road_line);
		ClassDB::bind_method(D_METHOD("road_open", "road", "end"), &TrafficCore::road_open);
		ClassDB::bind_method(D_METHOD("road_flow", "road"), &TrafficCore::road_flow);
		ClassDB::bind_method(D_METHOD("road_width", "road"), &TrafficCore::road_width);
		ClassDB::bind_method(D_METHOD("road_height", "road"), &TrafficCore::road_height);
		ClassDB::bind_method(D_METHOD("road_ring", "road"), &TrafficCore::road_ring);
		ClassDB::bind_method(D_METHOD("roundabouts"), &TrafficCore::roundabouts);
		ClassDB::bind_method(D_METHOD("waters"), &TrafficCore::waters);
		ClassDB::bind_method(D_METHOD("junction_control", "node"), &TrafficCore::junction_control);
		ClassDB::bind_method(D_METHOD("junction_favoured", "node"), &TrafficCore::junction_favoured);
		ClassDB::bind_method(D_METHOD("junction_no_left", "node"), &TrafficCore::junction_no_left);
		ClassDB::bind_method(D_METHOD("road_loads"), &TrafficCore::road_loads);
		ClassDB::bind_method(D_METHOD("junction_ways", "node"), &TrafficCore::junction_ways);
		ClassDB::bind_method(D_METHOD("lane_approaches", "node"), &TrafficCore::lane_approaches);
		ClassDB::bind_method(D_METHOD("tools"), &TrafficCore::tools);
		ClassDB::bind_method(D_METHOD("junctions"), &TrafficCore::junctions);
		ClassDB::bind_method(D_METHOD("plan_road", "stroke", "lanes", "reach", "flow", "height", "straight"), &TrafficCore::plan_road, DEFVAL(0), DEFVAL(0), DEFVAL(false));
		ClassDB::bind_method(D_METHOD("plan_demolition", "road"), &TrafficCore::plan_demolition);
		ClassDB::bind_method(D_METHOD("plan_lanes", "road", "lanes", "flow"), &TrafficCore::plan_lanes, DEFVAL(0));
		ClassDB::bind_method(D_METHOD("plan_lane_turns", "road", "end", "masks"), &TrafficCore::plan_lane_turns);
		ClassDB::bind_method(D_METHOD("plan_street", "road", "lanes", "flow"), &TrafficCore::plan_street);
		ClassDB::bind_method(D_METHOD("street", "road"), &TrafficCore::street);
		ClassDB::bind_method(D_METHOD("plan_junction", "node", "control", "favoured", "no_left"), &TrafficCore::plan_junction);
		ClassDB::bind_method(D_METHOD("save"), &TrafficCore::save);
		ClassDB::bind_method(D_METHOD("restore", "text"), &TrafficCore::restore);
		ClassDB::bind_method(D_METHOD("commit"), &TrafficCore::commit);
		ClassDB::bind_method(D_METHOD("undo"), &TrafficCore::undo);
		ClassDB::bind_method(D_METHOD("redo"), &TrafficCore::redo);
		ClassDB::bind_method(D_METHOD("can_undo"), &TrafficCore::can_undo);
		ClassDB::bind_method(D_METHOD("can_redo"), &TrafficCore::can_redo);
		ClassDB::bind_method(D_METHOD("cost"), &TrafficCore::cost);
		ClassDB::bind_method(D_METHOD("routes_cut_off"), &TrafficCore::routes_cut_off);
		ClassDB::bind_method(D_METHOD("cut_off_pair"), &TrafficCore::cut_off_pair);
		ClassDB::bind_method(D_METHOD("budgets"), &TrafficCore::budgets);
		ClassDB::bind_method(D_METHOD("target"), &TrafficCore::target);
		ClassDB::bind_method(D_METHOD("congestion_now"), &TrafficCore::congestion_now);
		ClassDB::bind_method(D_METHOD("blocks"), &TrafficCore::blocks);
		ClassDB::bind_method(D_METHOD("bought", "with_plan"), &TrafficCore::bought);
		ClassDB::bind_method(D_METHOD("start_test", "budget"), &TrafficCore::start_test);
		ClassDB::bind_method(D_METHOD("test_over"), &TrafficCore::test_over);
		ClassDB::bind_method(D_METHOD("test_result"), &TrafficCore::test_result);
		ClassDB::bind_method(D_METHOD("end_test"), &TrafficCore::end_test);
		ClassDB::bind_method(D_METHOD("road_at", "at", "reach"), &TrafficCore::road_at);
		ClassDB::bind_method(D_METHOD("junction_at", "at", "reach"), &TrafficCore::junction_at);
		ClassDB::bind_method(D_METHOD("junction_place", "node"), &TrafficCore::junction_place);
		ClassDB::bind_method(D_METHOD("has_lights", "node"), &TrafficCore::has_lights);
		ClassDB::bind_method(D_METHOD("stranded"), &TrafficCore::stranded);
		ClassDB::bind_method(D_METHOD("time"), &TrafficCore::time);
		ClassDB::bind_method(D_METHOD("driving"), &TrafficCore::driving);
		ClassDB::bind_method(D_METHOD("waiting"), &TrafficCore::waiting);
		ClassDB::bind_method(D_METHOD("arrived"), &TrafficCore::arrived);
		ClassDB::bind_method(D_METHOD("gridlocked"), &TrafficCore::gridlocked);
		ClassDB::bind_method(D_METHOD("checksum"), &TrafficCore::checksum);
		ClassDB::bind_method(D_METHOD("memory_mb"), &TrafficCore::memory_mb);
	}
};

static void initialize(ModuleInitializationLevel level) {
	if (level == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(TrafficCore);
}
static void terminate(ModuleInitializationLevel) {}

extern "C" GDExtensionBool GDE_EXPORT traffic_init(GDExtensionInterfaceGetProcAddress get_proc, GDExtensionClassLibraryPtr library, GDExtensionInitialization *init) {
	GDExtensionBinding::InitObject object(get_proc, library, init);
	object.register_initializer(initialize);
	object.register_terminator(terminate);
	object.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return object.init();
}
