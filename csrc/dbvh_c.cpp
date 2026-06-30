// D-BVH — C shim implementation over nanort.
//
// Wraps nanort::BVHAccel<float> + TriangleMesh + TriangleSAHPred in an
// opaque handle. Build is one-shot (dbvh_build); subsequent raycast /
// occluded calls are read-only (thread-safe once the build is done).

#include "dbvh_c.h"

// nanort.h is a single-header library. Include the IMPLEMENTATION once
// here by defining the guard-less header (it's not split into .h/.cpp;
// the full implementation lives in the header itself).
#include "../extern/nanort/nanort.h"

#include <vector>
#include <cstring>

// ---------------------------------------------------------------------------
// Internal struct
// ---------------------------------------------------------------------------

struct dbvh {
    // Owned copies of the caller's geometry — BVHAccel holds raw pointers
    // into these, so they must live as long as the handle.
    std::vector<float>        vertices; // packed XYZ, length = 3 * num_verts
    std::vector<unsigned int> indices;  // flat triangles, length = 3 * num_tri
    int                       num_triangles;

    // The BVH itself. Parameterised on float.
    nanort::BVHAccel<float>   accel;
};

// ---------------------------------------------------------------------------
// API implementation
// ---------------------------------------------------------------------------

extern "C" {

dbvh_t* dbvh_build(const float*        vertices_xyz,
                   int                 num_vertices,
                   const unsigned int* indices,
                   int                 num_triangles)
{
    if (!vertices_xyz || num_vertices < 3 || !indices || num_triangles < 1)
        return nullptr;

    dbvh* h = nullptr;
    try {
        h = new dbvh();
    } catch (...) {
        return nullptr;
    }

    // Copy geometry.
    h->num_triangles = num_triangles;
    h->vertices.assign(vertices_xyz, vertices_xyz + 3 * num_vertices);
    h->indices.assign(indices, indices + 3 * num_triangles);

    // Build BVH.
    // TriangleMesh / TriangleSAHPred reference the geometry by pointer —
    // they are only needed during Build() and may be stack-allocated.
    nanort::TriangleMesh<float> mesh(
        h->vertices.data(),
        h->indices.data(),
        sizeof(float) * 3 /* vertex_stride_bytes */);

    nanort::TriangleSAHPred<float> pred(
        h->vertices.data(),
        h->indices.data(),
        sizeof(float) * 3);

    nanort::BVHBuildOptions<float> opts; // defaults: SAH, min_leaf=4

    bool ok = h->accel.Build(
        static_cast<unsigned int>(num_triangles),
        mesh,
        pred,
        opts);

    if (!ok) {
        delete h;
        return nullptr;
    }

    return h;
}

dbvh_hit_t dbvh_raycast(const dbvh_t*  bvh,
                         const float    org[3],
                         const float    dir[3],
                         float          tmin,
                         float          tmax)
{
    dbvh_hit_t result;
    result.hit = 0;
    result.t   = 0.0f;
    result.tri = 0;
    result.u   = 0.0f;
    result.v   = 0.0f;

    if (!bvh) return result;

    nanort::Ray<float> ray;
    ray.org[0] = org[0]; ray.org[1] = org[1]; ray.org[2] = org[2];
    ray.dir[0] = dir[0]; ray.dir[1] = dir[1]; ray.dir[2] = dir[2];
    ray.min_t  = tmin;
    ray.max_t  = tmax;

    nanort::TriangleIntersector<float> intersector(
        bvh->vertices.data(),
        bvh->indices.data(),
        sizeof(float) * 3);

    nanort::TriangleIntersection<float> isect;
    bool hit = bvh->accel.Traverse(ray, intersector, &isect);

    if (hit) {
        result.hit = 1;
        result.t   = isect.t;
        result.tri = isect.prim_id;
        result.u   = isect.u;
        result.v   = isect.v;
    }

    return result;
}

int dbvh_occluded(const dbvh_t* bvh,
                  const float   org[3],
                  const float   dir[3],
                  float         tmin,
                  float         tmax)
{
    // Reuse raycast: any hit = occluded.
    return dbvh_raycast(bvh, org, dir, tmin, tmax).hit;
}

void dbvh_free(dbvh_t* bvh)
{
    delete bvh;  // safe on nullptr per C++ standard
}

} // extern "C"
