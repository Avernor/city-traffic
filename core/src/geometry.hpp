// Points and directions. Screen axes: x to the right, y down.
#pragma once
#include <cmath>
#include <vector>

namespace traffic {

struct Vec2 {
  double x = 0, y = 0;
};

inline Vec2 operator+(Vec2 a, Vec2 b) { return {a.x + b.x, a.y + b.y}; }
inline Vec2 operator-(Vec2 a, Vec2 b) { return {a.x - b.x, a.y - b.y}; }
inline Vec2 operator*(Vec2 a, double s) { return {a.x * s, a.y * s}; }
inline double dot(Vec2 a, Vec2 b) { return a.x * b.x + a.y * b.y; }
inline double cross(Vec2 a, Vec2 b) { return a.x * b.y - a.y * b.x; }  // Positive: b is to the right of a.
inline double norm(Vec2 a) { return std::sqrt(dot(a, a)); }
inline Vec2 unit(Vec2 a) { return a * (1 / norm(a)); }
inline Vec2 rightOf(Vec2 d) { return {-d.y, d.x}; }
inline double measure(const std::vector<Vec2>& points) {
  double sum = 0;
  for (size_t i = 1; i < points.size(); i++) sum += norm(points[i] - points[i - 1]);
  return sum;
}

}  // namespace traffic
