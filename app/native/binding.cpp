// Thin GDExtension around the trial kernel.
#include "kernel.hpp"

#include <chrono>
#include <cstdio>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>

using namespace godot;

class TrialKernel : public RefCounted {
	GDCLASS(TrialKernel, RefCounted)
	Kernel kernel;

public:
	void reset(int n) { kernel = Kernel(std::max(n, 0)); }

	// Runs the steps and returns the time they took in milliseconds.
	double run(int steps) {
		const auto start = std::chrono::steady_clock::now();
		for (int s = 0; s < steps; s++) kernel.step();
		return std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - start).count();
	}

	double sum() const { return kernel.sum(); }

	// MultiMesh buffer, 2D transform and colour: 12 floats a vehicle. t is the position between the last two steps.
	PackedFloat32Array shapes(double t, Vector2 metre, Vector2 origin) const {
		const int n = int(kernel.x.size());
		PackedFloat32Array out;
		out.resize(n * 12);
		float *p = out.ptrw();
		for (int i = 0; i < n; i++, p += 12) {
			const double x = kernel.previous_x[i] + (kernel.x[i] - kernel.previous_x[i]) * t;
			const float flow = std::min(1.0, kernel.v[i] / 10.0);
			const float values[12] = { 1, 0, 0, float(origin.x + x * metre.x), 0, 1, 0, float(origin.y + (i / Kernel::PER_LANE) * metre.y),
				1.0f - 0.7f * flow, 0.3f + 0.5f * flow, 0.3f, 1 };
			std::copy(values, values + 12, p);
		}
		return out;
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
		ClassDB::bind_method(D_METHOD("reset", "count"), &TrialKernel::reset);
		ClassDB::bind_method(D_METHOD("run", "steps"), &TrialKernel::run);
		ClassDB::bind_method(D_METHOD("sum"), &TrialKernel::sum);
		ClassDB::bind_method(D_METHOD("shapes", "t", "metre", "origin"), &TrialKernel::shapes);
		ClassDB::bind_method(D_METHOD("memory_mb"), &TrialKernel::memory_mb);
	}
};

static void initialize(ModuleInitializationLevel level) {
	if (level == MODULE_INITIALIZATION_LEVEL_SCENE) GDREGISTER_CLASS(TrialKernel);
}
static void terminate(ModuleInitializationLevel) {}

extern "C" GDExtensionBool GDE_EXPORT trials_init(GDExtensionInterfaceGetProcAddress get_proc, GDExtensionClassLibraryPtr library, GDExtensionInitialization *init) {
	GDExtensionBinding::InitObject object(get_proc, library, init);
	object.register_initializer(initialize);
	object.register_terminator(terminate);
	object.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return object.init();
}
