/// D bindings for the D-BVH C shim.
///
/// Mirrors include/dbvh_c.h exactly — one opaque struct per handle, one
/// extern(C) declaration per entry point. No D-side wrapping; higher-level
/// RAII / scope-exit helpers belong in a sibling module so the raw surface
/// stays accessible for callers that manage lifetimes manually.
///
/// The struct dbvh_hit_t crosses by VALUE across the C/D boundary; the
/// field layout must match the C declaration in dbvh_c.h precisely. D's
/// alignment rules for plain-old-data structs match C here (no packing
/// difference on x86-64 Linux).
module bvh.c;

extern (C) @nogc nothrow:

/// Opaque BVH handle. Created by dbvh_build, freed by dbvh_free.
struct dbvh_t;

/// Per-ray hit result returned by value from dbvh_raycast.
/// Only meaningful when hit == 1.
struct dbvh_hit_t {
    int  hit; /// 1 = intersection found, 0 = miss
    float t;  /// ray parameter of closest intersection
    uint tri; /// index of the intersected triangle (0-based)
    float u;  /// barycentric u at hit point
    float v;  /// barycentric v at hit point
}

/// Build a BVH over the given triangle mesh. Copies vertex and index data
/// internally — caller may reuse or free its buffers after return.
///
///   vertices_xyz   — interleaved XYZ floats, length = 3 * num_vertices
///   num_vertices   — must be >= 3
///   indices        — flat triangle list, length = 3 * num_triangles (uint)
///   num_triangles  — must be >= 1
///
/// Returns null on invalid input or allocation failure.
dbvh_t* dbvh_build(const(float)* vertices_xyz,
                   int           num_vertices,
                   const(uint)*  indices,
                   int           num_triangles);

/// Cast a ray and find the CLOSEST intersection in [tmin, tmax].
///
///   bvh     — handle from dbvh_build (must be non-null)
///   org     — pointer to 3 floats (ray origin)
///   dir     — pointer to 3 floats (ray direction; need not be unit length)
///   tmin    — minimum ray parameter (use a small epsilon from a surface)
///   tmax    — maximum ray parameter (e.g. float.max for primary rays)
///
/// In C the parameters are declared as `const float org[3]` which decays to
/// a pointer — use `myArray.ptr` on the D side.
/// Check .hit before reading t / tri / u / v.
dbvh_hit_t dbvh_raycast(const(dbvh_t)* bvh,
                         const(float)*  org,
                         const(float)*  dir,
                         float          tmin,
                         float          tmax);

/// Returns 1 if any geometry lies in [tmin, tmax] along the ray, else 0.
/// Semantically equal to dbvh_raycast(...).hit; may be faster in future
/// embree backend via early-exit traversal.
int dbvh_occluded(const(dbvh_t)* bvh,
                  const(float)*  org,
                  const(float)*  dir,
                  float          tmin,
                  float          tmax);

/// Free the handle. Safe to call with null.
void dbvh_free(dbvh_t* bvh);
