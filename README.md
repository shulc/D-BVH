# D-BVH

Static D bindings for a thin C shim around [nanort](https://github.com/lighttransport/nanort) —
a single-header, MIT-licensed BVH library for ray picking and intersection.

## Upstream pin

nanort has no release tags. This repository pins **master commit
`cdf474ae9176b87a9334c858bb06c9e028ed0e0d`** (recorded as the `extern/nanort`
gitlink in the parent index). `git submodule update --init` (run automatically
by dub's `preBuildCommands`) always resets to that gitlink, so the build is
reproducible regardless of upstream changes.

## Layout

```
include/dbvh_c.h        C API header (opaque handle + 4 entry points)
csrc/dbvh_c.cpp         Implementation (wraps nanort::BVHAccel<float>)
CMakeLists.txt          Builds static lib libdbvh_c.a (C++11, PIC, no shared)
dub.json                D package — preBuildCommands invoke cmake
source/bvh/c.d          D bindings (1:1 mirror of dbvh_c.h)
examples/raycast.d      Smoke test: unit cube, hit + miss + occlusion
extern/nanort/          Submodule (pinned commit above)
```

## C API

```c
// Build a BVH over a triangle soup. Copies geometry — input buffers
// may be freed after this returns. Returns NULL on failure.
dbvh_t* dbvh_build(const float* vertices_xyz, int num_vertices,
                   const unsigned int* indices, int num_triangles);

// Find the closest intersection in [tmin, tmax].
// Check .hit before reading .t / .tri / .u / .v.
typedef struct { int hit; float t; unsigned int tri; float u, v; } dbvh_hit_t;
dbvh_hit_t dbvh_raycast(const dbvh_t*, const float org[3],
                         const float dir[3], float tmin, float tmax);

// Returns 1 if any geometry is in [tmin, tmax] along the ray.
int dbvh_occluded(const dbvh_t*, const float org[3],
                  const float dir[3], float tmin, float tmax);

// Free the handle (safe on NULL).
void dbvh_free(dbvh_t*);
```

## First build

Prerequisites: CMake ≥ 3.14, a C++11 compiler (g++ / clang++), DMD or LDC, dub.

```bash
git clone <this-repo> D-BVH
cd D-BVH
git submodule update --init          # pins extern/nanort to the recorded gitlink
dub build                            # builds libdbvh_c.a + D library config
dub run --config=raycast             # builds + runs the smoke test
```

dub's `preBuildCommands` run `git submodule update --init` + cmake + `make
--target dbvh_c` automatically on every build so callers never need to invoke
cmake manually.

## Static linking verification

The raycast example is statically linked — `ldd` should report no
nanort/BVH shared object:

```
$ ldd raycast | grep -i bvh
(no output — correct)
```

## Future backends

The C API (`include/dbvh_c.h`) is intentionally backend-agnostic. The current
implementation uses **nanort** (MIT, single-header, zero dependencies) as the
primary backend. **[Intel Embree](https://github.com/embree/embree)** is a
natural future alternative — it offers GPU support, curve primitives, and
hardware traversal on newer Intel CPUs — and can be wired behind the same four
entry points without changing any D or caller code. Embree is not vendored
now; add it as a second submodule + a `dub.json` configuration when needed.

## License

MIT — see [LICENSE](LICENSE). nanort is also MIT, see
[extern/nanort/LICENSE](extern/nanort/LICENSE).
