# Как тестировать «Тринадцатый голос»

Последнее обновление: 09.12.2026. Этот документ предназначен для быстрых тестов без передачи ZIP-архивов в чате.

## Вариант A — просто поиграть, Godot не нужен

**Постоянная ссылка (GitHub Pages):**
https://imjusttryingguyes.github.io/ThirteenthVoice/

Ссылка будет действовать **после первого успешного деплоя**. Если появляется 404, см. раздел «Если Pages ещё не включён».

По умолчанию открывается свежая опубликованная версия из ветки `main`. Если браузер показывает старую версию, перезагрузи страницу; при необходимости открой её в приватной вкладке. Музыка в браузере может начать играть только после первого нажатия.

**Управление в текущем вертикальном срезе:** мышь — перемещение и взаимодействие, WASD/стрелки — ходьба, Esc — выйти из диалога. В верхнем ряду игрового экрана — «Дневник», «Провести время», «Перезапуск сцены», «Сохранить». Значимые действия требуют подтверждения затрат времени.

> Godot Web требует WebGL 2 и рассчитан прежде всего на проверку с компьютера. Верстка v0.7 ориентирована на 1366×768; на телефоне игровой интерфейс пока может быть слишком мелким. Не путать *факт Web-экспорта* с *готовой мобильной адаптацией*.

## Вариант B — скачать готовую Windows-сборку, Godot не нужен

**Самый простой способ:** [скачать последнюю Windows-сборку одним кликом](https://github.com/imjusttryingguyes/ThirteenthVoice/releases/download/playtest-latest/ThirteenthVoice-Windows-x64.zip). Это постоянная ссылка на обновляемый тестовый релиз, доступная **после первой успешной публикации**. Распакуй ZIP и запусти `ThirteenthVoice.exe`.

Если хочешь протестировать **конкретный коммит**, открой [Build Godot demos](https://github.com/imjusttryingguyes/ThirteenthVoice/actions/workflows/build-demos.yml) → нужный успешный запуск → **Artifacts → ThirteenthVoice-Windows-x64**.

Артефакты конкретных запусков хранятся 14 дней и обычно требуют входа в GitHub. Windows-сборка для тестов не подписана цифровой подписью, поэтому Windows может показать предупреждение SmartScreen.

## Вариант C — разработка и тестирование в редакторе

Один раз установи Git и [Godot 4.7.2](https://godotengine.org/download/windows/), затем выполни:

```powershell
git clone https://github.com/imjusttryingguyes/ThirteenthVoice.git
```

Выбери `project.godot` в Godot, открой **ту же папку** в VS Code с официальным расширением Codex. После наших обновлений:

```powershell
git pull
```

В редакторе нажми F5. Чтобы проверить через CLI, если `godot` доступен в PATH:

```powershell
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/headless.gd
```

Обновления GDD хранятся в `docs/GDD.md` (снимок) и [Google Docs](https://docs.google.com/document/d/1JkKfqSOXWnAXLJMF8YnkpDfNUbX_0w3iPdYWXp2NlnI/edit).

## Как отправить баг за минуту

**[Создать баг-репорт](https://github.com/imjusttryingguyes/ThirteenthVoice/issues/new?template=bug_report.yml)**

Главное — порядок действий. Например: «Перезапуск сцены → обыскал кабинет → не знакомился с Нором → поговорил с Мартой». Прикрепи скриншот, если нужно. Репозиторий и Issues публичные; не публикуй в них приватные данные.

Можно также просто прислать мне сообщение со скриншотом в чате — я сопоставлю его с исходниками и обновлю тесты.

## Автоматические проверки

- [Godot quality checks](https://github.com/imjusttryingguyes/ThirteenthVoice/actions/workflows/godot-ci.yml) — сюжетные тесты и импорт движка.
- [Build Godot demos](https://github.com/imjusttryingguyes/ThirteenthVoice/actions/workflows/build-demos.yml) — Web + Windows экспорты, артефакты, публикация Pages.
- Код, который не проходит сюжетные проверки, не должен публиковаться как заведомо работоспособное демо.

Если сборка **красная**, открой упавший шаг и смотри вкладку логов; не устанавливай старый ZIP поверх свежих исходников. У GitHub Actions могут быть временные сбои при скачивании официальных шаблонов экспорта; сначала отделить их от ошибок сюжета.

## Если Pages ещё не включён

Только **один раз** на GitHub:

1. Открой [Settings → Pages](https://github.com/imjusttryingguyes/ThirteenthVoice/settings/pages).
2. В **Build and deployment → Source** выбери **GitHub Actions** и сохрани выбор.
3. Открой [Actions → Build Godot demos](https://github.com/imjusttryingguyes/ThirteenthVoice/actions/workflows/build-demos.yml) → **Run workflow** на `main` (либо дождись следующего коммита с изменением игры).

Если видишь 404 после успешного деплоя, открой завершённый запуск и ссылку, которую вывел шаг Deploy; проверь, что в Pages выбран источник GitHub Actions. Публикация может стать видимой не сразу после запуска workflow.

## Что не обещает первая сборка

- Пока нет полноценной адаптации UI под телефон.
- Headless-проверки Godot подтверждают загрузку скриптов и логику, **но не художественное качество интерфейса**.
- Web и Windows могут отличаться поведением шрифтов, звука и ввода. Все отличия нужно тестировать отдельно.
