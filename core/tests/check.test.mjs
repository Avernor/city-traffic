import assert from "node:assert/strict";
import { test } from "node:test";
import { architectureProblems } from "../check.mjs";

const problems = (text, file = "src/traffic.cpp") => architectureProblems(file, text).length;

test("the core must not know about Godot", () => {
  assert.equal(problems('#include "network.hpp"\n#include <vector>\nint x;'), 0);
  assert.ok(problems("#include <godot_cpp/godot.hpp>"));
  assert.ok(problems("// for Godot"));
  assert.ok(problems("add_subdirectory(godot-cpp)", "CMakeLists.txt"));
});

test("the core uses no outside library", () => {
  assert.ok(problems("#include <boost/graph.hpp>"));
  assert.ok(problems('  #  include "../../app/x.hpp"'));
  assert.ok(problems("find_package(Eigen)", "CMakeLists.txt"));
});

test("simulation code uses only repeatable maths", () => {
  assert.ok(problems("double y = std::pow(x, 4);"));
  assert.ok(problems("std::mt19937 r;"));
  assert.equal(problems("double y = std::sqrt(x);  // not pow"), 0);
  assert.equal(problems("std::chrono::steady_clock::now();", "tools/bench.cpp"), 0);
});
