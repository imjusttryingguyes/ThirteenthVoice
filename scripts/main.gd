extends Node2D
## First art-quality vertical slice. Built only from Godot-native nodes.
const HouseMap = preload("res://scripts/house_world.gd")
const PORTRAITS := {"marta": "res://assets/portraits/marta.jpg", "ruta": "res://assets/portraits/ruta.jpg", "nor": "res://assets/portraits/nor.jpg"}
const GOLD := Color("d4b485")
const TEXT := Color("eee3d0")
const MUTED := Color("99a3a7")
const DARK := Color("0e1920")
var state: HouseState
var room_map
var interface: Control
var scene_context := ""
var subject_label: Label
var person_card: HBoxContainer
var portrait: TextureRect
var response_text: RichTextLabel
var options: VBoxContainer
var period_label: Label
var location_label: Label
var journal_text: RichTextLabel
var journal_panel: PanelContainer
var confirm_box: ConfirmationDialog
var close_button: Button
var awaiting_action := ""
var situation_label: Label
var tip_label: Label
var intro_layer: Control
var aftermath_layer: Control
var ambience: AudioStreamPlayer
var paper_sound: AudioStreamPlayer
var bell_sound: AudioStreamPlayer

func _ready() -> void:
    state = HouseState.new()
    _create_scene()
    _create_ui()
    _play_audio()
    _sync_world()
    _show_intro()

func _create_scene() -> void:
    var bg := ColorRect.new()
    bg.color = Color("091319")
    bg.position = Vector2.ZERO
    bg.size = Vector2(1366, 768)
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bg.z_index = -10
    add_child(bg)
    room_map = HouseMap.new()
    room_map.position = Vector2(460, 172)
    room_map.player_cell = Vector2i(3, 6)
    room_map.player_visual = Vector2(3, 6)
    add_child(room_map)
    room_map.arrived_at.connect(_on_arrived)
    room_map.room_changed.connect(_on_room_changed)

func _panel_style(bg: Color, edge: Color = Color("6e6554")) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = edge
    s.set_border_width_all(1)
    s.set_corner_radius_all(9)
    s.content_margin_left = 14.0
    s.content_margin_right = 14.0
    s.content_margin_top = 11.0
    s.content_margin_bottom = 11.0
    return s

func _button_style(fill: Color, outline: Color) -> StyleBoxFlat:
    var s := _panel_style(fill, outline)
    s.content_margin_left = 13.0
    s.content_margin_right = 13.0
    s.content_margin_top = 9.0
    s.content_margin_bottom = 9.0
    return s

func _btn(t: String) -> Button:
    var b := Button.new()
    b.text = t
    b.add_theme_color_override("font_color", TEXT)
    b.add_theme_color_override("font_hover_color", GOLD)
    b.add_theme_color_override("font_pressed_color", GOLD)
    b.add_theme_stylebox_override("normal", _button_style(Color("253743"), Color("4a5860")))
    b.add_theme_stylebox_override("hover", _button_style(Color("304652"), GOLD))
    b.add_theme_stylebox_override("pressed", _button_style(Color("3b4950"), GOLD))
    b.add_theme_stylebox_override("focus", _button_style(Color.TRANSPARENT, Color.TRANSPARENT))
    b.custom_minimum_size = Vector2(0, 42)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.add_theme_font_size_override("font_size", 16)
    b.clip_text = true
    return b

func _label(t: String, px: int, color: Color = TEXT) -> Label:
    var l := Label.new()
    l.text = t
    l.add_theme_color_override("font_color", color)
    l.add_theme_font_size_override("font_size", px)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return l

func _create_ui() -> void:
    interface = Control.new()
    interface.name = "UI"
    interface.mouse_filter = Control.MOUSE_FILTER_IGNORE
    interface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    interface.size = Vector2(1366, 768)
    add_child(interface)

    var header := PanelContainer.new()
    header.position = Vector2(16, 12)
    header.size = Vector2(1334, 74)
    header.add_theme_stylebox_override("panel", _panel_style(Color("111c23", 0.97), Color("75654a")))
    interface.add_child(header)
    var title_v := VBoxContainer.new()
    title_v.add_theme_constant_override("separation", 1)
    header.add_child(title_v)
    title_v.add_child(_label("ТРИЗНАДЦАТЫЙ ГОЛОС", 28, GOLD))
    title_v.add_child(_label("Дом Варенов   •   демонстрация первой игровой сцены", 13, MUTED))
    period_label = _label("", 16, GOLD)
    period_label.position = Vector2(1068, 36)
    period_label.size = Vector2(255, 30)
    period_label.autowrap_mode = TextServer.AUTOWRAP_OFF
    period_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    interface.add_child(period_label)

    var side := PanelContainer.new()
    side.position = Vector2(925, 102)
    side.size = Vector2(425, 650)
    side.add_theme_stylebox_override("panel", _panel_style(Color("17252e", 0.98), Color("877456")))
    interface.add_child(side)
    var sv := VBoxContainer.new()
    sv.add_theme_constant_override("separation", 9)
    side.add_child(sv)
    subject_label = _label("Дом Варенов", 25, GOLD)
    sv.add_child(subject_label)
    person_card = HBoxContainer.new()
    person_card.custom_minimum_size.y = 168
    person_card.add_theme_constant_override("separation", 9)
    sv.add_child(person_card)
    portrait = TextureRect.new()
    portrait.custom_minimum_size = Vector2(116, 160)
    portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    person_card.add_child(portrait)
    var head_v := VBoxContainer.new()
    head_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    person_card.add_child(head_v)
    head_v.add_child(_label("ПЕРВОЕ ЗНАКОМСТВО", 12, MUTED))
    var guidance := _label("Каждый человек живёт собственной жизнью. Ты можешь осматривать дом, не расходуя время.", 16)
    guidance.custom_minimum_size.y = 140
    head_v.add_child(guidance)
    response_text = RichTextLabel.new()
    response_text.bbcode_enabled = false
    response_text.fit_content = false
    response_text.scroll_active = true
    response_text.custom_minimum_size = Vector2(0, 140)
    response_text.add_theme_color_override("default_color", TEXT)
    response_text.add_theme_font_size_override("normal_font_size", 17)
    response_text.add_theme_stylebox_override("normal", _panel_style(Color("101d25"), Color("34414b")))
    sv.add_child(response_text)
    var rule_label := _label("ВОЗМОЖНОСТИ", 12, MUTED)
    sv.add_child(rule_label)
    var scroll := ScrollContainer.new()
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    sv.add_child(scroll)
    options = VBoxContainer.new()
    options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    options.add_theme_constant_override("separation", 7)
    scroll.add_child(options)
    close_button = _btn("Завершить разговор")
    close_button.pressed.connect(_close_context)
    sv.add_child(close_button)

    var bottom := PanelContainer.new()
    bottom.position = Vector2(17, 642)
    bottom.size = Vector2(890, 111)
    bottom.add_theme_stylebox_override("panel", _panel_style(Color("111b23", 0.95), Color("4f5b5e")))
    interface.add_child(bottom)
    var bv := VBoxContainer.new()
    bv.add_theme_constant_override("separation", 6)
    bottom.add_child(bv)
    location_label = _label("Передняя", 17, GOLD)
    bv.add_child(location_label)
    situation_label = _label("", 14)
    bv.add_child(situation_label)
    tip_label = _label("Клик по полу — идти • клик по человеку — беседа • WASD/стрелки — ходить", 13, MUTED)
    bv.add_child(tip_label)

    var utilities := HBoxContainer.new()
    utilities.position = Vector2(19, 90)
    utilities.size = Vector2(884, 46)
    utilities.add_theme_constant_override("separation", 9)
    interface.add_child(utilities)
    var journal_btn := _btn("Дневник")
    journal_btn.pressed.connect(_toggle_journal)
    utilities.add_child(journal_btn)
    var time_btn := _btn("Провести время…")
    time_btn.pressed.connect(_confirm_wait)
    utilities.add_child(time_btn)
    var reset_btn := _btn("Перезапуск сцены")
    reset_btn.pressed.connect(_ask_restart)
    utilities.add_child(reset_btn)
    var save_btn := _btn("Сохранить")
    save_btn.pressed.connect(_save)
    utilities.add_child(save_btn)
    var issue_btn := _btn("Сообщить баг")
    issue_btn.pressed.connect(_report_issue)
    utilities.add_child(issue_btn)

    confirm_box = ConfirmationDialog.new()
    confirm_box.title = "Время — ресурс"
    confirm_box.ok_button_text = "Подтвердить"
    confirm_box.cancel_button_text = "Отмена"
    confirm_box.confirmed.connect(_on_confirm)
    interface.add_child(confirm_box)
    journal_panel = PanelContainer.new()
    journal_panel.position = Vector2(275, 155)
    journal_panel.size = Vector2(750, 460)
    journal_panel.visible = false
    journal_panel.add_theme_stylebox_override("panel", _panel_style(Color("17252e"), GOLD))
    interface.add_child(journal_panel)
    var jv := VBoxContainer.new()
    journal_panel.add_child(jv)
    jv.add_child(_label("ЛИЧНЫЕ ЗАПИСКИ", 23, GOLD))
    journal_text = RichTextLabel.new()
    journal_text.custom_minimum_size.y = 365
    journal_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
    journal_text.add_theme_font_size_override("normal_font_size", 17)
    journal_text.add_theme_color_override("default_color", TEXT)
    jv.add_child(journal_text)
    var jclose := _btn("Вернуться в дом")
    jclose.pressed.connect(func() -> void: journal_panel.visible = false)
    jv.add_child(jclose)
    _close_context()

func _play_audio() -> void:
    ambience = AudioStreamPlayer.new()
    ambience.stream = load("res://assets/audio/house_ambient.wav")
    ambience.volume_db = -16.0
    add_child(ambience)
    var looped: AudioStreamWAV = ambience.stream as AudioStreamWAV
    if looped != null:
        looped.loop_mode = AudioStreamWAV.LOOP_FORWARD
    ambience.play()
    paper_sound = AudioStreamPlayer.new()
    paper_sound.stream = load("res://assets/audio/page.wav")
    paper_sound.volume_db = -18.0
    add_child(paper_sound)
    bell_sound = AudioStreamPlayer.new()
    bell_sound.stream = load("res://assets/audio/bell.wav")
    bell_sound.volume_db = -14.0
    add_child(bell_sound)

func _sync_world() -> void:
    room_map.nor_visible = state.is_here("nor")
    room_map.nor_left = not state.is_here("nor")
    room_map.ruta_visible = state.is_here("ruta")
    room_map.npc_data["nor"]["pos"] = Vector2i(8, 4) if str(state.world["nor_status"]) == "admitted" else Vector2i(3, 3)
    room_map.label_overrides = {
        "nor": state.name_for("nor"),
        "ruta": state.name_for("ruta"),
        "marta": "Марта"
    }
    period_label.text = state.period_label()
    var notes: Array[String] = []
    notes.append("Вчера ночью в доме был обыск.")
    if bool(state.world["transition_done"]):
        notes.append("Утро закончилось. Посетители разошлись.")
    else:
        notes.append("В передней ждут посетители. Они не останутся здесь бесконечно.")
    if bool(state.world["desk_searched"]):
        notes.append("Кабинет уже тщательно обыскан.")
    situation_label.text = "  ".join(notes)
    room_map.queue_redraw()

func _show_intro() -> void:
    intro_layer = ColorRect.new()
    intro_layer.position = Vector2.ZERO
    intro_layer.size = Vector2(1366, 768)
    intro_layer.color = Color("081016", 0.98)
    interface.add_child(intro_layer)
    var cover := TextureRect.new()
    cover.position = Vector2(55, 68)
    cover.size = Vector2(750, 592)
    cover.texture = load("res://assets/art/house_cover.jpg")
    cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    intro_layer.add_child(cover)
    var pc := PanelContainer.new()
    pc.position = Vector2(800, 110)
    pc.size = Vector2(475, 525)
    pc.add_theme_stylebox_override("panel", _panel_style(Color("15222b", 0.98), GOLD))
    intro_layer.add_child(pc)
    var inner := VBoxContainer.new()
    inner.add_theme_constant_override("separation", 20)
    pc.add_child(inner)
    inner.add_child(_label("ТРИЗНАДЦАТЫЙ\nГОЛОС", 34, GOLD))
    inner.add_child(_label("Глава I  ·  Дом Варенов", 17, MUTED))
    inner.add_child(_label("День второй после убийства короля.\n\nКабинет отца разгромлен. Письмо исчезло. В передней ждут люди, которым от тебя что-то нужно.\n\nТы можешь выслушать их, разобраться в происходящем или заняться собственным делом. Но всё за одно утро сделать не получится.", 18))
    var start := _btn("ВОЙТИ В ДОМ")
    start.pressed.connect(_start_demo)
    inner.add_child(start)
    var foot := _label("Демо · 5–10 минут · движение кликом / WASD · решения без случайных бросков", 13, MUTED)
    inner.add_child(foot)

func _start_demo() -> void:
    if intro_layer != null:
        intro_layer.queue_free()
        intro_layer = null
    _close_context()

func _open_context(context: String) -> void:
    if not state.is_here(context):
        return
    scene_context = context
    if close_button != null:
        close_button.visible = true
    var title: String = ""
    var desc: String = ""
    if context in ["nor", "ruta", "marta"]:
        var intro: String = state.meet(context)
        title = state.name_for(context)
        desc = intro if intro != "" else "Ты вновь обращаешься к собеседнику."
    else:
        title = str(HouseMap.HOTSPOTS[context]["name"])
        desc = str(state.story.get("introductions", {}).get(context, ""))
    _display_context(title, desc)
    _sync_world()

func _display_context(title: String, description: String) -> void:
    subject_label.text = title
    var portrait_path: String = PORTRAITS.get(scene_context, "")
    person_card.visible = portrait_path != ""
    if portrait_path != "":
        portrait.texture = load(portrait_path)
    response_text.text = description
    _refresh_options()

func _refresh_options() -> void:
    for child in options.get_children():
        child.queue_free()
    if scene_context == "":
        subject_label.text = "Дом Варенов"
        person_card.visible = false
        response_text.text = "Выбери человека или предмет в доме. Короткие разговоры и осмотры не тратят игровое время. Большие решения требуют целого периода."
        return
    var available: Array[Dictionary] = state.actions_for(scene_context)
    if available.is_empty():
        var neutral := _label("Здесь пока больше нечего сделать.", 15, MUTED)
        options.add_child(neutral)
    for act in available:
        var ident: String = str(act["id"])
        var caption: String = str(act["text"])
        if state.dialogue_history.get(ident, false):
            caption = "✓  " + caption
        if int(act.get("cost", 0)) > 0:
            caption += "  ◷"
        var b := _btn(caption)
        b.alignment = HORIZONTAL_ALIGNMENT_LEFT
        b.pressed.connect(_request_action.bind(ident))
        options.add_child(b)

func _request_action(id: String) -> void:
    var action: Dictionary = state.find_action(id)
    if not state.can_use(action):
        _refresh_options()
        return
    if int(action.get("cost", 0)) > 0:
        awaiting_action = id
        confirm_box.dialog_text = "Это займёт один игровой период. Пока ты занят, другие люди попытаются выполнить свои планы. Продолжить?"
        confirm_box.popup_centered(Vector2i(530, 180))
    else:
        _perform(id)

func _perform(id: String) -> void:
    var result: Dictionary = state.use_action(id)
    if result.has("error"):
        response_text.text = str(result["error"])
        _refresh_options()
        return
    if paper_sound != null:
        paper_sound.play()
    _sync_world()
    var scenes: Array = result.get("scenes", [])
    if int(result.get("cost", 0)) > 0:
        _close_context()
        var body: String = str(result.get("response", ""))
        for line in scenes:
            body += "\n\n" + str(line)
        _show_aftermath(body)
    else:
        response_text.text = str(result.get("response", ""))
        if scene_context != "":
            _refresh_options()

func _show_aftermath(body: String) -> void:
    aftermath_layer = ColorRect.new()
    aftermath_layer.position = Vector2.ZERO
    aftermath_layer.size = Vector2(1366, 768)
    aftermath_layer.color = Color("050c12", 0.87)
    interface.add_child(aftermath_layer)
    var pc := PanelContainer.new()
    pc.position = Vector2(255, 105)
    pc.size = Vector2(856, 555)
    pc.add_theme_stylebox_override("panel", _panel_style(Color("1c2a33"), GOLD))
    aftermath_layer.add_child(pc)
    var vb := VBoxContainer.new()
    vb.add_theme_constant_override("separation", 18)
    pc.add_child(vb)
    vb.add_child(_label("ВРЕМЯ ПРОШЛО · " + state.period_label(), 21, GOLD))
    var sc := ScrollContainer.new()
    sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
    vb.add_child(sc)
    var message := _label(body, 21)
    message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sc.add_child(message)
    var continue_btn := _btn("ВЕРНУТЬСЯ В ДОМ")
    continue_btn.pressed.connect(func() -> void: aftermath_layer.queue_free(); aftermath_layer = null; _sync_world())
    vb.add_child(continue_btn)
    if bell_sound != null:
        bell_sound.play()

func _on_arrived(target: String) -> void:
    if not state.is_here(target):
        return
    _open_context(target)

func _on_room_changed(room: String) -> void:
    location_label.text = {"hall": "Передняя", "study": "Кабинет Эдрика", "nursery": "Старая детская"}.get(room, "Дом")
    state.world["room"] = room

func _unhandled_input(e: InputEvent) -> void:
    if intro_layer != null or aftermath_layer != null or journal_panel.visible:
        return
    if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
        if e.position.x < 917 and e.position.y > 146 and e.position.y < 636:
            room_map.click_at(e.position)
            get_viewport().set_input_as_handled()
    if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
        _close_context()

func _process(_delta: float) -> void:
    if room_map == null or interface == null:
        return
    if intro_layer != null or aftermath_layer != null:
        return
    var pointer: Vector2 = get_viewport().get_mouse_position()
    if pointer.x < 917 and pointer.y > 146 and pointer.y < 636:
        var target: String = room_map.target_at(pointer)
        if target != room_map.active_hover:
            room_map.active_hover = target
        if target != "":
            var hint: String = state.name_for(target) if target in ["marta", "ruta", "nor"] else str(HouseMap.HOTSPOTS[target]["name"])
            tip_label.text = "Навести: " + hint + " • нажми, чтобы подойти и взаимодействовать"
        else:
            tip_label.text = "Клик по полу — идти • клик по человеку — беседа • WASD/стрелки — ходить"

func _close_context() -> void:
    scene_context = ""
    if close_button != null:
        close_button.visible = false
    if subject_label != null:
        subject_label.text = "Дом Варенов"
    if person_card != null:
        person_card.visible = false
    if response_text != null:
        response_text.text = "Выбери человека или предмет в доме. Каждый персонаж имеет собственные цели, которые он попробует реализовать при переходе периода."
    if options != null:
        for child in options.get_children():
            child.queue_free()

func _confirm_wait() -> void:
    awaiting_action = "__wait__"
    confirm_box.dialog_text = "Провести остаток периода без значимого дела? Посетители начнут действовать самостоятельно, и время сдвинется."
    confirm_box.popup_centered(Vector2i(530, 180))

func _on_confirm() -> void:
    var id := awaiting_action
    awaiting_action = ""
    if id == "__restart__":
        _restart_now()
    elif id == "__wait__":
        var elapsed_period: int = int(state.world["period"])
        var scenes: Array[String] = state.advance_period("wait")
        _sync_world()
        _close_context()
        _show_aftermath(HouseState.elapsed_period_caption(elapsed_period) + "\n\n" + "\n\n".join(PackedStringArray(scenes)))
    elif id != "":
        _perform(id)

func _toggle_journal() -> void:
    journal_panel.visible = not journal_panel.visible
    if not journal_panel.visible:
        return
    var entries: Array[String] = ["Ты знаешь, что отец добровольно явился под стражу накануне гибели короля.", "Конверт, который он велел открыть после смерти монарха, исчез из тайника."]
    if state.has_knowledge("met_nor") or state.has_knowledge("nor_identity"):
        entries.append("Юстен Нор — бывший служащий отцовского архивного управления.")
    if state.has_knowledge("met_ruta") or state.has_knowledge("ruta_identity"):
        entries.append("Рута Вейл ищет помощи для заключённого брата.")
    if state.has_knowledge("adela_departed"):
        entries.append("По словам Марты, Адела Весс ушла из дома до рассвета.")
    if state.has_knowledge("saw_copy"):
        entries.append("Ты лично наблюдал за копированием Нором нескольких страниц реестра.")
    elif state.has_knowledge("nor_copy_witnessed"):
        entries.append("Марта рассказала, что видела, как Нор переписал часть реестра.")
    elif state.has_knowledge("heard_papers"):
        entries.append("Ты слышал, как посетитель сказал Марте, что получил необходимые бумаги. Самих бумаг ты не видел.")
    if state.has_knowledge("desk_search_result"):
        entries.append("Кабинет тщательно обыскан. Письмо не найдено; опись обыска неполна.")
    if bool(state.commitments["ruta_tomorrow"]):
        entries.append("Обещана встреча у тюрьмы утром следующего дня — это пока не выполненная помощь.")
    journal_text.text = "\n\n".join(PackedStringArray(entries))

func _ask_restart() -> void:
    awaiting_action = "__restart__"
    confirm_box.dialog_text = "Сбросить события, знакомства, обещания и историю реплик к началу сцены?"
    confirm_box.popup_centered(Vector2i(530, 180))

func _restart_now() -> void:
    state.reset()
    room_map.player_cell = Vector2i(3, 6)
    room_map.player_visual = Vector2(3, 6)
    room_map.route.clear()
    room_map.pending_target = ""
    journal_panel.visible = false
    _close_context()
    _sync_world()

func _report_issue() -> void:
    # Explicit click/tap initiates opening an external bug-report form.
    OS.shell_open("https://github.com/imjusttryingguyes/ThirteenthVoice/issues/new?template=bug_report.yml")

func _save() -> void:
    state.save_game()
    response_text.text = "Состояние сцены сохранено локально в папку пользователя Godot. Перезапуск сцены его не затрагивает."
