// Trial stand-in for the traffic core: lanes of 20 vehicles, Intelligent Driver Model, a red light every other 20 s.
// Plain C++, no Godot. Thrown away after TASK-003.
#pragma once
#include <algorithm>
#include <cmath>
#include <vector>

struct Kernel {
	static constexpr int PER_LANE = 20;
	static constexpr double DT = 0.2, LANE_END = 450.0, LOOP = 400.0;
	std::vector<double> x, v, a, previous_x;
	int steps_done = 0;

	explicit Kernel(int n = 0) : x(n), v(n), a(n) {
		for (int i = 0; i < n; i++) {
			x[i] = LOOP - (i % PER_LANE) * 12.0;
			v[i] = 5.0 + (i * 7 % 5);
		}
		previous_x = x;
	}

	void step() {
		const double A = 1.5, B = 2.0, two_ab = 2.0 * std::sqrt(A * B);
		const bool red = (steps_done++ / 100) % 2 == 0;
		const int n = int(x.size());
		previous_x = x;
		for (int i = 0; i < n; i++) {
			double gap = 1.0e6, dv = 0.0;
			if (i % PER_LANE) {
				gap = x[i - 1] - 4.5 - x[i];
				dv = v[i] - v[i - 1];
			} else if (red) {
				gap = LANE_END - x[i];
				dv = v[i];
			}
			const double wanted = 2.0 + std::max(0.0, v[i] + v[i] * dv / two_ab);
			const double r = v[i] / 13.9, q = wanted / std::max(gap, 0.1);
			a[i] = std::max(A * (1.0 - r * r * r * r - q * q), -8.0);
		}
		for (int i = 0; i < n; i++) {
			const double next = std::max(0.0, v[i] + a[i] * DT);
			x[i] += 0.5 * (v[i] + next) * DT;
			v[i] = next;
			if (i % PER_LANE == 0 && x[i] > LANE_END && !red) {
				for (int k = i; k < std::min(i + PER_LANE, n); k++) {
					x[k] -= LOOP;
					previous_x[k] -= LOOP; // so drawing between two steps does not sweep back across the screen
				}
			}
		}
	}

	double sum() const {
		double s = 0.0;
		for (double value : x) s += value;
		return s;
	}
};
