"""Assemble the B8 review sheets from Godot captures and exported scene measurements."""

import argparse
import json
from pathlib import Path
import shutil

from PIL import Image, ImageDraw, ImageFont


PAPER = "#ece8da"
INK = "#272b2b"
QUIET = "#5e5d54"
WALL = "#594d40"
RULE = "#9f9584"
WINDOW = "#5c8693"
RUG = "#c8aba1"
ROUTES = {
    "loop": ("Обход стола", "#377d79"),
    "drawer": ("Стол и ящик", "#9b5941"),
    "ledger": ("Архив", "#51698a"),
    "marta": ("Подход к Марте", "#80652e"),
    "door": ("Дверь", "#5b5a54"),
}


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    windows = "seguisb.ttf" if bold else "segoeui.ttf"
    linux = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    for path in (Path("C:/Windows/Fonts") / windows, Path("/usr/share/fonts/truetype/dejavu") / linux):
        if path.is_file():
            return ImageFont.truetype(str(path), size)
    return ImageFont.truetype(linux, size)


def meters(value: float) -> str:
    return f"{value:.2f}".replace(".", ",") + " м"


class RoomSheet:
    def __init__(self, data: dict, routes: bool) -> None:
        self.data = data
        self.routes = routes
        self.image = Image.new("RGB", (1536, 1024), PAPER)
        self.draw = ImageDraw.Draw(self.image)
        self.origin = (160, 211)
        self.scale = 96
        self.left, self.north, self.width, self.length = data["room"]

    def xy(self, point: list | tuple) -> tuple[float, float]:
        x, z = point
        return self.origin[0] + self.scale * (x - self.left), self.origin[1] + self.scale * (z - self.north)

    def box(self, bounds: list | tuple) -> tuple[float, float, float, float]:
        x, z, width, depth = bounds
        x0, y0 = self.xy((x, z))
        x1, y1 = self.xy((x + width, z + depth))
        return x0, y0, x1, y1

    def text(self, position: tuple, value: str, size: int, *, color=INK, bold=False, anchor="la") -> None:
        self.draw.text(position, value, font=font(size, bold), fill=color, anchor=anchor)

    def mark(self, point: list, pigment: str, radius=6) -> None:
        x, y = self.xy(point)
        self.draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=pigment, outline=PAPER, width=2)

    def draw_shell(self) -> None:
        rect = self.box(self.data["room"])
        self.draw.rectangle(rect, fill="#ddd6c5", outline=WALL, width=10)
        self.draw.rectangle(self.box(self.data["rug"]), fill=RUG, outline="#a5897e", width=2)
        window, opening = self.data["window"]
        p = self.xy((window - opening / 2, self.north))
        q = self.xy((window + opening / 2, self.north))
        self.draw.line([p, q], fill=WINDOW, width=10)
        self.text(((p[0] + q[0]) / 2, p[1] - 17), f"Окно {meters(opening)}", 17, color=WINDOW, bold=True, anchor="ms")

        door, opening = self.data["door"]
        east = self.left + self.width
        p = self.xy((east, door - opening / 2))
        q = self.xy((east, door + opening / 2))
        self.draw.line([p, q], fill=PAPER, width=21)
        self.draw.line([q, (q[0] + 47, q[1])], fill=WALL, width=6)
        self.text((p[0] - 12, (p[1] + q[1]) / 2 - 26), "Дверь", 18, bold=True, anchor="rm")

        x0, y0, x1, y1 = rect
        self.draw.line([(x0, y0 - 52), (x1, y0 - 52)], fill=RULE, width=2)
        self.draw.line([(x0, y0 - 61), (x0, y0 - 43)], fill=RULE, width=2)
        self.draw.line([(x1, y0 - 61), (x1, y0 - 43)], fill=RULE, width=2)
        self.text(((x0 + x1) / 2, y0 - 66), meters(self.width), 19, bold=True, anchor="ms")
        self.draw.line([(x0 - 44, y0), (x0 - 44, y1)], fill=RULE, width=2)
        self.draw.line([(x0 - 52, y0), (x0 - 36, y0)], fill=RULE, width=2)
        self.draw.line([(x0 - 52, y1), (x0 - 36, y1)], fill=RULE, width=2)
        self.text((x0 - 53, (y0 + y1) / 2), meters(self.length), 18, bold=True, anchor="rm")

    def draw_furniture(self) -> None:
        labels = ("Стол", "", "Архив", "Кресло", "Скамья", "")
        paints = ("#b7a187", "#d2b39f", "#a8aa95", "#baa895", "#c6b69c", "#d3bc96")
        for bounds, label, paint in zip(self.data["obstacles"], labels, paints, strict=True):
            x0, y0, x1, y1 = self.box(bounds)
            self.draw.rectangle((x0, y0, x1, y1), fill=paint, outline=WALL, width=2)
            if label:
                self.text(((x0 + x1) / 2, (y0 + y1) / 2), label, 17, bold=True, anchor="mm")
        self.mark(self.data["marta"], "#70543b", 10)
        marta_x, marta_y = self.xy(self.data["marta"])
        self.text((marta_x, marta_y - 24), "Марта", 16, bold=True, anchor="mm")
        self.mark(self.data["entry"], WINDOW, 10)
        entry_x, entry_y = self.xy(self.data["entry"])
        self.text((entry_x - 12, entry_y + 13), "Вход игрока", 18, bold=True, anchor="ra")

    def draw_routes(self) -> None:
        for route_id, (_, color) in ROUTES.items():
            points = [self.xy(point) for point in self.data["routes"][route_id]]
            if len(points) > 1:
                self.draw.line(points, fill=PAPER, width=9, joint="curve")
                self.draw.line(points, fill=color, width=5, joint="curve")
        for spot in self.data["targets"].values():
            self.mark(spot, "#70472b")

    def legend(self) -> None:
        x = 1077
        self.draw.line([(1044, 214), (1044, 903)], fill=RULE, width=1)
        self.text((x, 229), "Север  ↑", 22, bold=True)
        self.text((x, 282), f"Высота комнаты  {meters(self.data['height'])}", 21)
        self.text((x, 320), f"Площадь пола  {self.width * self.length:.2f} м²".replace(".", ","), 21)
        self.text((x, 381), "Читаемость пространства", 22, bold=True)
        self.text((x, 428), "Окно · рабочий свет", 20)
        self.text((x, 466), "Стол · главный объект", 20)
        self.text((x, 504), "Архив · нарушенный порядок", 20)
        if self.routes:
            self.text((x, 578), "Фактические пути A*", 22, bold=True)
            for index, (label, color) in enumerate(ROUTES.values()):
                y = 630 + index * 42
                self.draw.line([(x, y + 11), (x + 36, y + 11)], fill=color, width=5)
                self.text((x + 49, y), label, 20)
            self.text((x, 855), "Точки взаимодействия отмечены", 17, color=QUIET)
            self.text((x, 880), "тёмно-охристыми кругами.", 17, color=QUIET)
        else:
            self.text((x, 577), "Габариты в метрах", 22, bold=True)
            self.text((x, 627), "Стол  2,36 × 1,26", 20)
            self.text((x, 665), "Архив  3,26 × 0,66", 20)
            self.text((x, 703), "Проём  1,40 × 2,55", 20)
            self.text((x, 741), "Северное окно  2,20 × 2,50", 20)
        x0, y0 = self.xy((self.left, self.north + self.length))
        y = y0 + 29
        self.draw.line([(x0, y), (x0 + self.scale, y)], fill=INK, width=3)
        self.draw.line([(x0, y - 6), (x0, y + 6)], fill=INK, width=3)
        self.draw.line([(x0 + self.scale, y - 6), (x0 + self.scale, y + 6)], fill=INK, width=3)
        self.text((x0 + self.scale + 11, y), "1 м", 17, anchor="lm")
        self.text((x0, 970), "Геометрия и контуры коллизий из сцены Godot · B8-A", 18, color=QUIET)

    def render(self) -> Image.Image:
        title = "Маршруты и препятствия" if self.routes else "План кабинета Эдрика"
        self.text((55, 46), title, 44, bold=True)
        self.draw_shell()
        self.draw_furniture()
        if self.routes:
            self.draw_routes()
        self.legend()
        return self.image


def light_comparison(captures: Path, output: Path) -> None:
    image = Image.new("RGB", (1536, 586), "#20272b")
    draw = ImageDraw.Draw(image)
    draw.text((30, 22), "Свет в кабинете", font=font(33, bold=True), fill="#e5dccd")
    for index, (name, label, description) in enumerate([
        ("lighting_a", "А   ·   Окно", "Холодный направленный свет и тёплое пятно на столе"),
        ("lighting_b", "Б   ·   Лампа", "Локальный тёплый свет в окружении мягких теней"),
    ]):
        x = 30 + index * 750
        with Image.open(captures / f"{name}.png") as original:
            frame = original.convert("RGB").resize((726, 408), Image.Resampling.LANCZOS)
            image.paste(frame, (x, 88))
        draw.text((x, 510), label, font=font(22, bold=True), fill="#e5dccd")
        draw.text((x, 545), description, font=font(18), fill="#beb5a5")
    image.save(output / "05_lighting_ab.png")


def main() -> None:
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("captures", type=Path)
    cli.add_argument("wide", type=Path)
    cli.add_argument("output", type=Path)
    args = cli.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    data = json.loads((args.captures / "plan.json").read_text(encoding="utf-8"))
    RoomSheet(data, routes=False).render().save(args.output / "01_plan.png")
    RoomSheet(data, routes=True).render().save(args.output / "08_routes.png")
    for name in ("02_overview", "03_exploration_marta", "04_dialogue_1366x768", "06_desk_drawer", "07_archive"):
        shutil.copyfile(args.captures / f"{name}.png", args.output / f"{name}.png")
    wide_name = "04b_dialogue_1920x1080.png"
    shutil.copyfile(args.wide / wide_name, args.output / wide_name)
    light_comparison(args.captures, args.output)


if __name__ == "__main__":
    main()
