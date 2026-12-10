class_name Study3DArt
extends Node3D
## First *in-engine* art pass for the study. These are actual 3D meshes,
## deliberately separate from navigation, collision, and narrative state.
## Future GLB replacements can be swapped per named group.
const DEEP_WOOD := Color("#342c29")
const DARK_OAK := Color("#514039")
const OAK := Color("#785b49")
const OCHRE := Color("#9c7e5b")
const GOLD := Color("#a68a5c")
const PAPER := Color("#cbb898")
const INK := Color("#303037")
const BURGUNDY := Color("#633b40")
const PIGMENT := Color("#857265")
const COLD_PLASTER := Color("#675a52")
const FADED_OLIVE := Color("#56584a")

func build() -> void:
    _dress_walls()
    _dress_window()
    _dress_bookcase()
    _dress_desk()
    _dress_carpet()
    _dress_study_traces()
    _dress_marta()

func _group(label: String) -> Node3D:
    var group := Node3D.new()
    group.name = label
    add_child(group)
    return group

func _material(pigment: Color, metal: float = 0.0) -> StandardMaterial3D:
    return Study3DPaint.make_material(pigment, metal)

func _box(parent: Node3D, label: String, at: Vector3, dimensions: Vector3, pigment: Color) -> MeshInstance3D:
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    var part := MeshInstance3D.new()
    part.name = label
    part.mesh = mesh
    part.material_override = _material(pigment)
    part.position = at
    parent.add_child(part)
    return part

func _cylinder(parent: Node3D, label: String, at: Vector3, height: float, radius: float, pigment: Color) -> MeshInstance3D:
    var mesh := CylinderMesh.new()
    mesh.height = height
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.radial_segments = 10
    var part := MeshInstance3D.new()
    part.name = label
    part.mesh = mesh
    part.material_override = _material(pigment)
    part.position = at
    parent.add_child(part)
    return part

func _sphere(parent: Node3D, label: String, at: Vector3, dimensions: Vector3, pigment: Color) -> MeshInstance3D:
    var mesh := SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    mesh.radial_segments = 10
    mesh.rings = 5
    var part := MeshInstance3D.new()
    part.name = label
    part.mesh = mesh
    part.material_override = _material(pigment)
    part.position = at
    part.scale = dimensions
    parent.add_child(part)
    return part

func _dress_walls() -> void:
    var wall := _group("WeatheredWallPanelling")
    # The front surfaces are at z=-5.74 and x=-7.67. Keep the window open.
    for segment in [
        Vector2(-6.6, 2.25), Vector2(-0.7, 4.8), Vector2(5.2, 4.65)
    ]:
        var cx: float = segment.x
        var length: float = segment.y
        _box(wall, "DadoRail", Vector3(cx, 1.05, -5.645), Vector3(length, .095, .14), DARK_OAK)
        _box(wall, "PictureRail", Vector3(cx, 3.66, -5.645), Vector3(length, .13, .16), OAK)
        _box(wall, "Skirting", Vector3(cx, .20, -5.62), Vector3(length, .32, .2), DARK_OAK)
        var panels: int = maxi(1, roundi(length / 1.30))
        for panel in range(panels):
            var px: float = cx - length * .5 + (float(panel) + .5) * length / float(panels)
            var pw: float = length / float(panels) - .14
            _box(wall, "LowerInset", Vector3(px, .62, -5.672), Vector3(pw, .58, .025), COLD_PLASTER.darkened(.06))
            _box(wall, "LowerPanelTop", Vector3(px, .92, -5.60), Vector3(pw, .027, .07), OCHRE.darkened(.35))
            _box(wall, "UpperInset", Vector3(px, 2.35, -5.679), Vector3(pw, 2.24, .024), COLD_PLASTER.lightened(.035))
            for edge in [-1.0, 1.0]:
                _box(wall, "Moulding", Vector3(px + edge * pw * .5, 2.35, -5.595), Vector3(.043, 2.28, .08), DARK_OAK)
    _box(wall, "SideWallDado", Vector3(-7.59, 1.04, 0), Vector3(.15, .11, 11.6), OAK)
    _box(wall, "SideWallSkirting", Vector3(-7.54, .22, 0), Vector3(.22, .35, 11.65), DARK_OAK)
    for z in [-4.9, -2.6, -.3, 2.0, 4.3]:
        _box(wall, "SideWallPilaster", Vector3(-7.58, 2.43, z), Vector3(.15, 2.33, .10), DARK_OAK)
    for x in [-7.35, -2.78, 1.8, 6.92]:
        _box(wall, "SculptedCornice", Vector3(x, 3.77, -5.61), Vector3(.12, .28, .20), OCHRE.darkened(.30))
    # Uneven small areas of pigment, not a photographic noise texture.
    for i in range(15):
        var x: float = -2.9 + float((i * 29) % 47) * .20
        if x > 1.7 and x < 2.3:
            continue
        var y: float = 1.30 + float((i * 13) % 17) * .11
        var width: float = .22 + float(i % 4) * .15
        _box(wall, "PlasterBrushmark", Vector3(x, y, -5.655), Vector3(width, .018, .012), PIGMENT.darkened(float(i % 3) * .06))
    # A worn framed survey is sculptural world dressing, not a 2D painted backdrop.
    var survey := Node3D.new()
    survey.name = "FramedSurvey"
    survey.position = Vector3(-.58, 2.53, -5.55)
    wall.add_child(survey)
    _box(survey, "BlackenedOakFrame", Vector3.ZERO, Vector3(1.89, 1.35, .15), DEEP_WOOD)
    _box(survey, "GiltInnerEdge", Vector3(0, 0, .088), Vector3(1.71, 1.17, .018), GOLD.darkened(.22))
    _box(survey, "AgedParchment", Vector3(0, 0, .104), Vector3(1.60, 1.07, .012), PAPER.darkened(.18))
    for index in range(6):
        var xi: float = -.63 + float(index) * .23
        var top_line := _box(survey, "HandDrawnContour", Vector3(xi, .09 + sin(float(index) * 1.8) * .14, .118), Vector3(.27, .018, .012), INK.lightened(.24))
        top_line.rotation.z = sin(float(index) * 1.2) * .25
    for index in range(4):
        _sphere(survey, "SurveyPin", Vector3(-.56 + float(index) * .34, -.22 + float(index % 2) * .17, .127), Vector3(.055, .055, .025), BURGUNDY)

func _dress_window() -> void:
    var cloth := _group("WindowAndCurtains")
    _box(cloth, "WindowCurtainRod", Vector3(-4.36, 3.85, -5.49), Vector3(2.80, .065, .07), GOLD.darkened(.38))
    for side in [-1.0, 1.0]:
        var x: float = -4.35 + side * 1.08
        _sphere(cloth, "RodFinial", Vector3(x + side * .37, 3.85, -5.48), Vector3(.15, .12, .12), GOLD)
        var curtain := _box(cloth, "HeavyLinenCurtain", Vector3(x, 2.45, -5.49), Vector3(.38, 2.75, .17), FADED_OLIVE)
        curtain.rotation.z = side * .04
        for fold in range(3):
            _box(cloth, "CurtainFold", Vector3(x - .13 + float(fold) * .13, 2.48, -5.36), Vector3(.045, 2.65, .043), FADED_OLIVE.darkened(float(fold) * .05))
        _box(cloth, "CurtainTie", Vector3(x, 1.86, -5.29), Vector3(.41, .105, .095), OCHRE)
    _box(cloth, "DeepSillCap", Vector3(-4.35, 1.08, -5.48), Vector3(2.1, .08, .58), OAK)
    for index in range(6):
        _box(cloth, "SillGrain", Vector3(-5.25 + float(index) * .33, 1.128, -5.38), Vector3(.19, .008, .018), DARK_OAK.lightened(.21))

func _dress_bookcase() -> void:
    var bookcase := _group("CarvedLibraryShelves")
    for x in [1.94, 6.69]:
        _box(bookcase, "VerticalOakMoulding", Vector3(x, 1.84, -4.60), Vector3(.16, 3.59, .19), DEEP_WOOD)
        _box(bookcase, "RaisedCarving", Vector3(x, 2.1, -4.489), Vector3(.048, 1.89, .035), OAK)
    _box(bookcase, "CrownMoulding", Vector3(4.31, 3.62, -4.56), Vector3(5.00, .20, 1.15), DEEP_WOOD)
    _box(bookcase, "CrownGoldTrace", Vector3(4.31, 3.69, -3.98), Vector3(4.91, .026, .025), GOLD.darkened(.27))
    _box(bookcase, "LowerPlinth", Vector3(4.31, .17, -4.59), Vector3(4.86, .31, 1.12), DARK_OAK)
    var spines := [BURGUNDY, DEEP_WOOD, FADED_OLIVE, OCHRE.darkened(.30)]
    for shelf in range(4):
        for index in range(17):
            if (index + shelf) % 2 == 0:
                var x: float = 2.16 + float(index) * .25
                var h: float = .45 + float((index * 7 + shelf) % 5) * .06
                var base: float = .59 + float(shelf) * .87
                var spine_color: Color = spines[(index + shelf) % spines.size()]
                _box(bookcase, "FadedSpinePanel", Vector3(x, base + h * .50, -4.492), Vector3(.13, h * .68, .018), spine_color)
                _box(bookcase, "SmallGiltBookBand", Vector3(x, base + h * .70, -4.474), Vector3(.13, .023, .01), GOLD.darkened(.20))
    # Disordered archive bundles now show their thickness and straps.
    for index in range(3):
        var px: float = 3.45 + float(index) * .32
        var height := 1.025 if get_parent().marta_encounter_model != null else 1.09 + float(index) * .055
        _box(bookcase, "StolenFileOutline", Vector3(px, height, -3.55), Vector3(.25, .06, .48), PAPER.darkened(.10 + float(index) * .04))
        _box(bookcase, "FileBinding", Vector3(px, height + .035, -3.55), Vector3(.05, .012, .5), BURGUNDY)

func _dress_desk() -> void:
    var desk := _group("EdricDeskJoinery")
    # The player can still interact with the same desk and physical drawer.
    _box(desk, "LeatherWritingInset", Vector3(-1.76, 1.071, -.95), Vector3(2.55, .018, 1.31), BURGUNDY.darkened(.27))
    for x in [-3.01, -.51]:
        _box(desk, "InsetGoldLine", Vector3(x, 1.085, -.95), Vector3(.018, .012, 1.27), GOLD.darkened(.25))
    for z in [-1.58, -.32]:
        _box(desk, "InsetGoldLine", Vector3(-1.76, 1.085, z), Vector3(2.5, .012, .018), GOLD.darkened(.25))
    _box(desk, "DeskFaceCarving", Vector3(-1.75, .81, .047), Vector3(3.37, .16, .055), DEEP_WOOD)
    _box(desk, "DeskCarvingLowerLip", Vector3(-1.75, .73, .090), Vector3(3.28, .035, .028), GOLD.darkened(.43))
    for x in [-3.08, -.48]:
        _box(desk, "SideDrawerPanel", Vector3(x, .72, .055), Vector3(.41, .32, .065), OAK)
        _sphere(desk, "BrassDrawerPull", Vector3(x, .72, .103), Vector3(.09, .06, .055), GOLD)
    for x in [-3.3, -.18]:
        for z in [-1.58, -.28]:
            _box(desk, "CarvedDeskFoot", Vector3(x, .19, z), Vector3(.29, .27, .31), DEEP_WOOD)
            _box(desk, "DeskFootGoldPin", Vector3(x, .15, z + .17), Vector3(.09, .035, .012), GOLD.darkened(.29))
    # A quill, inkwell and wax-stamped letter are legible as separate meshes.
    _box(desk, "InkStoneStand", Vector3(-2.96, 1.095, -1.54), Vector3(.43, .035, .37), DEEP_WOOD)
    _cylinder(desk, "InkwellGlassNeck", Vector3(-2.91, 1.32, -1.56), .12, .11, INK)
    var quill := _box(desk, "QuillShaft", Vector3(-2.54, 1.13, -1.41), Vector3(.32, .012, .025), PAPER)
    quill.rotation.y = -.24
    _sphere(desk, "QuillFeather", Vector3(-2.36, 1.136, -1.39), Vector3(.24, .013, .10), PAPER.darkened(.13))
    for index in range(3):
        _box(desk, "HalfOpenLetter", Vector3(-.74 + float(index) * .085, 1.088 + float(index) * .012, -1.35 + float(index) * .15), Vector3(.35, .008, .48), PAPER)
    _cylinder(desk, "BrokenRedWaxSeal", Vector3(-.62, 1.111, -1.04), .02, .075, BURGUNDY)
    # Thin, asymmetric patches of wood grain on the lip.
    for index in range(9):
        _box(desk, "HandCarvedWoodGrain", Vector3(-3.3 + float(index) * .35, 1.065, -.03), Vector3(.21, .008, .012), OCHRE.darkened(.30 + float(index % 3) * .06))

func _dress_carpet() -> void:
    var carpet := _group("FadedWovenCarpet")
    # Motifs are physical, low-relief decoration, not a walkable tile grid.
    for row in range(4):
        for col in range(5):
            var x: float = -2.95 + float(col) * 1.48
            var z: float = -1.77 + float(row) * 1.54
            var patch := _box(carpet, "FadedDiamond", Vector3(x, .065, z), Vector3(.36, .009, .36), OCHRE.darkened(.33 + float((row + col) % 3) * .07))
            patch.rotation.y = PI / 4.0
            _box(carpet, "InnerPigment", Vector3(x, .072, z), Vector3(.13, .008, .13), BURGUNDY.lightened(.13))
    for edge in [-1.0, 1.0]:
        var x: float = .1 + edge * 3.24
        for index in range(22):
            var z: float = -2.24 + float(index) * .265
            _box(carpet, "DarnedEdgeThread", Vector3(x, .068, z), Vector3(.10, .014, .045), GOLD.darkened(.31 + float(index % 4) * .025))
    for index in range(33):
        var x: float = -3.30 + float(index) * .21
        _box(carpet, "FrayedCarpetFringe", Vector3(x, .065, 3.99), Vector3(.028, .012, .16), PAPER.darkened(.34 + float(index % 5) * .023))

func _dress_study_traces() -> void:
    var traces := _group("AftermathOfTheSearch")
    # Shifted bundles, legible bindings, an overturned small tray.
    for index in range(4):
        _box(traces, "AbandonedBundle", Vector3(-5.7 + float(index) * .35, .105, -3.8 + float(index % 2) * .31), Vector3(.42, .06 + float(index) * .025, .60), PAPER.darkened(.13))
        _box(traces, "CordAroundEvidence", Vector3(-5.7 + float(index) * .35, .157 + float(index) * .025, -3.8 + float(index % 2) * .31), Vector3(.035, .012, .61), OCHRE)
    _box(traces, "RippedArchiveRibbon", Vector3(2.65, .086, -2.1), Vector3(.88, .014, .08), BURGUNDY)
    var ribbon_end := _box(traces, "RippedRibbonEnd", Vector3(3.07, .088, -2.17), Vector3(.29, .013, .08), BURGUNDY.darkened(.12))
    ribbon_end.rotation.y = .65
    # Gently uneven floor colour, small enough not to fake a rectangle of sunshine.
    for index in range(19):
        var x: float = -6.8 + float((index * 7) % 28) * .45
        var z: float = -5.35 + float((index * 11) % 17) * .54
        if absf(x) < 3.9 and absf(z) < 3.9:
            continue
        var mark := _box(traces, "OldBoardPigment", Vector3(x, .014, z), Vector3(.42, .009, .055), OCHRE.darkened(.40 + float(index % 4) * .035))
        mark.rotation.y = .018 * float(index % 3)

func _dress_marta() -> void:
    if get_parent().marta_encounter_model != null:
        return
    var marta: Node3D = get_parent().get_node_or_null("Marta/Marta3D") as Node3D
    if marta == null:
        return
    # Retain a simple mannequin for now, but make the agreed silhouette readable:
    # patched apron, burgundy shawl, tied hair, and a working set of keys.
    var apron := _box(marta, "ApronPatch", Vector3(-.11, .54, .371), Vector3(.22, .31, .017), PAPER.darkened(.25))
    apron.rotation.z = -.07
    for i in range(4):
        _box(marta, "VisibleMendingStitch", Vector3(-.20 + float(i) * .055, .64, .389), Vector3(.027, .012, .016), DARK_OAK)
    _box(marta, "ApronWaistTie", Vector3(0, 1.23, .325), Vector3(.70, .075, .15), OCHRE.darkened(.25))
    for side in [-1.0, 1.0]:
        var shawl := _box(marta, "BurgundyShawlFold", Vector3(side * .19, 1.45, .315), Vector3(.22, .16, .12), BURGUNDY)
        shawl.rotation.z = side * -.20
    _sphere(marta, "LooseGreyHair", Vector3(-.25, 1.72, .13), Vector3(.09, .40, .10), Color("#8a827a"))
    _cylinder(marta, "KeyRingBrassGlint", Vector3(.43, .64, .37), .024, .11, GOLD)
