extends SceneTree
func _initialize():check.call_deferred()
func check():
    var game=load("res://main.tscn").instantiate()
    root.add_child(game)
    await physics_frame
    var camera=game.cam
    var wheel=InputEventMouseButton.new()
    wheel.pressed=true
    wheel.button_index=MOUSE_BUTTON_WHEEL_UP
    for i in 12:game._unhandled_input(wheel)
    for i in 80:await physics_frame
    assert(abs(camera.size-3.55)<.01)
    var e=InputEventMouseButton.new()
    e.button_index=MOUSE_BUTTON_LEFT
    e.pressed=true
    e.position=camera.unproject_position(game.ACTORS["Марта"])
    game._unhandled_input(e)
    for i in 150:await physics_frame
    print(game.speaking," ",game.panel.size," ",camera.size)
    assert(game.speaking=="Марта" and game.panel.visible)
    assert(abs(game.panel.size.x/root.get_visible_rect().size.x-.35)<.02)
    assert(camera==root.get_camera_3d() and abs(camera.size-3.55)<.01)
    for k in [KEY_1,KEY_2,KEY_ESCAPE]:
        var key=InputEventKey.new()
        key.physical_keycode=k
        key.pressed=true
        game._unhandled_input(key)
    assert(game.seen.size()==2 and not game.panel.visible)
    wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
    for i in 12:game._unhandled_input(wheel)
    for i in 90:await physics_frame
    assert(abs(camera.size-6.35)<.01)
    for target in ["Архив","Стол","Марта"]:
        e.position=camera.unproject_position(game.ACTORS[target])
        game._unhandled_input(e)
        for i in 300:
            await physics_frame
            if game.speaking==target:break
        print("CLICK ",target," ",game.speaking)
        assert(game.speaking==target)
        if target=="Марта":assert(game.speech.text==game.text.repeat_line)
        game.finish()
        for i in 50:await physics_frame
    print("CONTROLS OK")
    quit()
