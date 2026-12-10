"""Cut the two Meshy surfaces and bridge the collar without remeshing the face."""

from dataclasses import dataclass

import bpy
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components


@dataclass
class Surface:
    vertices: np.ndarray
    faces: np.ndarray
    uv: np.ndarray

    @classmethod
    def from_object(cls, obj):
        mesh = obj.data
        if len(mesh.loops) != 3 * len(mesh.polygons):
            raise ValueError("The source must be a triangulated FBX.")
        vertices = np.empty((len(mesh.vertices), 3), dtype=np.float32)
        mesh.vertices.foreach_get("co", vertices.ravel())
        faces = np.empty((len(mesh.polygons), 3), dtype=np.int32)
        mesh.loops.foreach_get("vertex_index", faces.ravel())
        uv = np.empty((len(mesh.polygons), 3, 2), dtype=np.float32)
        mesh.uv_layers.active.uv.foreach_get("vector", uv.ravel())
        matrix = np.array(obj.matrix_world, dtype=np.float32)
        vertices = vertices @ matrix[:3, :3].T + matrix[:3, 3]
        return cls(vertices, faces, uv)


@dataclass
class Cut:
    surface: Surface
    rim: list
    rim_uv: dict


def retain_hair(obj, surface, distance):
    """Keep curls that cross the neck plane and end above the folded costume."""
    lower = np.flatnonzero(distance < 0)
    mapping = np.full(len(distance), -1, dtype=np.int32)
    mapping[lower] = np.arange(len(lower), dtype=np.int32)
    edges = np.empty((len(obj.data.edges), 2), dtype=np.int32)
    obj.data.edges.foreach_get("vertices", edges.ravel())
    edges = mapping[edges]
    edges = edges[(edges >= 0).all(axis=1)]
    graph = coo_matrix(
        (np.ones(len(edges), dtype=np.uint8), edges.T),
        shape=(len(lower), len(lower)),
    ).tocsr()
    _, labels = connected_components(graph, directed=False)
    counts = np.bincount(labels)
    main = counts.argmax()
    preserved = []
    for label in np.unique(labels):
        if label == main:
            continue
        indices = lower[labels == label]
        bounds = surface.vertices[indices]
        if bounds[:, 2].min() >= 0.586:
            distance[indices] = -distance[indices]
            preserved.append(len(indices))
    print(f"B3 components kept below the neck plane: {sorted(preserved, reverse=True)}", flush=True)


def boundary_cycles(edges):
    cycles = []
    unseen = set(edges)
    while unseen:
        start = next(iter(unseen))
        loop = [start]
        unseen.remove(start)
        vertex = edges[start]
        while vertex != start:
            if vertex not in unseen:
                raise ValueError("Cut did not produce closed boundary rings.")
            loop.append(vertex)
            unseen.remove(vertex)
            vertex = edges[vertex]
        cycles.append(loop)
    return sorted(cycles, key=len, reverse=True)


def cut_surface(surface, distance):
    """Clip crossing triangles and interpolate UVs on their exact intersections."""
    vertices, faces, uv = surface.vertices, surface.faces, surface.uv
    inside = distance >= 0
    retained = np.flatnonzero(inside)
    remap = np.full(len(vertices), -1, dtype=np.int32)
    remap[retained] = np.arange(len(retained), dtype=np.int32)
    disposition = inside[faces].sum(axis=1)
    complete = disposition == 3
    crossing = np.flatnonzero((disposition > 0) & ~complete)
    clipped_vertices, clipped_faces, clipped_uv = [], [], []
    edges, rim, rim_uv = {}, {}, {}
    for index in crossing:
        face = faces[index]
        face_uv = uv[index]
        polygon, texcoords = [], []
        for end in range(3):
            start = (end - 1) % 3
            a, b = face[start], face[end]
            if inside[a] != inside[b]:
                t = distance[a] / (distance[a] - distance[b])
                key = min(a, b), max(a, b)
                if key not in edges:
                    edges[key] = len(retained) + len(clipped_vertices)
                    clipped_vertices.append((1 - t) * vertices[a] + t * vertices[b])
                polygon.append(edges[key])
                texcoords.append((1 - t) * face_uv[start] + t * face_uv[end])
            if inside[b]:
                polygon.append(remap[b])
                texcoords.append(face_uv[end])
        for i, a in enumerate(polygon):
            b = polygon[(i + 1) % len(polygon)]
            if a >= len(retained) and b >= len(retained):
                rim[a] = b
                rim_uv[a] = texcoords[i]
        for i in range(1, len(polygon) - 1):
            clipped_faces.append((polygon[0], polygon[i], polygon[i + 1]))
            clipped_uv.append((texcoords[0], texcoords[i], texcoords[i + 1]))

    loops = boundary_cycles(rim)
    if len(loops) != 1:
        raise RuntimeError(f"Expected one exposed neck contour, found lengths {[len(loop) for loop in loops]}.")
    return Cut(
        Surface(
            np.concatenate((vertices[retained], np.asarray(clipped_vertices))),
            np.concatenate((remap[faces[complete]], np.asarray(clipped_faces, dtype=np.int32))),
            np.concatenate((uv[complete], np.asarray(clipped_uv))),
        ),
        loops[0],
        rim_uv,
    )


def rim_parameter(vertices, loop):
    points = vertices[loop]
    center = (points.min(axis=0) + points.max(axis=0)) / 2
    # Put the longitudinal UV seam on the nape.
    radians = np.arctan2(points[:, 0] - center[0], points[:, 1] - center[1])
    start = np.abs(radians).argmin()
    loop = np.roll(loop, -start)
    points = vertices[np.r_[loop, loop[0]]]
    distance = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))]
    return loop, distance / distance[-1]


def relax_neck(head, body, slope, plane):
    """Match the two contours within the lowest 14 mm of the B3 neck."""
    neck = head.surface.vertices
    body_loop, lower = rim_parameter(body.surface.vertices, body.rim[::-1])
    head_loop, upper = rim_parameter(neck, head.rim)
    body_stations = body.surface.vertices[np.r_[body_loop, body_loop[0]]]
    targets = np.column_stack([np.interp(upper[:-1], lower, body_stations[:, i]) for i in (0, 1)])
    ring = neck[head_loop].copy()
    offsets = targets - ring[:, :2]
    radius = np.linalg.norm(offsets, axis=1)
    offsets *= np.minimum(1.0, 0.0065 / np.maximum(radius, 1e-8))[:, None]
    center = (ring.min(axis=0) + ring.max(axis=0)) / 2
    angles = np.arctan2(ring[:, 1] - center[1], ring[:, 0] - center[0])
    perimeter = np.argsort(angles)
    depth = neck[:, 2] - slope * neck[:, 1] - plane
    # Spatial guard leaves the lower wisps and the actual face untouched.
    active = np.flatnonzero((depth >= -1e-6) & (depth < 0.014) & (np.abs(neck[:, 0]) < 0.070)
                            & (neck[:, 1] < 0.077))
    p = neck[active]
    angle = np.arctan2(p[:, 1] - center[1], p[:, 0] - center[0])
    fade = 1 - np.clip(depth[active] / 0.014, 0, 1)
    fade = fade * fade * (3 - 2 * fade)
    shift = np.column_stack([
        np.interp(angle, angles[perimeter], offsets[perimeter, i], period=2 * np.pi)
        for i in (0, 1)
    ]) * fade[:, None]
    neck[active] += np.column_stack((shift, slope * shift[:, 1]))
    print(f"Local neck fit: {len(active)} vertices, max horizontal delta {np.linalg.norm(shift, axis=1).max():.6f}", flush=True)


def bridge(body, head):
    """Join opposed boundary loops without duplicating their vertices."""
    lower, u0 = rim_parameter(body.surface.vertices, body.rim[::-1])
    upper, u1 = rim_parameter(head.surface.vertices, head.rim)
    offset = len(body.surface.vertices)
    connections, band_uv = [], []
    i = j = 0
    while i < len(lower) or j < len(upper):
        a, b = lower[i % len(lower)], upper[j % len(upper)] + offset
        if j == len(upper) or (i < len(lower) and u0[i + 1] <= u1[j + 1]):
            connections.append((a, lower[(i + 1) % len(lower)], b))
            band_uv.append(((u0[i], 0), (u0[i + 1], 0), (u1[j], 1)))
            i += 1
        else:
            connections.append((a, upper[(j + 1) % len(upper)] + offset, b))
            band_uv.append(((u0[i], 0), (u1[j + 1], 1), (u1[j], 1)))
            j += 1
    surface = Surface(
        np.concatenate((body.surface.vertices, head.surface.vertices)),
        np.concatenate((body.surface.faces, head.surface.faces + offset, np.asarray(connections, dtype=np.int32))),
        np.concatenate((body.surface.uv, head.surface.uv, np.asarray(band_uv, dtype=np.float32))),
    )
    stations = ((body, lower, u0), (head, upper, u1))
    lengths = (len(body.surface.faces), len(head.surface.faces), len(connections))
    return surface, lengths, stations


def create_body_mesh(name, surface, materials, lengths):
    mesh = bpy.data.meshes.new(name)
    mesh.vertices.add(len(surface.vertices))
    mesh.vertices.foreach_set("co", surface.vertices.ravel())
    mesh.loops.add(3 * len(surface.faces))
    mesh.loops.foreach_set("vertex_index", surface.faces.ravel())
    mesh.polygons.add(len(surface.faces))
    mesh.polygons.foreach_set("loop_start", 3 * np.arange(len(surface.faces), dtype=np.int32))
    for material in materials:
        mesh.materials.append(material)
    indices = np.repeat(np.arange(len(lengths), dtype=np.int32), lengths)
    mesh.polygons.foreach_set("material_index", indices)
    mesh.polygons.foreach_set("use_smooth", np.ones(len(surface.faces), dtype=bool))
    mesh.uv_layers.new(name="Marta surface UV").uv.foreach_set("vector", surface.uv.ravel())
    mesh.update(calc_edges=True)
    return mesh
