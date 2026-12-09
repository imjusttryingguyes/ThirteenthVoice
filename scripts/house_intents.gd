class_name HouseIntents
extends RefCounted
## The one-intention-per-NPC-per-period model; no real-time ticking.
func resolve(g: HouseState, cause: String) -> Array[String]:
    var w: Dictionary = g.world
    var scenes: Array[String] = []
    var away: bool = cause == "ruta_go"
    var near_study: bool = cause == "desk_search"
    # RUTA chooses for herself, irrespective of player attention.
    if bool(w["ruta_present"]):
        w["ruta_present"] = false
        if cause == "ruta_go":
            w["ruta_accompanied"] = true
            g.knowledge["families_met"] = true
            scenes.append("Ты идёшь с Рутой по дождливым переулкам Нижнего города. Там ждут другие семьи. Проблема оказалась шире одного арестованного переплётчика.")
        elif bool(g.commitments["ruta_tomorrow"]):
            if not away:
                scenes.append("Из передней доносится женский голос: «Завтра утром у тюрьмы. Пожалуйста, не опаздывайте».")
        elif bool(w["ruta_delegate"]):
            if not away:
                scenes.append("Женщина у входа говорит Марте: «Я сама соберу письма остальных семей». Затем закрывается дверь.")
        elif not away:
            scenes.append("Из передней доносится усталый женский голос: «Не стану больше мешать». Щёлкает замок парадной двери.")
        g.traces.append({"actor":"ruta", "intent":"seek_help", "outcome":"accompanied" if cause == "ruta_go" else "left"})
    # NOR: a copy made under observation is different from one made alone.
    var status: String = str(w["nor_status"])
    if status in ["waiting", "contested", "admitted"]:
        if cause == "nor_formal":
            w["nor_status"] = "denied"
            w["formal_refused"] = true
            g.knowledge["nor_formal_refused"] = true
            scenes.append("Вы составляете официальный отказ. Нор получает экземпляр и убирает его в папку. «Я оспорю это решение», — обещает он. Ты знаешь, что он ушёл без доступа к реестру.")
            g.traces.append({"actor":"nor", "intent":"copy_registry", "outcome":"formal_refusal", "witness":"player"})
        elif bool(w["marta_guard"]) and not bool(w["nor_permission"]):
            w["nor_status"] = "blocked"
            if not away:
                scenes.append("Из передней доносится спор. «Это служебные бумаги, Марта». — «Хозяин велел никого не пускать». Нор раздражённо уходит, громко стукнув каблуками.")
                g.knowledge["heard_guard_argument"] = true
            g.traces.append({"actor":"nor", "intent":"copy_registry", "outcome":"blocked", "witness":"marta"})
        elif cause == "nor_supervise":
            w["nor_status"] = "copied"
            w["nor_copy_mode"] = "supervised"
            g.knowledge["saw_copy"] = true
            scenes.append("Нор раскладывает листы прямо перед тобой. Ты сверяешь каждую строку и видишь, что он переписывает имена и даты, а не забирает оригиналы.")
            scenes.append("Марта ненадолго заглядывает в дверь с подносом. Увидев, что ты наблюдаешь за копированием, она молча удаляется. Нор складывает свои листы: «Теперь вы знаете, что я унёс».")
            g.traces.append({"actor":"nor", "intent":"copy_registry", "outcome":"supervised", "witness":"player"})
        else:
            w["nor_status"] = "copied"
            w["nor_copy_mode"] = "unattended"
            if near_study:
                scenes.append("Из-за двери кабинета слышится Марта: «Вам ещё понадобятся бумаги?» Мужчина отвечает: «Нет, благодарю, всё необходимое получил». Шелест листов, затем шаги.")
                g.knowledge["heard_papers"] = true
            elif not away:
                scenes.append("Слышится короткое прощание Марты с гостем. Чем он занимался, ты не видел.")
            g.traces.append({"actor":"nor", "intent":"copy_registry", "outcome":"unattended", "witness":"marta"})
    return scenes
