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
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/typed_array.hpp>

#include "traffic.hpp"

using namespace godot;

namespace {

constexpr double kStep = 0.2;   // Seconds. main.gd counts in the same steps.
constexpr int kSlideSteps = 9;  // A lane change takes 1.8 s to draw.
constexpr int kTailDelay = 3;   // The tail follows the nose, so the car steers.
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

	traffic::Scenario scenario;
	std::unique_ptr<traffic::Traffic> traffic;
	std::vector<Pose> before, now;
	std::vector<Slide> slides;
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
		return p;
	}

	// Takes the state of the core over for drawing. Without `follow`, nothing moves smoothly from the state before.
	void take_poses(bool follow) {
		const auto &vehicles = traffic->vehicles();
		before = now;
		now.resize(vehicles.size());
		slides.resize(vehicles.size());
		lanes.resize(vehicles.size(), -1);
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

public:
	// Returns what is wrong with the scenario, or an empty string.
	String load(const String &text) {
		traffic.reset();
		before.clear();
		now.clear();
		stop_bars.clear();
		const CharString utf8 = text.utf8();
		const std::string problem = scenario.load(std::string_view(utf8.get_data(), size_t(utf8.length())));
		if (!problem.empty()) return problem.c_str();
		place_bars();
		restart();
		return "";
	}

	void restart() {
		ERR_FAIL_COND(scenario.network.links.empty());
		traffic = std::make_unique<traffic::Traffic>(scenario, kStep);
		now.clear();
		take_poses(false);
	}

	// Runs the steps and returns the time the core took in milliseconds. A single step is drawn smoothly.
	double run(int steps) {
		ERR_FAIL_COND_V(!traffic, 0);
		const auto start = std::chrono::steady_clock::now();
		traffic->run(steps);
		const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start).count();
		take_poses(steps == 1);
		return ms;
	}

	// MultiMesh buffer: 2D transform and colour, 12 floats a vehicle. t is the position between the last two steps.
	// The transform turns a square of size 1 into the car. Colour: a number to pick the paint, brake light, unused, opacity.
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
				float(uint32_t(all[i].trip) * 2654435761u >> 16) / 65536.0f, braking ? 1.0f : 0.0f, 0,
				before[i].visible + (now[i].visible - before[i].visible) * float(t) };
			std::copy(values, values + 12, p);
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
		const traffic::Network &network = scenario.network;
		const traffic::Link &there = network.links[road * 2], &back = network.links[road * 2 + 1];
		const auto &a = network.lanes[there.firstLane + there.lanes - 1].path.points;
		const auto &b = network.lanes[back.firstLane + back.lanes - 1].path.points;
		for (size_t i = 0; i < a.size(); i++) out.push_back((screen(a[i]) + screen(b[b.size() - 1 - i])) / 2);
		return out;
	}

	// Whether the road ends at the edge of the map, at its start (0) or its end (1).
	bool road_open(int road, int end) const {
		ERR_FAIL_INDEX_V(road, road_count(), false);
		const traffic::Road &r = scenario.network.roads[road];
		return scenario.network.roadCount(end ? r.b : r.a) == 1;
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
				const auto &kerb = network.lanes[network.links[in].firstLane].path.points;
				const auto &opposite = network.lanes[network.links[in ^ 1].firstLane].path.points;
				const Vector2 a = screen(kerb.back()), b = screen(opposite.front());
				const Vector2 across = (a - b).normalized() * float(traffic::kLaneWidth / 2);
				corners.push_back(a + across);
				corners.push_back(b - across);
			}
			TypedArray<PackedVector2Array> paths;
			for (int t : junction.turns) {
				PackedVector2Array path;
				for (traffic::Vec2 p : network.turns[t].path.points) path.push_back(screen(p));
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

	double time() const { return traffic ? traffic->time() : 0; }
	int driving() const { return traffic ? traffic->inNetwork() : 0; }
	int waiting() const { return traffic ? traffic->waitingOutside() : 0; }
	int arrived() const { return traffic ? traffic->counts().arrived : 0; }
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
		ClassDB::bind_method(D_METHOD("restart"), &TrafficCore::restart);
		ClassDB::bind_method(D_METHOD("run", "steps"), &TrafficCore::run);
		ClassDB::bind_method(D_METHOD("vehicles", "t"), &TrafficCore::vehicles);
		ClassDB::bind_method(D_METHOD("bars"), &TrafficCore::bars);
		ClassDB::bind_method(D_METHOD("bar_turns"), &TrafficCore::bar_turns);
		ClassDB::bind_method(D_METHOD("light", "turn"), &TrafficCore::light);
		ClassDB::bind_method(D_METHOD("road_count"), &TrafficCore::road_count);
		ClassDB::bind_method(D_METHOD("road_lanes", "road"), &TrafficCore::road_lanes);
		ClassDB::bind_method(D_METHOD("road_line", "road"), &TrafficCore::road_line);
		ClassDB::bind_method(D_METHOD("road_open", "road", "end"), &TrafficCore::road_open);
		ClassDB::bind_method(D_METHOD("junctions"), &TrafficCore::junctions);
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
