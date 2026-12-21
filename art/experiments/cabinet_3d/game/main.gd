extends Node3D

const INK=preload("res://gouache.gdshader")
const GOLD=Color("e9c88a")
const PAPER=Color("fff0cf")
const DARK=Color("231c20")
const ACTORS={"Марта":Vector3(.33,1.43,-1.04),"Стол":Vector3(.1,.86,.22),"Архив":Vector3(2.31,1.5,-1.55)}
const APPROACH={"Марта":Vector3(.05,0,1.03),"Стол":Vector3(.38,0,.89),"Архив":Vector3(2.05,0,.05)}
var cam=Camera3D.new()
var actor=CharacterBody3D.new()
var hero:Node3D
var marta:Node3D
var grid=AStarGrid2D.new()
var steps=[]
var pending=""
var stuck=0.
var phases=0.
var gait=0.
var near_name=""
var zoom=6.12
var focus=Vector3(0,1.43,.29)
var base_focus=focus
var panel=PanelContainer.new()
var hud=CanvasLayer.new()
var prompt:Label
var markers={}
var speaking=""
var seen=[]
var history=[]
var talked=false
var choices=VBoxContainer.new()
var speech=RichTextLabel.new()
var portrait=TextureRect.new()
var title:Label
var foot=Label.new()

var text:Dictionary
var targets=[]
var joints={}


func build_model(scene:PackedScene,person:bool):
    var node=scene.instantiate()
    add_child(node)
    var meshes=node.find_children("*","MeshInstance3D",true,false)
    if node is MeshInstance3D: meshes.append(node)
    for part in meshes:
        for i in part.mesh.get_surface_count():
            var src=part.mesh.surface_get_material(i)
            var m=ShaderMaterial.new()
            m.shader=INK
            var tag=src.resource_name
            m.set_shader_parameter("pigment",src.albedo_color)
            m.set_shader_parameter("person",person)
            m.set_shader_parameter("floorboard","Oak board" in tag)
            m.set_shader_parameter("glazed","Bronze" in tag or "Gilt" in tag)
            m.set_shader_parameter("luminous","Mist" in tag or "Flame" in tag)
            m.set_shader_parameter("textile",src.albedo_texture!=null)
            if src.albedo_texture: m.set_shader_parameter("paint",src.albedo_texture)
            part.set_surface_override_material(i,m)
    return node

func block(x,z,w,d):
    var ob=StaticBody3D.new()
    add_child(ob)
    ob.position=Vector3(x,.75,z)
    var shape=CollisionShape3D.new()
    shape.shape=BoxShape3D.new()
    shape.shape.size=Vector3(w,1.5,d)
    ob.add_child(shape)
    for i in range(-34,35):
        for j in range(-23,33):
            if abs(x-i*.1)<w/2+.26 and abs(z-j*.1)<d/2+.26:
                grid.set_point_solid(Vector2i(i,j))

func contact(base,pos,dim):
    var shadow=MeshInstance3D.new()
    shadow.mesh=PlaneMesh.new()
    shadow.mesh.size=dim
    shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var ink=ShaderMaterial.new()
    ink.shader=preload("res://contact.gdshader")
    shadow.material_override=ink
    base.add_child(shadow)
    shadow.position=pos

func lighting():
    var world=WorldEnvironment.new()
    add_child(world)
    var env=Environment.new()
    world.environment=env
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color("19171e")
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("ffe5d2")
    env.ambient_light_energy=.48
    var sun=DirectionalLight3D.new()
    add_child(sun)
    sun.rotation_degrees=Vector3(-51,-36,0)
    sun.light_color=Color("ffe9cf")
    sun.light_energy=.88
    sun.shadow_enabled=true
    sun.directional_shadow_max_distance=22
    sun.shadow_opacity=.66
    for spec in [[Vector3(-1.62,2.25,-1.65),Color("ffe1b0"),1.65,4.15],[Vector3(1.28,1.37,.25),Color("ffab52"),.7,1.48],[Vector3(-.45,2.68,1.75),Color("e1e7ff"),.94,4.85]]:
        var l=OmniLight3D.new()
        add_child(l)
        l.position=spec[0]
        l.light_color=spec[1]
        l.light_energy=spec[2]
        l.omni_range=spec[3]
        l.shadow_enabled=spec[2]>3
    add_child(cam)
    cam.projection=Camera3D.PROJECTION_ORTHOGONAL
    cam.current=true
    cam.size=zoom
    cam.position=focus+Vector3(4,8.06,12)
    cam.look_at(focus)

func _ready():
    text=JSON.parse_string(FileAccess.get_file_as_string("res://marta.json"))
    build_model(preload("res://study.glb"),false)
    marta=build_model(preload("res://housekeeper.glb"),true)
    marta.position=Vector3(.33,.002,-1.04)
    hero=build_model(preload("res://varen.glb"),true)
    add_child(actor)
    actor.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
    hero.reparent(actor)
    for joint in ["ArmL","ArmR","ThighL","ThighR","ShinL","ShinR","Head"]:
        joints[joint]=hero.find_child(joint,true,false)
    for side in ["L","R"]: joints["Shin"+side].reparent(joints["Thigh"+side])
    var col=CollisionShape3D.new()
    col.shape=CapsuleShape3D.new()
    col.shape.radius=.225
    col.shape.height=1.77
    actor.add_child(col)
    col.position.y=.9
    actor.position=Vector3(-1.33,0,1.77)
    hero.rotation.y=2.64
    grid.region=Rect2i(-34,-23,69,56)
    grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    grid.update()
    for rect in [[-3.44,.4,.23,6.1],[3.46,.4,.22,6.1],[0,-2.22,7.,.24],[0,3.3,7.,.24],[.39,0.,2.57,1.04],[1.95,-1.81,2.72,.63],[-2.7,-1.0,.89,.76],[-1.11,-1.11,.68,.63],[.33,-1.04,.52,.41],[-1.68,.42,.53,.42],[2.5,-.6,.55,.41],[2.97,-1.28,.29,.56]]:
        block(rect[0],rect[1],rect[2],rect[3])
    contact(actor,Vector3(0,.032,0),Vector2(.79,.52))
    contact(marta,Vector3(0,.016,0),Vector2(1.03,.76))
    contact(self,Vector3(.33,.031,.0),Vector2(3.44,1.82))
    contact(self,Vector3(-1.1,.013,-1.1),Vector2(1.16,1.07))
    lighting()
    gui()
    var args=OS.get_cmdline_user_args()
    if "--test" in args: run_test()
    if "--capture" in args: capture()

func goto(point,action=""):
    var cell=Vector2i(roundi(point.x*10),roundi(point.z*10))
    var nearest=Vector2i.ZERO
    var best=INF
    for i in range(-32,33):
        for j in range(-20,31):
            var k=Vector2i(i,j)
            if not grid.is_point_solid(k) and k.distance_squared_to(cell)<best:
                best=k.distance_squared_to(cell)
                nearest=k
    var start=Vector2i(roundi(actor.position.x*10),roundi(actor.position.z*10))
    if grid.is_point_solid(start):
        var dmin=INF
        for x in range(-2,3):
            for y in range(-2,3):
                var alt=Vector2i(roundi(actor.position.x*10)+x,roundi(actor.position.z*10)+y)
                var cost=x*x+y*y
                if grid.is_in_boundsv(alt) and not grid.is_point_solid(alt) and cost<dmin:
                    dmin=cost
                    start=alt
    steps=grid.get_id_path(start,nearest)
    pending=action
    if steps.size()>1: steps.pop_front()

func walk(dt):
    var v=Vector3.ZERO
    if speaking=="":
        var input=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
        input+=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
        if input.length()>.1:
            steps.clear()
            pending=""
            v=Vector3(input.x,0,input.y).rotated(Vector3.UP,atan2(4.,12.)).normalized()
        elif steps.size():
            var k=steps[0]
            var diff=Vector3(k.x*.1,0,k.y*.1)-actor.position
            if diff.length()<.048: steps.pop_front()
            else: v=diff.normalized()
        elif pending!="":
            var name_now=pending
            pending=""
            if actor.position.distance_to(APPROACH[name_now])<.48: interact(name_now)
    actor.velocity=v*1.91
    actor.move_and_slide()
    if steps.size()>0 and v.length()>.1 and actor.get_real_velocity().length()<.1:
        stuck+=dt
        if stuck>.35:
            steps.clear()
            pending=""
    else: stuck=0.
    if v.length()>.1: hero.rotation.y=lerp_angle(hero.rotation.y,atan2(v.x,v.z),min(1.,dt*14.))
    gait=move_toward(gait,min(1.,actor.get_real_velocity().length()),dt*8.)
    phases+=dt*9.4*gait
    for side in ["R","L"]:
        var angle=phases+(PI if side=="L" else 0.)
        joints["Thigh"+side].rotation.x=.39*sin(angle)*gait
        joints["Shin"+side].rotation.x=.55*max(0.,cos(angle))*gait
        joints["Arm"+side].rotation.x=-.29*sin(angle)*gait
    hero.position.y=.018+.025*abs(sin(phases))*gait
    hero.rotation.z=.026*sin(phases)*gait

func _physics_process(dt):
    walk(dt)
    var to_hero=actor.position-marta.position
    marta.rotation.y=lerp_angle(marta.rotation.y,clamp(atan2(to_hero.x,to_hero.z)+.21,-.45,.65),min(1.,dt*4.))
    near_name=""
    var distance=1.62
    for target in APPROACH:
        var d=actor.position.distance_to(APPROACH[target])
        if d<distance:
            near_name=target
            distance=d
    if near_name=="Стол" and not talked and actor.position.x<.35: near_name="Марта"
    prompt.text="E   ·   "+near_name if near_name!="" else "Выберите предмет или персонажа"
    cam.size=lerp(cam.size,zoom,min(1.,dt*10.))
    var anchor=actor.position+Vector3(0,1.03,-.26)
    if speaking!="":
        anchor=(actor.position+ACTORS[speaking])*.5+Vector3(0,.37,0)
    var goal=base_focus.lerp(anchor,clamp((6.-zoom)/2.5,0.,1.))
    if speaking!="": goal+=cam.global_basis.x*cam.size*get_viewport().get_visible_rect().size.aspect()*.175
    focus=focus.lerp(goal, min(1.,dt*8.))
    cam.position=focus+Vector3(4,8.06,12)
    for key in markers:
        var node=markers[key]
        node.visible=speaking=="" and (Input.is_physical_key_pressed(KEY_ALT) or hover(key,get_viewport().get_mouse_position()))
        node.position=cam.unproject_position(ACTORS[key])-Vector2(44,55)

func hover(key,mouse):
    var center=cam.unproject_position(ACTORS[key])
    var scale_px=get_viewport().get_visible_rect().size.y/cam.size
    var bounds={"Марта":Vector2(.33,.46),"Стол":Vector2(.97,.27),"Архив":Vector2(.83,.73)}
    var p=(mouse-center)/scale_px
    return abs(p.x)<bounds[key].x and abs(p.y)<bounds[key].y

func _unhandled_input(e):
    if e is InputEventKey and e.pressed and not e.echo:
        match e.physical_keycode:
            KEY_ESCAPE:
                if speaking!="": finish()
                else: get_tree().quit()
            KEY_E:
                if speaking=="" and near_name!="": goto(APPROACH[near_name],near_name)
            KEY_F11: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode()==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)
            KEY_1,KEY_2,KEY_3,KEY_4:
                var index=e.physical_keycode-KEY_1
                if speaking!="" and index<targets.size(): targets[index].call()
    if e is InputEventMouseButton and e.pressed:
        if e.button_index==MOUSE_BUTTON_WHEEL_UP: zoom=max(3.55,zoom-.45)
        if e.button_index==MOUSE_BUTTON_WHEEL_DOWN: zoom=min(6.35,zoom+.45)
        if speaking!="": return
        if e.button_index==MOUSE_BUTTON_LEFT:
            for key in ACTORS:
                if hover(key,e.position):
                    goto(APPROACH[key],key)
                    return
            var p=Plane(Vector3.UP,0).intersects_ray(cam.project_ray_origin(e.position),cam.project_ray_normal(e.position))
            if p!=null: goto(p)

func frame(bg,border,width=1,margin=12):
    var style=StyleBoxFlat.new()
    style.bg_color=bg
    style.border_color=border
    style.set_border_width_all(width)
    style.set_content_margin_all(margin)
    style.set_corner_radius_all(4)
    return style

func label(t,size,c):
    var node=Label.new()
    node.text=t
    node.add_theme_font_size_override("font_size",size)
    node.add_theme_color_override("font_color",c)
    node.mouse_filter=Control.MOUSE_FILTER_IGNORE
    return node

func gui():
    add_child(hud)
    for key in ACTORS:
        var mark=label("  ◇  "+key+"  ",17,GOLD)
        mark.add_theme_stylebox_override("normal",frame(DARK,GOLD,1,5))
        hud.add_child(mark)
        markers[key]=mark
    hud.add_child(foot)
    foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    foot.offset_top=-42
    foot.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
    foot.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
    foot.text="ЛКМ   Идти и осмотреть       ·       WASD   Движение       ·       Alt   Подсветка       ·       Колесо   Масштаб       ·       F11   Экран       ·       Esc   Выход"
    foot.add_theme_stylebox_override("normal",frame(Color("19151aeb"),Color("715336"),1,6))
    foot.add_theme_color_override("font_color",PAPER)
    foot.mouse_filter=Control.MOUSE_FILTER_IGNORE
    prompt=label("",17,PAPER)
    hud.add_child(prompt)
    prompt.position=Vector2(24,24)
    prompt.add_theme_stylebox_override("normal",frame(DARK,Color("a27e4b"),1,10))
    hud.add_child(panel)
    panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    panel.anchor_left=.65
    panel.add_theme_stylebox_override("panel",frame(Color("211a1dfc"),Color("977447"),1,22))
    var column=VBoxContainer.new()
    column.add_theme_constant_override("separation",11)
    panel.add_child(column)
    var row=HBoxContainer.new()
    row.add_theme_constant_override("separation",16)
    column.add_child(row)
    portrait.texture=preload("res://portrait.png")
    portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
    portrait.custom_minimum_size=Vector2(126,126)
    var pm=ShaderMaterial.new()
    pm.shader=preload("res://portrait.gdshader")
    portrait.material=pm
    row.add_child(portrait)
    var names=VBoxContainer.new()
    names.alignment=BoxContainer.ALIGNMENT_CENTER
    row.add_child(names)
    names.add_child(label("ДОМ ВАРЕНОВ",14,GOLD))
    title=label("Марта",30,PAPER)
    names.add_child(title)
    var sub=label("Экономка",16,Color("c1a48a"))
    sub.name="Role"
    names.add_child(sub)
    var sep=HSeparator.new()
    column.add_child(sep)
    speech.size_flags_vertical=Control.SIZE_EXPAND_FILL
    speech.add_theme_color_override("default_color",PAPER)
    speech.add_theme_font_size_override("normal_font_size",19)
    speech.add_theme_constant_override("line_separation",6)
    speech.scroll_following=true
    speech.selection_enabled=true
    column.add_child(speech)
    choices.add_theme_constant_override("separation",7)
    column.add_child(choices)
    column.add_child(label("1–4   Выбор     ·     Esc   Закрыть",14,GOLD))
    panel.hide()

func option(caption,fn,used=false):
    targets.append(fn)
    var btn=Button.new()
    btn.text=str(targets.size())+"    "+caption
    btn.alignment=HORIZONTAL_ALIGNMENT_LEFT
    btn.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
    btn.custom_minimum_size.y=49
    btn.add_theme_font_size_override("font_size",17)
    btn.add_theme_color_override("font_color",Color("ae9d8f") if used else PAPER)
    btn.add_theme_stylebox_override("normal",frame(Color("35292a"),Color("634839"),1,11))
    btn.add_theme_stylebox_override("hover",frame(Color("594030"),GOLD,1,11))
    btn.pressed.connect(fn)
    choices.add_child(btn)

func show_options():
    targets.clear()
    for child in choices.get_children():
        choices.remove_child(child)
        child.queue_free()
    speech.text="\n\n".join(history)
    if speaking=="Марта":
        for i in text.options.size():
            option(text.options[i].question,answer.bind(i),i in seen)
    option("Закончить разговор" if speaking=="Марта" else "Отойти",finish)

func answer(i):
    if i not in seen: seen.append(i)
    history.append("Вы   ·   "+text.options[i].question+"\n"+text.options[i].reply)
    show_options()

func interact(who):
    speaking=who
    portrait.visible=who=="Марта"
    title.text=who
    title.get_parent().get_node("Role").visible=who=="Марта"
    var turn=ACTORS[who]-actor.position
    hero.rotation.y=atan2(turn.x,turn.z)
    history.clear()
    if who=="Марта":
        history.append(text.repeat_line if talked else text.first_line)
        talked=true
    elif who=="Стол":
        history.append("Лист свесился с края стола. Под ним видна золотая вышивка.\n\nПеро всё ещё в чернильнице.")
    else:
        history.append("Между корешками зияют пустоты. У раскрытой дверцы на полу лежит вынутый ящик.")
    panel.show()
    foot.hide()
    prompt.hide()
    show_options()

func finish():
    panel.hide()
    foot.show()
    prompt.show()
    speaking=""
    targets.clear()

func run_test():
    Engine.time_scale=1.
    await get_tree().physics_frame
    for key in ["Марта","Архив","Стол","Марта"]:
        goto(APPROACH[key],key)
        for i in 500:
            await get_tree().physics_frame
            if speaking!="":break
        if speaking!=key or not panel.visible or cam.projection!=Camera3D.PROJECTION_ORTHOGONAL:
            push_error("Route failed "+key+" "+str(actor.position))
            get_tree().quit(1)
            return
        if key=="Марта":
            targets[0].call()
            targets[1].call()
            if seen.size()!=2 or not speech.text.contains(text.options[1].reply):
                get_tree().quit(2)
                return
        finish()
        print("OK ",key)
    get_tree().quit()

func capture():
    var folder=OS.get_environment("TV_VIEWS")
    if folder.is_empty(): folder="/tmp/views"
    if DirAccess.make_dir_recursive_absolute(folder)!=OK:
        get_tree().quit(1)
        return
    for n in ["room","dialog","near"]:
        if n=="dialog":
            actor.position=APPROACH["Марта"]
            interact("Марта")
        if n=="near":
            finish()
            zoom=3.55
        for i in 15: await get_tree().process_frame
        await RenderingServer.frame_post_draw
        var result=get_viewport().get_texture().get_image().save_png(folder.path_join(n+".png"))
        if result!=OK:
            push_error("Capture failed: "+n)
            get_tree().quit(1)
            return
    get_tree().quit()
