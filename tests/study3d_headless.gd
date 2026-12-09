extends SceneTree
## Run: godot --headless --path . --script res://tests/study3d_headless.gd
var passed: int=0
var failed: Array[String]=[]
func check(ok: bool, label: String) -> void:
    if ok:
        passed+=1
    else:
        failed.append(label)
        push_error("STUDY 3D FAIL: "+label)

func _initialize() -> void:
    call_deferred("_verify")

func _verify() -> void:
    var packed: PackedScene=load("res://scenes/Study3D.tscn")
    check(packed!=null,"3D scene resource loads")
    if packed==null:
        quit(1)
        return
    var scene: Node=packed.instantiate()
    root.add_child(scene)
    await process_frame
    await physics_frame
    var game: Node3D=scene as Node3D
    check(game!=null,"3D scene root is Node3D")
    if game==null:
        quit(1)
        return
    var room: Study3DWorld=game.get_node_or_null("PhysicalStudy") as Study3DWorld
    var camera: Camera3D=game.get_node_or_null("IsometricCamera3D") as Camera3D
    var pawn: CharacterBody3D=game.get_node_or_null("Player3D") as CharacterBody3D
    check(room!=null,"physical study created")
    check(camera!=null,"real Camera3D created")
    check(pawn!=null,"real CharacterBody3D created")
    if room!=null:
        check(room.get_node_or_null("StoneFloor") is StaticBody3D,"floor has 3D collision")
        check(room.get_node_or_null("Shelving") is StaticBody3D,"shelves have 3D collision")
        check(room.get_node_or_null("Marta") is StaticBody3D,"Marta occupies physical space")
        check(room.drawer!=null,"drawer has separate 3D mesh")
        check(room.get_node_or_null("SculptedEdricDesk") is Node3D, "new glTF Edric desk is instanced in game")
        var evidence_paper: MeshInstance3D = room.get_node_or_null("DisplacedPaper") as MeshInstance3D
        check(evidence_paper != null and evidence_paper.global_position.y >= 1.14, "evidence papers rest on sculpted desktop instead of intersecting it")
        check(room.get_node_or_null("Marta/Marta3D/MartaSculpt") is Node3D, "Marta is an imported 3D glTF scene")
        if room.drawer != null:
            check(room.drawer.get_node_or_null("CarvedDrawerVisual") is Node3D, "moving drawer has imported glTF geometry")
        var shaped_marta: Node3D = room.get_node_or_null("Marta/Marta3D/MartaSculpt") as Node3D
        if shaped_marta != null:
            check(shaped_marta.find_children("*", "MeshInstance3D", true, false).size() >= 30, "Marta model has independent clothing, hair and prop meshes")
            var key_mesh_count: int = 0
            for part in shaped_marta.find_children("*", "MeshInstance3D", true, false):
                if str(part.name).to_lower().contains("key"):
                    key_mesh_count += 1
            check(key_mesh_count >= 3, "Marta's keys are real 3D geometry")
        var shaped_desk: Node3D = room.get_node_or_null("SculptedEdricDesk") as Node3D
        if shaped_desk != null:
            check(shaped_desk.find_children("*", "MeshInstance3D", true, false).size() >= 20, "desk model is assembled from real detailed meshes")
        check(room.walkable(Vector2(0,4.0)),"open floor is walkable")
        check(not room.walkable(Vector2(-1.75,-.95)),"cannot walk through desk")
        check(not room.walkable(Vector2(4.3,-5.2)),"cannot walk through bookcase")
        check(room.targets.has("marta") and room.targets.has("desk"),"3D context approach targets exist")
        var art: Node3D = room.get_node_or_null("ArtDressing") as Node3D
        check(art != null, "art pass is built inside the physical 3D room")
        if art != null:
            for name in ["WeatheredWallPanelling", "WindowAndCurtains", "CarvedLibraryShelves", "EdricDeskJoinery", "FadedWovenCarpet", "AftermathOfTheSearch"]:
                check(art.get_node_or_null(name) is Node3D, "art group: " + name)
            check(art.get_node_or_null("WeatheredWallPanelling/FramedSurvey") is Node3D, "framed survey is actual 3D geometry")
            check(art.get_node_or_null("EdricDeskJoinery/LeatherWritingInset") is MeshInstance3D, "desk has sculpted writing surface")
            var leather: MeshInstance3D = art.get_node_or_null("EdricDeskJoinery/LeatherWritingInset") as MeshInstance3D
            if leather != null:
                var paint: StandardMaterial3D = leather.material_override as StandardMaterial3D
                check(paint != null and paint.albedo_texture != null, "3D assets share a real matte brush-grain texture")
            check(art.get_node_or_null("FadedWovenCarpet/FadedDiamond") is MeshInstance3D, "woven rug patterns are real 3D")
            check(not art.find_children("*", "StaticBody3D", true, false).size() > 0, "decorative meshes introduce no surprise colliders")
        check(room.targets.has("drawer") and room.targets.has("ledger"), "existing drawer and ledger targets stay reachable")
        room.drawer_open_amount(1.0)
        check(room.drawer.position.z>1.30,"3D drawer actually slides")
    if camera!=null:
        check(camera.projection==Camera3D.PROJECTION_ORTHOGONAL,"isometric orthographic 3D camera")
    if pawn!=null:
        check(pawn.get_node_or_null("CollisionShape3D") is CollisionShape3D,"player has true 3D collision")
    var narrative: HouseState=game.get("state") as HouseState
    check(narrative!=null,"3D scene uses established HouseState")
    if narrative!=null:
        check(narrative.actions_for("desk").size()>0,"3D desk reads existing narrative registry")
        var original: int=int(narrative.world["period"])
        narrative.meet("marta")
        narrative.use_action("marta_raid")
        check(int(narrative.world["period"])==original,"free 3D dialogue does not spend time")
        narrative.use_action("desk_search")
        check(int(narrative.world["period"])==original+1,"desk search costs one period in 3D")
        check(not narrative.can_use(narrative.find_action("desk_search")),"3D desk search one-shot")
    if failed.is_empty():
        print("STUDY 3D TESTS PASSED: ",passed)
        quit(0)
    else:
        print("STUDY 3D TESTS FAILED: ",failed.size()," | ",", ".join(PackedStringArray(failed)))
        quit(1)
