extends SceneTree
## Run with: godot --headless --path . --script res://tests/headless.gd
var passed: int = 0
var failed: Array[String] = []
func check(condition: bool, label: String) -> void:
    if not condition:
        failed.append(label)
        push_error("FAIL: " + label)
    else:
        passed += 1
func _initialize() -> void:
    var s := HouseState.new()
    check(s.story.get("actions", []).size() >= 25, "story loaded")
    check(s.actions_for("marta").is_empty(), "no unseen dialogue before meeting")
    s.meet("marta")
    check(not s.actions_for("marta").is_empty(), "marta met")
    var period_before: int = int(s.world["period"])
    for i in range(15):
        s.use_action("marta_raid")
        s.use_action("marta_father")
    check(int(s.world["period"]) == period_before, "free talk does not tick world")
    check(bool(s.dialogue_history.get("marta_raid", false)), "topic history")
    check(not s.can_use(s.find_action("marta_guard")), "no knowledge: cannot target papers")
    s.meet("nor")
    s.use_action("nor_reason")
    check(s.can_use(s.find_action("marta_guard")), "known purpose unlocks safeguard")
    s.use_action("marta_guard")
    s.use_action("desk_search")
    check(int(s.world["period"]) == 1, "desk search costs period")
    check(str(s.world["nor_status"]) == "blocked", "marta prevents copying")
    check(not s.can_use(s.find_action("desk_search")), "search performed only once")
    check(not s.can_use(s.find_action("marta_guard")), "cannot block departed visitor")
    var u := HouseState.new()
    u.meet("nor")
    u.use_action("nor_allow")
    u.use_action("nor_supervise")
    check(str(u.world["nor_copy_mode"]) == "supervised", "copy method is supervised")
    u.meet("marta")
    check(not u.can_use(u.find_action("marta_after_met")), "no 'while I was absent' after supervision")
    check(bool(u.knowledge.get("saw_copy", false)), "direct observation learned")
    var z := HouseState.new()
    z.use_action("desk_search")
    check(str(z.world["nor_copy_mode"]) == "unattended", "unattended copy distinct")
    check(not z.has_knowledge("nor_identity"), "world identity not automatically known")
    z.meet("marta")
    var ans: Dictionary = z.use_action("marta_after_stranger")
    check(str(ans.get("response", "")).contains("Юстен Нор"), "witness names Nora in player-visible speech")
    check(z.has_knowledge("nor_identity"), "witness conveys identity")
    check(not z.can_use(z.find_action("nor_formal")), "cannot take action against departed Nor")
    # After a time skip, the title shows the new period, but narration must
    # describe the period which the player just spent.
    check(HouseState.elapsed_period_caption(0).contains("остаток утра"), "morning skip narration")
    check(HouseState.elapsed_period_caption(1).contains("остаток дня"), "day skip narration")
    check(HouseState.elapsed_period_caption(2).contains("остаток вечера"), "evening skip narration")
    check(HouseState.elapsed_period_caption(3).contains("остаток ночи"), "night skip narration")
    var clock := HouseState.new()
    clock.advance_period("wait")
    check(clock.period_label().contains("День 2 · День"), "morning advances to day")
    var previous_period: int = int(clock.world["period"])
    clock.advance_period("wait")
    check(clock.period_label().contains("День 2 · Вечер"), "day advances to evening")
    check(HouseState.elapsed_period_caption(previous_period).contains("остаток дня"), "evening header uses elapsed day")
    if failed.is_empty():
        print("HOUSE TESTS PASSED: ", passed)
        quit(0)
    else:
        print("HOUSE TESTS FAILED: ", failed.size(), " of ", passed + failed.size(), " | ", ", ".join(PackedStringArray(failed)))
        quit(1)
