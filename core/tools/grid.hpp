// Scenario text for a square grid of junctions with a gate at the end of every street. For tests and
// benchmarks.
#pragma once
#include <sstream>
#include <string>
#include <vector>

inline std::string grid(int size, double perHour, const std::string& control, int lanes, double block) {
  std::ostringstream s;
  auto name = [](int x, int y) { return "n" + std::to_string(x) + "_" + std::to_string(y); };
  std::vector<std::string> gates;
  for (int y = 0; y < size; y++)
    for (int x = 0; x < size; x++)
      s << "node " << name(x, y) << " " << x * block << " " << y * block << control << "\n";
  auto road = [&](const std::string& a, const std::string& b) {
    s << "road " << a << " " << b << " lanes " << lanes << " speed 50\n";
  };
  auto gate = [&](const std::string& g, double x, double y, const std::string& to) {
    s << "node " << g << " " << x << " " << y << "\n";
    road(g, to);
    gates.push_back(g);
  };
  for (int i = 0; i < size; i++) {
    const std::string n = std::to_string(i);
    gate("w" + n, -200, i * block, name(0, i));
    gate("e" + n, (size - 1) * block + 200, i * block, name(size - 1, i));
    gate("t" + n, i * block, -200, name(i, 0));
    gate("b" + n, i * block, (size - 1) * block + 200, name(i, size - 1));
    for (int j = 1; j < size; j++) road(name(j - 1, i), name(j, i)), road(name(i, j - 1), name(i, j));
  }
  for (size_t i = 0; i < gates.size(); i++)
    for (size_t k : {i + 1, i + 3, i + 6})
      if (gates[k % gates.size()] != gates[i])
        s << "demand " << gates[i] << " " << gates[k % gates.size()] << " " << perHour << "\n";
  return s.str();
}
