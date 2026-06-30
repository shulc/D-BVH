/// D-BVH smoke test — unit cube, straight-on hit + miss + occlusion.
///
/// Builds a BVH over a triangulated unit cube (8 vertices, 12 triangles),
/// fires three rays, and asserts the expected geometry:
///
///   1. Straight-on hit:  ray from (0,0,2) along -Z hits the +Z face at t=1.5;
///                        the barycentric coords land in [0,1].
///   2. Clear miss:       ray from (0,0,2) along +Z never reaches the cube.
///   3. Occlusion check:  dbvh_occluded agrees with dbvh_raycast on both rays.
///
/// Build and run via the 'raycast' dub configuration:
///   cd /home/ashagarov/Code/D-BVH && dub run --config=raycast
module raycast;

import std.stdio  : writefln, writeln;
import std.math   : fabs;
import bvh.c;

// ---------------------------------------------------------------------------
// Unit cube geometry [-0.5, 0.5]^3
// 8 vertices, 12 triangles (2 per face, CCW winding from outside).
// ---------------------------------------------------------------------------

immutable float[24] cubeVerts = [
//   x      y      z
    -0.5f, -0.5f, -0.5f,  // 0
     0.5f, -0.5f, -0.5f,  // 1
    -0.5f,  0.5f, -0.5f,  // 2
     0.5f,  0.5f, -0.5f,  // 3
    -0.5f, -0.5f,  0.5f,  // 4
     0.5f, -0.5f,  0.5f,  // 5
    -0.5f,  0.5f,  0.5f,  // 6
     0.5f,  0.5f,  0.5f,  // 7
];

// Two triangles per face; winding is CCW when viewed from outside the cube.
// Face order: +Z, -Z, +X, -X, +Y, -Y.
immutable uint[36] cubeIndices = [
    // +Z face (z = 0.5): verts 4 5 6 7  — triangles 0, 1
    4, 5, 7,   // tri 0
    4, 7, 6,   // tri 1
    // -Z face (z = -0.5): verts 0 1 2 3 — triangles 2, 3
    1, 0, 2,   // tri 2
    1, 2, 3,   // tri 3
    // +X face (x = 0.5): verts 1 3 5 7 — triangles 4, 5
    1, 3, 7,   // tri 4
    1, 7, 5,   // tri 5
    // -X face (x = -0.5): verts 0 2 4 6 — triangles 6, 7
    2, 0, 4,   // tri 6
    2, 4, 6,   // tri 7
    // +Y face (y = 0.5): verts 2 3 6 7 — triangles 8, 9
    3, 2, 6,   // tri 8
    3, 6, 7,   // tri 9
    // -Y face (y = -0.5): verts 0 1 4 5 — triangles 10, 11
    0, 1, 5,   // tri 10
    0, 5, 4,   // tri 11
];

void main()
{
    // -----------------------------------------------------------------------
    // Build BVH
    // -----------------------------------------------------------------------
    dbvh_t* bvh = dbvh_build(cubeVerts.ptr, 8, cubeIndices.ptr, 12);
    assert(bvh !is null, "dbvh_build returned null — build failed");
    scope (exit) dbvh_free(bvh);

    writeln("BVH built over unit cube (8 verts, 12 tris).");

    // -----------------------------------------------------------------------
    // Test 1: straight-on hit
    //   Ray origin (0,0,2), direction (0,0,-1), tmin=1e-4, tmax=100.
    //   The +Z face sits at z=0.5; expected t = 2.0 - 0.5 = 1.5.
    //   Hit point (0,0,0.5) lies at the face centre.
    //   For tri 0 — verts 4,5,7 = (-0.5,-0.5,0.5),(0.5,-0.5,0.5),(0.5,0.5,0.5):
    //     Möller–Trumbore barycentrics u=0, v=0.5 via:
    //       P = (1-u-v)*V0 + u*V1 + v*V2
    //       X: -0.5+u+v = 0  → u+v = 0.5
    //       Y: -0.5+v    = 0  → v   = 0.5, u = 0
    // -----------------------------------------------------------------------
    float[3] org_hit = [0.0f, 0.0f, 2.0f];
    float[3] dir_hit = [0.0f, 0.0f, -1.0f];

    dbvh_hit_t h = dbvh_raycast(bvh, org_hit.ptr, dir_hit.ptr, 1e-4f, 100.0f);

    writefln("Hit test:  hit=%d  t=%.6f  tri=%u  u=%.6f  v=%.6f",
             h.hit, h.t, h.tri, h.u, h.v);

    assert(h.hit == 1, "expected hit == 1");

    // The +Z face is tris 0 and 1; the face centre falls inside tri 0.
    assert(h.tri == 0 || h.tri == 1,
           "expected hit triangle on +Z face (0 or 1), got " ~ h.tri.stringof);

    // t should be 1.5 within floating-point tolerance.
    assert(fabs(h.t - 1.5f) < 1e-4f,
           "expected t ≈ 1.5, got " ~ h.t.stringof);

    // Barycentrics must lie in [0,1] and sum to ≤ 1.
    assert(h.u >= 0.0f && h.u <= 1.0f, "u out of [0,1]");
    assert(h.v >= 0.0f && h.v <= 1.0f, "v out of [0,1]");
    assert(h.u + h.v <= 1.0f + 1e-5f,  "u+v > 1");

    // -----------------------------------------------------------------------
    // Test 2: clear miss
    //   Same origin, direction (0,0,+1) — the ray goes away from the cube.
    // -----------------------------------------------------------------------
    float[3] dir_miss = [0.0f, 0.0f, 1.0f];

    dbvh_hit_t m = dbvh_raycast(bvh, org_hit.ptr, dir_miss.ptr, 1e-4f, 100.0f);

    writefln("Miss test: hit=%d", m.hit);

    assert(m.hit == 0, "expected miss, but dbvh_raycast returned hit");

    // -----------------------------------------------------------------------
    // Test 3: occlusion
    //   dbvh_occluded must agree with dbvh_raycast.
    // -----------------------------------------------------------------------
    int occ_hit  = dbvh_occluded(bvh, org_hit.ptr, dir_hit.ptr,  1e-4f, 100.0f);
    int occ_miss = dbvh_occluded(bvh, org_hit.ptr, dir_miss.ptr, 1e-4f, 100.0f);

    writefln("Occluded (hit ray):  %d  (expected 1)", occ_hit);
    writefln("Occluded (miss ray): %d  (expected 0)", occ_miss);

    assert(occ_hit  == 1, "occluded should return 1 for a hitting ray");
    assert(occ_miss == 0, "occluded should return 0 for a missing ray");

    // -----------------------------------------------------------------------
    // All good.
    // -----------------------------------------------------------------------
    writeln("All assertions passed.");
}
