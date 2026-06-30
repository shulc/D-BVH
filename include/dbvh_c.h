// D-BVH — C shim around nanort's BVHAccel<float>.
//
// All entry points are extern "C" so this header binds cleanly from D
// via extern(C). No C++ types cross the boundary; opaque handles hide
// the nanort internals. The backend is nanort (MIT, single-header C++).
// embree is a future alternative behind this same API — see README.md.
//
// Build: cmake produces a static lib `libdbvh_c.a` in build/.
//        dub preBuildCommands invoke cmake automatically.

#ifndef DBVH_C_H
#define DBVH_C_H

#ifdef __cplusplus
extern "C" {
#endif

/// Opaque handle wrapping a built BVH + its associated geometry copies.
/// Lifetime: dbvh_build → {dbvh_raycast, dbvh_occluded}* → dbvh_free.
typedef struct dbvh dbvh_t;

/// Build a BVH over a triangle mesh. Copies the vertex and index data
/// internally — the caller may free or reuse the input buffers after
/// this returns.
///
///   vertices_xyz   — interleaved XYZ floats, length 3 * num_vertices
///   num_vertices   — vertex count (>= 3)
///   indices        — 3 * num_triangles unsigned ints, CCW or CW
///   num_triangles  — triangle count (>= 1)
///
/// Returns NULL on invalid input (zero counts, allocation failure).
dbvh_t* dbvh_build(const float*        vertices_xyz,
                   int                 num_vertices,
                   const unsigned int* indices,
                   int                 num_triangles);

/// Per-ray hit record returned by value from dbvh_raycast.
/// Fields are only meaningful when hit == 1.
typedef struct {
    int          hit; ///< 1 = intersection found, 0 = miss
    float        t;   ///< ray parameter of closest intersection
    unsigned int tri; ///< index of intersected triangle (0-based)
    float        u;   ///< barycentric coordinate u at hit
    float        v;   ///< barycentric coordinate v at hit
} dbvh_hit_t;

/// Cast a ray and find the CLOSEST intersection in [tmin, tmax].
///
///   bvh       — handle from dbvh_build; must be non-NULL
///   org[3]    — ray origin (world space)
///   dir[3]    — ray direction (need not be normalised; used as-is by nanort)
///   tmin      — minimum ray parameter (>= 0; use a small epsilon for shadow
///               rays cast from a surface to avoid self-intersection)
///   tmax      — maximum ray parameter (e.g. FLT_MAX for primary rays)
///
/// Returns a dbvh_hit_t; check .hit first.
dbvh_hit_t dbvh_raycast(const dbvh_t*  bvh,
                         const float    org[3],
                         const float    dir[3],
                         float          tmin,
                         float          tmax);

/// Test whether ANY geometry lies between [tmin, tmax] along the ray.
/// Semantically equivalent to dbvh_raycast(...).hit but may be faster
/// in future embree backend (earlyout). Current nanort backend traverses
/// to the nearest hit and discards the detail.
///
/// Returns 1 if occluded, 0 otherwise.
int dbvh_occluded(const dbvh_t* bvh,
                  const float   org[3],
                  const float   dir[3],
                  float         tmin,
                  float         tmax);

/// Free all memory associated with the handle. Safe to call with NULL.
void dbvh_free(dbvh_t* bvh);

#ifdef __cplusplus
}  // extern "C"
#endif

#endif  // DBVH_C_H
