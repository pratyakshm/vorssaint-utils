# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Vorssaint
#
# Models the OnePlus Buds 3 (both buds and the closed case) from their published
# dimensions and writes Resources/Models/buds.usdc. Nothing is traced or
# downloaded: no free model of these buds exists, so the shapes are described
# here as distance fields and profile curves.
#
#   uv run --python 3.12 --with numpy --with scikit-image --with usd-core Tools/make-buds-model.py
#
# Millimetres. The right bud stands on its stem (+y up) with the outside facing
# +z and the ear tip toward +x; the left one is its mirror image. The case
# lies on its back: +z is the top of the lid, -y the front edge.

import sys
from pathlib import Path

import numpy as np
from pxr import Gf, Usd, UsdGeom, Vt
from skimage.measure import marching_cubes

OUT = Path(__file__).resolve().parent.parent / "Resources" / "Models" / "buds.usdc"


# --- Distance fields ---------------------------------------------------------

def length(*parts):
    return np.sqrt(sum(p * p for p in parts))


def smooth_union(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smooth_cut(a, b, k):
    return -smooth_union(-a, -b, k)


def ellipsoid(p, center, radii):
    q = [(p[i] - center[i]) for i in range(3)]
    k0 = length(*[q[i] / radii[i] for i in range(3)])
    k1 = length(*[q[i] / radii[i] ** 2 for i in range(3)])
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)


def tube(p, points, radii, squash=1.0):
    """A chain of round cones, flattened along z by `squash`."""
    result = None
    x, y, z = p[0], p[1], p[2] / squash
    for (a, ra), (b, rb) in zip(zip(points, radii), zip(points[1:], radii[1:])):
        a = np.array([a[0], a[1], a[2] / squash])
        b = np.array([b[0], b[1], b[2] / squash])
        ab = b - a
        t = ((x - a[0]) * ab[0] + (y - a[1]) * ab[1] + (z - a[2]) * ab[2]) / ab.dot(ab)
        t = np.clip(t, 0, 1)
        d = length(x - a[0] - t * ab[0], y - a[1] - t * ab[1], z - a[2] - t * ab[2]) - (ra + (rb - ra) * t)
        result = d if result is None else np.minimum(result, d)
    return result


def body(p):
    """The whole bud without its tip: stem, the bend over the top, the head."""
    # The bend, sampled finely so the chain of cones reads as one curve.
    angles = np.linspace(np.pi, np.pi * 0.16, 72)
    arc = [(5.3 + 5.3 * np.cos(t), 22.6 + 5.6 * np.sin(t), -0.4 - 1.5 * (1 - t / np.pi) ** 1.5) for t in angles]
    path = [(0, -6, 0)] + arc
    radii = [3.5] + list(np.linspace(3.5, 3.2, len(arc)))
    stem = tube(p, path, radii, squash=0.92)
    # Flat foot with a softened edge.
    stem = smooth_cut(stem, 0.0 - p[1], 0.9)
    head = ellipsoid(p, (5.9, 23.1, -5.6), (8.6, 8.5, 6.9))
    bulb = ellipsoid(p, (8.6, 22.0, -3.6), (5.6, 5.4, 4.4))
    return smooth_union(smooth_union(head, bulb, 2.0), stem, 1.3)


def seam(p):
    """Where the polished shell ends and the matte ear side begins."""
    return p[2] + 3.5 + 0.10 * p[0]


# Each part is a surface and the region that cuts it.
def shell():
    return body, lambda p: -seam(p)


def ear_side():
    return lambda p: body(p) + 0.14, lambda p: seam(p) - 0.5


def stadium(p, center, along, normal, half, radius):
    """A pill-shaped prism through the surface along `normal`."""
    n = np.array(normal, float); n /= np.linalg.norm(n)
    u = np.array(along, float); u -= n * u.dot(n); u /= np.linalg.norm(u)
    v = np.cross(n, u)
    q = [p[i] - center[i] for i in range(3)]
    du = sum(q[i] * u[i] for i in range(3))
    dv = sum(q[i] * v[i] for i in range(3))
    dn = sum(q[i] * n[i] for i in range(3))
    flat = length(np.maximum(np.abs(du) - half, 0), dv) - radius
    return np.maximum(flat, np.abs(dn) - 2.6)


def inlay(region, lift=0.05):
    """A patch of the surface itself, raised a hair so it covers it."""
    return lambda p: body(p) - lift, region


BUD_PARTS = {
    "shell": (shell(), ((-5, 19), (-1, 33), (-6, 6)), 0.42),
    "ear": (ear_side(), ((-5, 19), (10, 34), (-15, 0)), 0.5),
    "foot": (inlay(lambda p: p[1] - 0.42), ((-5, 5), (-1, 2), (-5, 5)), 0.25),
    "pad": (inlay(lambda p: stadium(p, (-2.4, 14.4, 2.2), (0, 1, 0), (-0.75, 0, 0.66), 3.2, 1.55), 0.03),
            ((-5, 2), (8, 21), (-2, 5)), 0.22),
    "slot": (inlay(lambda p: stadium(p, (1.6, 27.0, 2.4), (1, 0.42, 0), (-0.25, 0.55, 0.8), 1.25, 0.62)),
             ((-4, 6), (23, 32), (-2, 5)), 0.14),
    "contact": (inlay(lambda p: stadium(p, (8.4, 28.0, -10.4), (1, 0, 0), (0, 0, 1), 0, 0.78), 0.0),
                ((6, 11), (25, 31), (-14, -6)), 0.16),
    "contact2": (inlay(lambda p: stadium(p, (5.8, 22.4, -12.5), (1, 0, 0), (0, 0, 1), 0, 0.82), 0.0),
                 ((4, 8), (20, 25), (-14, -9)), 0.16),
    "sensor": (inlay(lambda p: stadium(p, (4.6, 26.9, -11.5), (0.35, 1, 0), (0, 0, 1), 0.65, 0.72), 0.0),
               ((2, 8), (23, 31), (-14, -7)), 0.16),
}


def gradient(field, points, step=0.02):
    axes = []
    for i in range(3):
        d = np.zeros(3); d[i] = step
        axes.append(field((points + d).T) - field((points - d).T))
    g = np.stack(axes, axis=1) / (2 * step)
    return g


def pull(field, vertices, reach):
    """One Newton step onto the field's surface."""
    g = gradient(field, vertices)
    square = np.maximum((g * g).sum(axis=1), 0.2)
    move = (field(vertices.T) / square)[:, None] * g
    return vertices - np.clip(move, -reach, reach)


def polygonize(part, box, cell):
    surface, cut = part
    axes = [np.arange(lo, hi + cell, cell) for lo, hi in box]
    grid = np.meshgrid(*axes, indexing="ij")
    vertices, faces, _, _ = marching_cubes(np.maximum(surface(grid), cut(grid)), 0.0, spacing=(cell,) * 3)
    vertices = vertices + np.array([a[0] for a in axes])
    # Only the skin is kept: the cut's own face sits inside the bud.
    inside = np.abs(surface(vertices.T)) < cell * 0.9
    faces = faces[inside[faces].all(axis=1)]
    # Each vertex goes onto the exact surface and takes its true normal, so
    # reflections stay smooth however coarse the triangles are. A vertex at
    # the edge of the part goes onto the cut line as well, which keeps the
    # edge a clean curve instead of a staircase.
    edge = np.abs(cut(vertices.T)) < cell * 0.8
    for _ in range(6):
        vertices = pull(surface, vertices, cell * 0.5)
        vertices[edge] = pull(cut, vertices[edge], cell * 0.5)
    vertices = pull(surface, vertices, cell * 0.5)
    normals = gradient(surface, vertices)
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1e-9)
    corners = vertices[faces]
    face_normals = np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0])
    area = np.linalg.norm(face_normals, axis=1)
    if (face_normals * normals[faces[:, 0]]).sum() < 0:
        faces = faces[:, ::-1]
    faces = faces[area > 1e-7]
    used, faces = np.unique(faces, return_inverse=True)
    return vertices[used], normals[used], faces.reshape(-1, 3)


# --- Profile surfaces --------------------------------------------------------

def surface(grid, closed_u=False, flip=False):
    """Triangles over a (rows, columns, 3) grid with normals from the grid."""
    rows, columns, _ = grid.shape
    du = np.gradient(grid, axis=0)
    if closed_u:
        dv = (np.roll(grid, -1, axis=1) - np.roll(grid, 1, axis=1)) / 2
    else:
        dv = np.gradient(grid, axis=1)
    normals = np.cross(du, dv)
    size = np.linalg.norm(normals, axis=2, keepdims=True)
    # A pole has no width; it takes the average of the ring beside it.
    for row, near in ((0, 1), (rows - 1, rows - 2)):
        if size[row].max() < 1e-6 or np.ptp(grid[row], axis=0).max() < 1e-6:
            average = normals[near].mean(axis=0)
            normals[row] = average
            size[row] = np.linalg.norm(average)
    normals = normals / np.maximum(size, 1e-12)
    index = np.arange(rows * columns).reshape(rows, columns)
    right = np.roll(index, -1, axis=1) if closed_u else index[:, 1:]
    left = index if closed_u else index[:, :-1]
    a, b, c, d = left[:-1], right[:-1], right[1:], left[1:]
    faces = np.concatenate([np.stack([a, d, c], -1).reshape(-1, 3), np.stack([a, c, b], -1).reshape(-1, 3)])
    points, normals = grid.reshape(-1, 3), normals.reshape(-1, 3)
    if flip:
        faces, normals = faces[:, ::-1], -normals
    corners = points[faces]
    area = np.linalg.norm(np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]), axis=1)
    return points, normals, faces[area > 1e-7]


def rounded(profile, radius, samples=6):
    """A polyline with its inner corners replaced by small arcs."""
    result = [np.array(profile[0], float)]
    for before, corner, after in zip(profile, profile[1:], profile[2:]):
        before, corner, after = (np.array(v, float) for v in (before, corner, after))
        into, out = corner - before, after - corner
        reach = min(radius, np.linalg.norm(into) * 0.45, np.linalg.norm(out) * 0.45)
        start = corner - into / np.linalg.norm(into) * reach
        end = corner + out / np.linalg.norm(out) * reach
        for t in np.linspace(0, 1, samples):
            result.append((1 - t) ** 2 * start + 2 * t * (1 - t) * corner + t ** 2 * end)
    result.append(np.array(profile[-1], float))
    return np.array(result)


def ear_tip():
    """The silicone tip: a mushroom turned around its own axis."""
    profile = rounded([(3.0, 1.2), (5.9, 0.2), (6.55, 0.9), (6.2, 3.2), (5.35, 5.4), (4.3, 6.9),
                       (3.2, 7.3), (2.35, 6.9), (2.1, 5.6), (2.0, 2.0)], 0.9)
    angles = np.linspace(0, 2 * np.pi, 64, endpoint=False)
    axis = np.array([0.84, -0.36, -0.41]); axis /= np.linalg.norm(axis)
    side = np.cross(axis, (0, 0, 1.0)); side /= np.linalg.norm(side)
    up = np.cross(axis, side)
    base = np.array([11.2, 20.5, -7.4])
    grid = np.array([[base + axis * t + r * (np.cos(a) * side + np.sin(a) * up) for a in angles]
                     for r, t in profile])
    points, normals, faces = surface(grid, closed_u=True)
    outward = ((points - base - axis * 3) * normals).sum()
    return surface(grid, closed_u=True, flip=outward < 0)


HALF_WIDTH, HALF_DEPTH, CORNER = 29.35, 25.05, 4.6


def outline(count=168):
    """The case seen from above: a superellipse, evenly walked."""
    t = np.linspace(0, 2 * np.pi, 4000, endpoint=False)
    c, s = np.cos(t), np.sin(t)
    x = HALF_WIDTH * np.sign(c) * np.abs(c) ** (2 / CORNER)
    y = HALF_DEPTH * np.sign(s) * np.abs(s) ** (2 / CORNER)
    steps = np.hypot(np.diff(x, append=x[0]), np.diff(y, append=y[0]))
    walked = np.concatenate([[0], np.cumsum(steps)[:-1]])
    at = np.linspace(0, steps.sum(), count, endpoint=False)
    return np.stack([np.interp(at, walked, x), np.interp(at, walked, y)], axis=1)


def case_half(sign, wall, crown):
    """Wall, a crisp shoulder, then a dome that flattens toward the middle."""
    scale = np.concatenate([[1.0], 1 - np.linspace(0, 1, 40) ** 1.7])[1:]
    dome = [(s, wall + crown * (1 - s ** 6.0)) for s in scale]
    profile = [(0.975, 0.12), (1.0, 0.34), (1.0, wall)] + dome[1:]
    head = rounded(profile[:4], 0.5)[:-1]
    curve = np.concatenate([head, np.array(dome[1:])])
    ring = outline()
    grid = np.array([[(x * s, y * s, sign * z) for x, y in ring] for s, z in curve])
    points, normals, _ = surface(grid, closed_u=True)
    outward = (points * normals).sum()
    return surface(grid, closed_u=True, flip=outward < 0)


def case_seam():
    ring = outline()
    grid = np.array([[(x * 0.978, y * 0.978, z) for x, y in ring] for z in (-0.5, 0.5)])
    points, normals, _ = surface(grid, closed_u=True)
    return surface(grid, closed_u=True, flip=(points[:, :2] * normals[:, :2]).sum() < 0)


def front_wall(x, lift):
    return -HALF_DEPTH * (1 - (np.abs(x) / HALF_WIDTH) ** CORNER) ** (1 / CORNER) - lift


def front_pill(half, radius, z, lift=0.04):
    """A pill lying on the front wall."""
    angles = np.linspace(0, 2 * np.pi, 48, endpoint=False)
    rim = [(np.sign(np.cos(a)) * half + radius * np.cos(a), z + radius * np.sin(a)) for a in angles]
    grid = np.array([[(x * k, front_wall(x * k, lift), z + (v - z) * k) for x, v in rim] for k in (0, 0.5, 1)])
    points, normals, _ = surface(grid, closed_u=True)
    return surface(grid, closed_u=True, flip=normals[:, 1].sum() > 0)


# --- Output ------------------------------------------------------------------

def write(stage, path, mesh):
    points, normals, faces = mesh
    prim = UsdGeom.Mesh.Define(stage, path)
    prim.CreateSubdivisionSchemeAttr("none")
    prim.CreatePointsAttr(Vt.Vec3fArray.FromNumpy(points.astype(np.float32)))
    prim.CreateNormalsAttr(Vt.Vec3fArray.FromNumpy(normals.astype(np.float32)))
    prim.SetNormalsInterpolation("vertex")
    prim.CreateFaceVertexCountsAttr(Vt.IntArray.FromNumpy(np.full(len(faces), 3, np.int32)))
    prim.CreateFaceVertexIndicesAttr(Vt.IntArray.FromNumpy(faces.astype(np.int32).ravel()))
    low, high = points.min(axis=0), points.max(axis=0)
    prim.CreateExtentAttr([Gf.Vec3f(*map(float, low)), Gf.Vec3f(*map(float, high))])
    print(f"{path:18} {len(points):6} vertices {len(faces):6} faces  "
          f"{np.round(low, 1)} .. {np.round(high, 1)}")


def mirrored(mesh):
    points, normals, faces = mesh
    return points * (-1, 1, 1), normals * (-1, 1, 1), faces[:, ::-1]


def main():
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.unlink(missing_ok=True)
    stage = Usd.Stage.CreateNew(str(OUT))
    UsdGeom.SetStageUpAxis(stage, UsdGeom.Tokens.y)
    root = UsdGeom.Xform.Define(stage, "/buds")
    stage.SetDefaultPrim(root.GetPrim())
    parts = {name: polygonize(*part) for name, part in BUD_PARTS.items()}
    parts["tip"] = ear_tip()
    for side in ("left", "right"):
        UsdGeom.Xform.Define(stage, f"/buds/{side}")
        for name, mesh in parts.items():
            write(stage, f"/buds/{side}/{name}", mirrored(mesh) if side == "left" else mesh)
    UsdGeom.Xform.Define(stage, "/buds/case")
    write(stage, "/buds/case/lid", case_half(1, 4.2, 6.8))
    write(stage, "/buds/case/base", case_half(-1, 4.6, 7.8))
    write(stage, "/buds/case/seam", case_seam())
    write(stage, "/buds/case/latch", front_pill(9.5, 0.75, -1.35))
    write(stage, "/buds/case/lamp", front_pill(0, 0.42, -3.4))
    stage.GetRootLayer().Save()
    print(OUT, OUT.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    sys.exit(main())
