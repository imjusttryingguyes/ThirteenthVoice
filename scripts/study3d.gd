extends Node3D
## Playable 3D-isometric study vertical slice. Narrative data still comes from
## HouseState/ActionRegistry, NOT from a second set of hardcoded quest flags.
const CELL := 0.5
const SPEED := 3.2
const TEXT_COLOR := Color("#e6d7ba")
const GOLD := Color("#bd9b67")
var state: HouseState
var room: Study3DWorld
var player: CharacterBody3D
var player_visual: Node3D
var camera: Camera3D
var grid: AStarGrid2D
var route: Array[Vector3] = []
var pending_context: String = ""
var current_context: String = ""
var pending_action: String = ""
var drawer_progress: float = 0.0
var drawer_opened: bool = false
var destination_marker: MeshInstance3D
var last_click: Vector3
var hud_time: Label
var help_text: Label
var status_text: Label
var dialogue: PanelContainer
var dialogue_heading: Label
var dialogue_body: Label
var choices: VBoxContainer
var confirm: ConfirmationDialog
var ui_root: Control
var canvas: CanvasLayer
var camera_zoom: float = 17.4

func _ready() -> void:
    state = HouseState.new()
    room = Study3DWorld.new()
    room.name = "PhysicalStudy"
    add_child(room)
    _spawn_player()
    _make_camera()
    _make_navigation()
    _make_ui()
    _sync_status()
    help_text.text = "WASD / стрелки — движение     •     клик по полу — идти     •     клик по предмету — подойти и осмотреть     •     E — ближайший предмет"
    status_text.text = "Кабинет отца. Обыск закончился, но вещи ещё не вернули на место."

func _spawn_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player3D"
    player.position = Vector3(.7,0,4.0)
    player.collision_layer=2
    player.collision_mask=1
    add_child(player)
    var coll := CollisionShape3D.new()
    coll.name="CollisionShape3D"
    var capsule := CapsuleShape3D.new()
    capsule.radius=.31
    capsule.height=1.73
    coll.shape=capsule
    coll.position.y=.87
    player.add_child(coll)
    player_visual = Node3D.new()
    player_visual.name="PlayerModel"
    player.add_child(player_visual)
    _shape_box(player_visual,"BootLeft",Vector3(-.16,.15,.05),Vector3(.20,.30,.32),Color("#302c2b"))
    _shape_box(player_visual,"BootRight",Vector3(.16,.15,.05),Vector3(.20,.30,.32),Color("#302c2b"))
    _shape_box(player_visual,"WornCoat",Vector3(0,.94,0),Vector3(.68,1.08,.39),Color("#333f43"))
    _shape_box(player_visual,"CoatTrim",Vector3(0,1.03,.225),Vector3(.17,.82,.025),Color("#9c8066"))
    _shape_box(player_visual,"Collar",Vector3(0,1.48,.09),Vector3(.66,.20,.45),Color("#564845"))
    _shape_sphere(player_visual,"Face",Vector3(0,1.72,0),Vector3(.42,.47,.39),Color("#bd947b"))
    _shape_sphere(player_visual,"Hair",Vector3(0,1.93,-.08),Vector3(.43,.19,.40),Color("#514039"))
    for x in [-.43,.43]:
        _shape_box(player_visual,"Sleeve",Vector3(x,1.07,0),Vector3(.22,.72,.30),Color("#354148"))
    destination_marker = MeshInstance3D.new()
    destination_marker.name = "Destination"
    var mark_mesh := CylinderMesh.new()
    mark_mesh.height=.012
    mark_mesh.bottom_radius=.19
    mark_mesh.top_radius=.19
    destination_marker.mesh=mark_mesh
    var mark_mat := StandardMaterial3D.new()
    mark_mat.albedo_color=Color("#d1ad70")
    mark_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    destination_marker.material_override=mark_mat
    destination_marker.position=Vector3(0,.06,0)
    destination_marker.visible=false
    add_child(destination_marker)

func _shape_box(parent: Node3D, label: String, at: Vector3, size: Vector3, color: Color) -> void:
    var obj := MeshInstance3D.new()
    obj.name=label
    var m := BoxMesh.new()
    m.size=size
    obj.mesh=m
    var mat := StandardMaterial3D.new()
    mat.albedo_color=color
    mat.roughness=1
    obj.material_override=mat
    obj.position=at
    parent.add_child(obj)

func _shape_sphere(parent: Node3D, label: String, at: Vector3, size: Vector3, color: Color) -> void:
    var obj := MeshInstance3D.new()
    obj.name=label
    var m := SphereMesh.new()
    m.radius=.5
    m.height=1
    m.radial_segments=10
    m.rings=6
    obj.mesh=m
    var mat := StandardMaterial3D.new()
    mat.albedo_color=color
    mat.roughness=1
    obj.material_override=mat
    obj.position=at
    obj.scale=size
    parent.add_child(obj)

func _make_camera() -> void:
    camera=Camera3D.new()
    camera.name="IsometricCamera3D"
    camera.projection=Camera3D.PROJECTION_ORTHOGONAL
    camera.size=camera_zoom
    camera.near=.1
    camera.far=140
    camera.current=true
    camera.position=Vector3(14,17,17)
    add_child(camera)
    camera.look_at(Vector3(0,.55,0),Vector3.UP)

func _make_navigation() -> void:
    grid=AStarGrid2D.new()
    grid.region=Rect2i(-16,-12,33,25)
    grid.cell_size=Vector2.ONE
    grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    grid.update()
    for x in range(-16,17):
        for z in range(-12,13):
            if not room.walkable(Vector2(float(x)*CELL,float(z)*CELL),.27):
                grid.set_point_solid(Vector2i(x,z),true)

func _cell(at: Vector3) -> Vector2i:
    return Vector2i(roundi(at.x/CELL),roundi(at.z/CELL))

func _safe_cell(wish: Vector3) -> Vector2i:
    var id := _cell(wish)
    if grid.is_in_boundsv(id) and not grid.is_point_solid(id):
        return id
    var best := _cell(player.global_position)
    var closest := INF
    for distance in range(1,9):
        for x in range(id.x-distance,id.x+distance+1):
            for z in range(id.y-distance,id.y+distance+1):
                var check:=Vector2i(x,z)
                if not grid.is_in_boundsv(check) or grid.is_point_solid(check):
                    continue
                var squared := Vector2(x,z).distance_squared_to(Vector2(id.x,id.y))
                if squared < closest:
                    closest=squared
                    best=check
        if closest < INF:
            break
    return best

func _walk_to(goal: Vector3, context: String = "") -> void:
    var start := _safe_cell(player.global_position)
    var end := _safe_cell(goal)
    var points: Array[Vector2i] = grid.get_id_path(start,end)
    route.clear()
    for p: Vector2i in points:
        route.append(Vector3(float(p.x)*CELL,0,float(p.y)*CELL))
    pending_context=context
    destination_marker.visible=true
    destination_marker.position=Vector3(float(end.x)*CELL,.06,float(end.y)*CELL)
    if route.is_empty():
        destination_marker.visible=false
        status_text.text="Отсюда не найти свободного пути."

func _physics_process(delta: float) -> void:
    var move := Vector3.ZERO
    if current_context == "" and not confirm.visible:
        if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
            move.z-=1
        if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
            move.z+=1
        if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
            move.x-=1
        if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
            move.x+=1
    if move.length() > .01:
        route.clear()
        pending_context=""
        destination_marker.visible=false
        move=move.normalized()
    elif not route.is_empty() and current_context == "":
        var point := route[0]
        var delta_to := point-player.global_position
        delta_to.y=0
        if delta_to.length() < .23:
            route.pop_front()
            if route.is_empty():
                destination_marker.visible=false
                if pending_context != "":
                    var reached:=pending_context
                    pending_context=""
                    _open_context(reached)
        else:
            move=delta_to.normalized()
    player.velocity=Vector3(move.x*SPEED,-.35,move.z*SPEED)
    player.move_and_slide()
    if move.length()>.01:
        player_visual.rotation.y=lerp_angle(player_visual.rotation.y,atan2(move.x,move.z),minf(1,delta*9))
    var target_pivot:=Vector3(player.global_position.x*.34,.5,player.global_position.z*.34)
    var desired:=target_pivot+Vector3(14,17,17)
    camera.global_position=camera.global_position.lerp(desired,minf(1,delta*2.2))
    camera.look_at(target_pivot,Vector3.UP)

func _process(dt: float) -> void:
    var wanted := 1.0 if drawer_opened else 0.0
    drawer_progress=move_toward(drawer_progress,wanted,dt*1.5)
    room.drawer_open_amount(drawer_progress)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode==KEY_ESCAPE:
            _close_context()
            get_viewport().set_input_as_handled()
        elif event.keycode==KEY_E and current_context=="":
            _nearest_interaction()
            get_viewport().set_input_as_handled()
    if event is InputEventMouseButton and event.pressed and current_context=="":
        if event.button_index==MOUSE_BUTTON_WHEEL_UP:
            camera_zoom=maxf(12.0,camera_zoom-1.0)
            camera.size=camera_zoom
        elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
            camera_zoom=minf(24,camera_zoom+1.0)
            camera.size=camera_zoom
        elif event.button_index==MOUSE_BUTTON_LEFT:
            var mouse:=get_viewport().get_mouse_position()
            var ray_from:=camera.project_ray_origin(mouse)
            var ray_to:=ray_from+camera.project_ray_normal(mouse)*110
            var params:=PhysicsRayQueryParameters3D.create(ray_from,ray_to,1)
            var hit:=get_world_3d().direct_space_state.intersect_ray(params)
            if hit.is_empty():
                return
            var collider: Object=hit["collider"]
            if collider.has_meta("context"):
                var context:=str(collider.get_meta("context"))
                if room.targets.has(context):
                    var goal: Vector3=room.targets[context]
                    _walk_to(goal,context)
            elif collider is StaticBody3D:
                var point: Vector3=hit["position"]
                _walk_to(Vector3(point.x,0,point.z))
            get_viewport().set_input_as_handled()

func _nearest_interaction() -> void:
    var nearest := ""
    var best := 1.85
    for key: String in room.targets:
        if key=="door":
            continue
        var pos: Vector3=room.targets[key]
        var dist:=player.global_position.distance_to(pos)
        if dist<best:
            best=dist
            nearest=key
    if nearest!="":
        _open_context(nearest)
    else:
        status_text.text="Подойди к предмету или человеку, чтобы взаимодействовать."

func _panel(bg: Color, edge: Color) -> StyleBoxFlat:
    var s:=StyleBoxFlat.new()
    s.bg_color=bg
    s.border_color=edge
    s.set_border_width_all(1)
    s.set_corner_radius_all(5)
    s.content_margin_left=17
    s.content_margin_right=17
    s.content_margin_top=11
    s.content_margin_bottom=10
    return s

func _button(label: String) -> Button:
    var b:=Button.new()
    b.text=label
    b.custom_minimum_size=Vector2(0,35)
    b.add_theme_color_override("font_color",TEXT_COLOR)
    b.add_theme_color_override("font_hover_color",Color.WHITE)
    b.add_theme_stylebox_override("normal",_panel(Color("#283237"),Color("#6b6150")))
    b.add_theme_stylebox_override("hover",_panel(Color("#38413f"),GOLD))
    return b

func _make_ui() -> void:
    canvas=CanvasLayer.new()
    canvas.name="GameHUD"
    add_child(canvas)
    ui_root=Control.new()
    ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ui_root.mouse_filter=Control.MOUSE_FILTER_IGNORE
    canvas.add_child(ui_root)
    var header:=PanelContainer.new()
    header.add_theme_stylebox_override("panel",_panel(Color("#20292bd9"),Color("#6b6352")))
    header.anchor_left=.025
    header.anchor_top=.018
    header.anchor_right=.39
    header.anchor_bottom=.12
    ui_root.add_child(header)
    var header_v:=VBoxContainer.new()
    header.add_child(header_v)
    var title:=Label.new()
    title.text="ТРИЗНАДЦАТЫЙ ГОЛОС  /  КАБИНЕТ ЭДРИКА"
    title.add_theme_color_override("font_color",GOLD)
    title.add_theme_font_size_override("font_size",16)
    header_v.add_child(title)
    hud_time=Label.new()
    hud_time.add_theme_color_override("font_color",TEXT_COLOR)
    header_v.add_child(hud_time)
    var actions:=HBoxContainer.new()
    actions.anchor_left=.60
    actions.anchor_right=.978
    actions.anchor_top=.025
    actions.anchor_bottom=.094
    actions.add_theme_constant_override("separation",7)
    ui_root.add_child(actions)
    var journal_btn:=_button("Дневник")
    journal_btn.pressed.connect(_show_journal)
    actions.add_child(journal_btn)
    var wait_btn:=_button("Время")
    wait_btn.pressed.connect(_confirm_wait)
    actions.add_child(wait_btn)
    var reset_btn:=_button("Перезапуск")
    reset_btn.pressed.connect(_restart)
    actions.add_child(reset_btn)
    var foot:=PanelContainer.new()
    foot.anchor_left=.03
    foot.anchor_right=.97
    foot.anchor_top=.907
    foot.anchor_bottom=.982
    foot.add_theme_stylebox_override("panel",_panel(Color("#1f292bd9"),Color("#665948")))
    ui_root.add_child(foot)
    var bottom_v:=VBoxContainer.new()
    foot.add_child(bottom_v)
    help_text=Label.new()
    help_text.add_theme_font_size_override("font_size",12)
    help_text.add_theme_color_override("font_color",Color("#baa98d"))
    help_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    bottom_v.add_child(help_text)
    status_text=Label.new()
    status_text.add_theme_font_size_override("font_size",14)
    status_text.add_theme_color_override("font_color",TEXT_COLOR)
    status_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    bottom_v.add_child(status_text)
    dialogue=PanelContainer.new()
    dialogue.anchor_left=.12
    dialogue.anchor_right=.88
    dialogue.anchor_top=.48
    dialogue.anchor_bottom=.90
    dialogue.add_theme_stylebox_override("panel",_panel(Color("#1c2627f0"),GOLD))
    ui_root.add_child(dialogue)
    var dv:=VBoxContainer.new()
    dv.add_theme_constant_override("separation",8)
    dialogue.add_child(dv)
    dialogue_heading=Label.new()
    dialogue_heading.add_theme_color_override("font_color",GOLD)
    dialogue_heading.add_theme_font_size_override("font_size",19)
    dv.add_child(dialogue_heading)
    dialogue_body=Label.new()
    dialogue_body.add_theme_color_override("font_color",TEXT_COLOR)
    dialogue_body.add_theme_font_size_override("font_size",17)
    dialogue_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    dialogue_body.custom_minimum_size=Vector2(0,88)
    dv.add_child(dialogue_body)
    var scroll:=ScrollContainer.new()
    scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
    dv.add_child(scroll)
    choices=VBoxContainer.new()
    choices.size_flags_horizontal=Control.SIZE_EXPAND_FILL
    choices.add_theme_constant_override("separation",5)
    scroll.add_child(choices)
    var close:=_button("Закончить разговор / вернуться к комнате")
    close.pressed.connect(_close_context)
    dv.add_child(close)
    dialogue.visible=false
    confirm=ConfirmationDialog.new()
    confirm.title="Затраты времени"
    confirm.get_ok_button().text="Подтвердить"
    confirm.get_cancel_button().text="Отмена"
    confirm.confirmed.connect(_confirm_action)
    add_child(confirm)

func _sync_status() -> void:
    hud_time.text=state.period_label()

func _open_context(context: String) -> void:
    if context=="door":
        status_text.text="Из кабинета виден коридор. Пока мы проверяем одну комнату."
        return
    current_context=context
    route.clear()
    destination_marker.visible=false
    var title: String = str({"desk":"Стол Эдрика","drawer":"Секретный ящик","ledger":"Картотека","marta":"Марта"}.get(context,context))
    dialogue_heading.text=str(title)
    if context=="marta":
        var intro:=state.meet("marta")
        dialogue_body.text=intro if intro!="" else "Марта поправляет связку ключей. По её взгляду трудно понять, устала она сильнее или рассержена."
    elif context=="drawer":
        dialogue_body.text="За старой передней панелью скрывается пружинный механизм. Ты помнишь его с детства."
    elif context=="desk":
        dialogue_body.text="Ящики выдвинуты. Кто-то тщательно искал здесь документы; на полу лежат надорванные конверты."
    else:
        dialogue_body.text="Открытые архивные секции, исчезнувшие папки и несколько записей на полях."
    _refresh_options()
    dialogue.visible=true

func _refresh_options() -> void:
    for child in choices.get_children():
        child.queue_free()
    if current_context=="":
        return
    if current_context=="drawer" and drawer_opened:
        var done:=Label.new()
        done.text="Ящик уже открыт. Письма в нём нет."
        done.add_theme_color_override("font_color",TEXT_COLOR)
        choices.add_child(done)
        return
    var available: Array[Dictionary]=state.actions_for(current_context)
    for a: Dictionary in available:
        var id:=str(a.get("id",""))
        var label:=str(a.get("text",id))
        if bool(state.dialogue_history.get(id,false)):
            label="✓  "+label
        if int(a.get("cost",0))>0:
            label+="   [ЗАЙМЁТ ПЕРИОД]"
        var b:=_button(label)
        b.pressed.connect(_choose_action.bind(id))
        choices.add_child(b)
    if available.is_empty():
        var empty:=Label.new()
        empty.text="Сейчас здесь больше нечего предпринимать."
        empty.add_theme_color_override("font_color",TEXT_COLOR)
        choices.add_child(empty)

func _choose_action(id: String) -> void:
    var a:=state.find_action(id)
    if not state.can_use(a):
        dialogue_body.text="Обстоятельства изменились. Теперь это действие недоступно."
        _refresh_options()
        return
    if int(a.get("cost",0))>0:
        pending_action=id
        confirm.dialog_text="«%s» займёт один игровой период. Пока ты занят, другие люди могут выполнить собственные планы. Продолжить?" % str(a.get("text",""))
        confirm.popup_centered(Vector2i(540,200))
        return
    _execute_action(id)

func _confirm_action() -> void:
    var act:=pending_action
    pending_action=""
    if act=="__wait__":
        var old: int=int(state.world["period"])
        var events: Array[String]=state.advance_period("wait")
        current_context="__time__"
        dialogue_heading.text="ВРЕМЯ ПРОШЛО · "+state.period_label()
        dialogue_body.text=HouseState.elapsed_period_caption(old)+"\n\n"+"\n\n".join(PackedStringArray(events))
        for child in choices.get_children():
            child.queue_free()
        dialogue.visible=true
        _sync_status()
    elif act!="":
        _execute_action(act)

func _execute_action(id: String) -> void:
    var result:=state.use_action(id)
    if result.has("error"):
        dialogue_body.text=str(result["error"])
        _refresh_options()
        return
    if id=="drawer_open":
        drawer_opened=true
    var message:=str(result.get("response",""))
    var scenes: Array[String]=result.get("scenes",[])
    if not scenes.is_empty():
        message+="\n\n"+"\n\n".join(PackedStringArray(scenes))
    if message.is_empty():
        message="Ты не находишь ничего нового."
    dialogue_body.text=message
    _sync_status()
    _refresh_options()

func _close_context() -> void:
    current_context=""
    dialogue.visible=false

func _confirm_wait() -> void:
    if current_context!="":
        _close_context()
    pending_action="__wait__"
    confirm.dialog_text="Провести остаток %s без большого дела? Остальные персонажи попытаются осуществить свои намерения." % state.period_name().to_lower()
    confirm.popup_centered(Vector2i(550,195))

func _show_journal() -> void:
    current_context="__journal__"
    dialogue_heading.text="Записи и свидетельства"
    var body: String="Ты знаешь, что отец арестован, а обещанного письма нет в кабинете."
    for line: String in state.observations:
        body+="\n• "+line
    dialogue_body.text=body
    for child in choices.get_children():
        child.queue_free()
    dialogue.visible=true

func _restart() -> void:
    state.reset()
    player.global_position=Vector3(.7,0,4.0)
    route.clear()
    pending_context=""
    drawer_opened=false
    drawer_progress=0
    _close_context()
    _sync_status()
    status_text.text="Сцена перезапущена. Утро второго дня."

