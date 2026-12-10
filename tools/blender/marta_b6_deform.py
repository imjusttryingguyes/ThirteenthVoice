"""Measured rest landmarks, quad binding guides and local Marta B6 shapes."""

from dataclasses import dataclass

import bpy
import numpy as np
from mathutils import Vector
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components, dijkstra


SIDES = (("L", 1.0), ("R", -1.0))
BODY_NAMES = ("pelvis", "spine", "chest", "neck", "head")
ARM_NAMES = ("upper_arm", "forearm", "hand", "fingers", "thumb")
SHAPE_NAMES = ("Blink", "Gaze left", "Elbow volume.L", "Elbow volume.R")


def smooth(low, high, value):
    u = np.clip((value - low) / (high - low), 0, 1)
    return u * u * (3 - 2 * u)


def xyz(mesh):
    out = np.empty((len(mesh.vertices), 3), dtype=np.float32)
    mesh.vertices.foreach_get("co", out.ravel())
    return out


@dataclass
class Limb:
    side: str
    sign: float
    shoulder: Vector
    elbow: Vector
    wrist: Vector
    knuckles: Vector
    fingertips: Vector
    thumb_root: Vector
    thumb_tip: Vector

    @classmethod
    def measured(cls, side, sign):
        return cls(side, sign, *[
            Vector((sign * x, y, z))
            for x, y, z in (
                (.168, -.004, 1.291), (.261, -.033, 1.128),
                (.385, -.121, .918), (.413, -.163, .854),
                (.446, -.181, .777), (.389, -.167, .879), (.393, -.207, .839),
            )
        ])

    @property
    def axis(self):
        return (self.fingertips - self.shoulder).normalized()

    @property
    def elbow_axis(self):
        return (self.wrist - self.elbow).cross(Vector((0, -1, 0))).normalized()

    @property
    def names(self):
        return tuple(f"{name}.{self.side}" for name in ARM_NAMES)


def guide_columns(surface, ring_levels, ring_weights):
    columns = np.searchsorted(ring_levels, surface, side="right") - 1
    columns = np.clip(columns, 0, len(ring_levels) - 2)
    t = smooth(ring_levels[columns], ring_levels[columns + 1], surface)[:, None]
    return (1 - t) * ring_weights[columns] + t * ring_weights[columns + 1]


def create_guide(group, name, centers, axes, radius, profiles, names):
    """Save the same quad rings and weight stations used by the UV surface."""
    resolution = 16
    vertices = []
    for center, axis, (width, depth) in zip(centers, axes, radius):
        side = axis.cross(Vector((0, -1, 0))).normalized()
        forward = axis.cross(side).normalized()
        for i in range(resolution):
            u = 2 * np.pi * i / resolution
            vertices.append(center + side * (width * np.cos(u)) + forward * (depth * np.sin(u)))
    faces = [
        (j * resolution + i, j * resolution + (i + 1) % resolution,
         (j + 1) * resolution + (i + 1) % resolution, (j + 1) * resolution + i)
        for j in range(len(centers) - 1) for i in range(resolution)
    ]
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name, data)
    group.objects.link(obj)
    obj.display_type = "WIRE"
    obj.show_in_front = True
    obj["Usage"] = "Quad ring stations driving the interpolated bind field. Hidden from rendering and GLB."
    for i, name in enumerate(names):
        if not np.any(profiles[:, i]):
            continue
        vg = obj.vertex_groups.new(name=name)
        for j, row in enumerate(profiles):
            if row[i] > 0:
                vg.add(list(range(j * resolution, (j + 1) * resolution)), float(row[i]), "REPLACE")
    return obj


def sleeve_connectivity(mesh, points):
    """Find the real distal sleeve components, then fade along the surface."""
    edges = np.empty((len(mesh.edges), 2), dtype=np.int32)
    mesh.edges.foreach_get("vertices", edges.ravel())
    a, b = edges.T
    below = points[:, 2] < 1.167
    separate = below[a] & below[b]
    lower_graph = coo_matrix(
        (np.ones(separate.sum(), dtype=np.uint8), (a[separate], b[separate])),
        shape=(len(points), len(points)),
    ).tocsr()
    _, labels = connected_components(lower_graph, directed=False)
    lengths = np.linalg.norm(points[a] - points[b], axis=1)
    graph = coo_matrix((lengths, (a, b)), shape=lower_graph.shape).tocsr()
    result = {}
    for side, sign in SIDES:
        fingertips = (sign * points[:, 0] > .413) & (points[:, 2] > .754) & (points[:, 2] < .82)
        unique, counts = np.unique(labels[fingertips], return_counts=True)
        limb_id = unique[counts.argmax()]
        component = labels == limb_id
        if np.any(component & (np.abs(points[:, 0]) < .11)):
            raise RuntimeError(f"Sleeve {side} could not be separated from the skirt at the bind cut.")
        seeds = np.flatnonzero(component & (points[:, 2] > 1.143))
        if not len(seeds):
            raise RuntimeError(f"Sleeve {side} does not reach the shoulder fade.")
        distance = dijkstra(graph, directed=False, indices=seeds, min_only=True, limit=.091)
        exposure = 1 - smooth(.008, .085, distance)
        exposure[component] = 1
        result[side] = exposure
        print(f"Sleeve {side}: {component.sum()} vertices in the distal connected component", flush=True)
    return result


def arm_profiles(points, limb, sleeve):
    axis = limb.axis
    station = (points - np.asarray(limb.shoulder)) @ np.asarray(axis)
    elbow = (limb.elbow - limb.shoulder).dot(axis)
    wrist = (limb.wrist - limb.shoulder).dot(axis)
    knuckle = (limb.knuckles - limb.shoulder).dot(axis)
    levels = np.array((
        -.047, .05, elbow - .066, elbow - .026, elbow, elbow + .026,
        elbow + .071, wrist - .027, wrist, wrist + .029, knuckle - .009,
        knuckle + .025, (limb.fingertips - limb.shoulder).dot(axis),
    ))
    widths = (
        (.021, .035), (.056, .060), (.056, .065), (.052, .057),
        (.045, .046), (.047, .037), (.034, .033), (.026, .025),
        (.025, .021), (.030, .026), (.031, .024), (.020, .018), (.013, .011),
    )
    profile = np.array([
        [1, 0, 0, 0], [1, 0, 0, 0], [1, 0, 0, 0], [.82, .18, 0, 0],
        [.5, .5, 0, 0], [.18, .82, 0, 0], [0, 1, 0, 0], [0, 1, 0, 0],
        [0, .52, .48, 0], [0, 0, 1, 0], [0, 0, 1, 0],
        [0, 0, .06, .94], [0, 0, 0, 1],
    ])
    field = guide_columns(station, levels, profile)

    # Keep apron, torso and skirt outside the lateral arm influence.
    side = limb.sign * points[:, 0]
    z = points[:, 2]
    inner = np.interp(z, (.73, .90, 1.035, 1.105, 1.24, 1.31, 1.355, 1.391),
                      (.338, .299, .205, .172, .138, .129, .136, .239))
    lateral = smooth(0, .047, side - inner) * smooth(.708, .748, z) * (1 - smooth(1.35, 1.392, z))
    exposed = np.maximum(lateral, sleeve)
    field *= exposed[:, None]

    # B4 fingers touch. One four-finger envelope and an isolated thumb allow
    # partial curling without tearing the shared web on the source surface.
    tip = np.asarray(limb.thumb_tip)
    thumb = np.asarray(limb.thumb_root)
    direction = tip - thumb
    phase = ((points - thumb) @ direction) / (direction @ direction)
    radius = np.linalg.norm(points - thumb - np.clip(phase, 0, 1)[:, None] * direction, axis=1)
    thumb_weight = ((1 - smooth(.012, .027, radius)) *
                    smooth(.03, .63, phase) * (1 - smooth(1.12, 1.48, phase)) * exposed)
    field *= (1 - thumb_weight[:, None] / np.maximum(exposed[:, None], 1e-9))
    return np.column_stack((field, thumb_weight)), levels, profile, widths


def bind(model, armature, guide_group):
    p = xyz(model.data)
    x, y, z = p.T
    names = (*BODY_NAMES, *(n for side, sign in SIDES for n in Limb.measured(side, sign).names))
    weights = np.zeros((len(p), len(names)), dtype=np.float64)

    # Rings follow the angle of the B5 welded band near the collar.
    ring_g = np.array((1.365, 1.390, 1.407, 1.422, 1.438, 1.456, 1.470))
    neck_profile = np.array((
        (1, 0, 0), (.90, .10, 0), (.55, .44, .01), (.24, .68, .08),
        (.02, .51, .47), (0, .08, .92), (0, 0, 1),
    ))
    residual, neck, head = guide_columns(z - .16 * y, ring_g, neck_profile).T
    cheek = (1 - smooth(-.082, -.054, y)) * smooth(1.420, 1.463, z)
    b3 = np.zeros(len(p), dtype=bool)
    triangles = np.empty((len(model.data.polygons), 3), dtype=np.int32)
    model.data.loops.foreach_get("vertex_index", triangles.ravel())
    material_index = np.empty(len(triangles), dtype=np.int32)
    model.data.polygons.foreach_get("material_index", material_index)
    b3[triangles[material_index == 1].ravel()] = True
    hair = smooth(.055, .076, np.abs(x)) * smooth(1.341, 1.369, z) * b3
    protect = np.maximum(cheek, hair)
    head = head + protect * (1 - head)
    residual *= (1 - protect)
    neck *= (1 - protect)
    pelvis = 1 - smooth(.79, 1.03, z)
    chest = smooth(1.00, 1.235, z)
    weights[:, 0] = pelvis * residual
    weights[:, 1] = (1 - pelvis) * (1 - chest) * residual
    weights[:, 2] = (1 - pelvis) * chest * residual
    weights[:, 3] = neck
    weights[:, 4] = head

    neck_centers = [Vector((0, .008, float(level) + .00128)) for level in ring_g]
    create_guide(guide_group, "Neck | projected quad bind rings", neck_centers,
                 [Vector((0, -.16, 1)).normalized()] * len(ring_g),
                 ((.069, .064), (.058, .057), (.054, .052), (.052, .051),
                  (.052, .053), (.054, .056), (.062, .064)),
                 neck_profile, ("chest", "neck", "head"))
    sleeves = sleeve_connectivity(model.data, p)
    for side, sign in SIDES:
        limb = Limb.measured(side, sign)
        field, levels, profile, widths = arm_profiles(p, limb, sleeves[side])
        weights[:, :len(BODY_NAMES)] *= 1 - field.sum(axis=1)[:, None]
        start = names.index(limb.names[0])
        weights[:, start:start + 5] = field
        centers = [limb.shoulder + limb.axis * float(level) for level in levels]
        create_guide(guide_group, f"Arm.{side} | projected quad bind rings", centers,
                     [limb.axis] * len(levels), widths, profile, limb.names[:4])

    # At most four influences. Quantized batches sum to exactly 255 per vertex.
    order = np.argsort(weights, axis=1)
    rows = np.arange(len(p))
    weights[rows[:, None], order[:, :-4]] = 0
    weights /= weights.sum(axis=1)[:, None]
    quantized = np.floor(weights * 255 + 1e-7).astype(np.uint8)
    quantized[rows, order[:, -1]] += (255 - quantized.sum(axis=1)).astype(np.uint8)
    model.vertex_groups.clear()
    for i, name in enumerate(names):
        group = model.vertex_groups.new(name=name)
        column = quantized[:, i]
        for value in np.unique(column):
            if value:
                group.add(np.flatnonzero(column == value).tolist(), float(value) / 255, "REPLACE")
    modifier = model.modifiers.new("B6 | linear skin, glTF parity", "ARMATURE")
    modifier.object = armature
    modifier.use_deform_preserve_volume = False
    model.parent = armature
    return {name: quantized[:, i].astype(np.float64) / 255 for i, name in enumerate(names)}


def corrective(points, limb, weights):
    """Pre-compensate the linear 90-degree elbow bind against radial collapse."""
    upper, fore, *_ = limb.names
    w = weights[fore]
    active = (w > .005) & (w < .995) & (weights[upper] + w > .999)
    ids = np.flatnonzero(active)
    w = w[ids]
    pivot = np.asarray(limb.elbow)
    v = points[ids] - pivot
    axis = np.asarray(limb.elbow_axis)
    angle = .5 * np.pi
    sin, cos = np.sin(w * angle)[:, None], np.cos(w * angle)[:, None]
    target = v * cos + np.cross(axis, v) * sin + np.outer(v @ axis, axis) * (1 - cos)
    from mathutils import Quaternion

    rotation = np.asarray(Quaternion(limb.elbow_axis, angle).to_matrix())
    linear = (1 - w[:, None, None]) * np.eye(3) + w[:, None, None] * rotation
    rest = np.linalg.solve(linear, target[..., None]).squeeze(-1)
    corrected = points.copy()
    corrected[ids] += rest - v
    return corrected


def eye_shapes(points):
    x, y, z = points.T
    center = np.where(x > 0, .0317, -.0324)
    u = (np.abs(x) - np.abs(center)) / .0166
    arc = np.sqrt(np.maximum(0, 1 - u * u))
    axis = np.where(x > 0, 1.5371, 1.5383) - .00065 * u
    lower = axis - .0047 * arc
    upper = axis + .0060 * arc
    shut = axis - .00265 * arc
    aperture = np.maximum(upper - lower, 1e-7)
    near_face = 1 - smooth(-.075, -.057, y)
    side_blend = 1 - smooth(.83, 1.10, np.abs(u))
    factor = near_face * side_blend

    # A monotone mapping closes the existing eyelid contours. The exposed
    # eye paint compresses into the seam rather than being swapped by a mask.
    width = .00044 * arc
    between = (z - lower) / aperture
    low_delta = (shut - .5 * width - lower) * smooth(lower - .008, lower, z)
    high_delta = (shut + .5 * width - upper) * (1 - smooth(upper, upper + .016, z))
    delta = np.where(z < lower, low_delta, np.where(z > upper, high_delta, shut + (between - .5) * width - z))
    closed = points.copy()
    closed[:, 2] += delta * factor
    closed[:, 1] -= .0007 * factor * (1 - smooth(.0003, .006, np.abs(z - upper)))

    gaze = points.copy()
    iris = np.linalg.norm(np.column_stack(((x - center) / .0102, (z - axis) / .0072)), axis=1)
    gaze[:, 0] += .0025 * (1 - smooth(.30, 1, iris)) * near_face
    return closed, gaze


def shape_keys(model, weights):
    model.shape_key_add(name="Basis", from_mix=False)
    p = xyz(model.data)
    blink, gaze = eye_shapes(p)
    shapes = (blink, gaze, *(corrective(p, Limb.measured(s, v), weights) for s, v in SIDES))
    for name, deformation in zip(SHAPE_NAMES, shapes):
        key = model.shape_key_add(name=name, from_mix=False)
        key.data.foreach_set("co", np.asarray(deformation, dtype=np.float32).ravel())
        key.slider_min = 0
        key.slider_max = 1
