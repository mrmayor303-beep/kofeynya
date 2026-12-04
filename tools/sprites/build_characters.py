#!/usr/bin/env python3
"""Собирает игровые текстуры нарисованных персонажей из вырезанных кадров.

Кадры вырезает extract_frames.gd из листа docs/art_source/sprites_12.jpg
(по ряду на персонажа, 20 кадров в ряду) в tools/sprites/frames/<префикс>/.
Здесь — таблица «какой кадр за что отвечает»; скрипт пишет манифест для
compose_frames.gd, который увеличивает кадры и ставит их на холст.

Запуск из папки проекта:
    py tools/sprites/build_characters.py
    godot --headless --script tools/sprites/compose_frames.gd -- tools/sprites/manifest.txt
"""
import os

# Холст клиента: те же пропорции, что ждёт customer.gd (высота 420 «единиц»,
# ноги на 409-й, рост 1.0 = 393), но в 1,2 раза крупнее и шире — для рук в стороны.
K = 1.2
CW, CH = 378, round(420 * K)
FEET = 409 * K
FIG = 393 * K
SHARPEN = 0.45

# Порядок кадров в каждом ряду листа 12 одинаковый:
#   00, 01, 17, 18 — ожидание; 02–04 — думает / перебирает руками;
#   05–07 — руки скрещены (терпение кончается); 08 — злость;
#   09–11 — радость; 12–16 — шаг (лицом вправо); 19 — приветствие.
# Кадры с остатками фона или значками, налипшими на фигуру, не берём.
CHARACTERS = {
    "student": dict(src="stu", scale=0.95,
                    idle=[0, 1, 17, 18], wait=[2, 3, 4], angry=[5, 6, 7], rage=8,
                    happy=[11, 9], greet=19, walk=[12, 13, 14, 15, 16],
                    face=dict(neutral=0, happy=11, angry=7)),
    # «Творческая» (кудрявая в пальто) не взята: в листе её позы нарисованы по пояс
    "intellectual": dict(src="int", scale=0.98,
                         idle=[0, 1, 17, 19], wait=[2, 3, 4], angry=[5, 6], rage=8,
                         happy=[11, 9], greet=18, walk=[12, 13, 14, 15, 16],
                         face=dict(neutral=0, happy=11, angry=6)),
    "freelancer": dict(src="fre", scale=0.90,
                       idle=[0, 1, 17, 18], wait=[2, 3, 4], angry=[5, 6], rage=5,
                       happy=[10, 9], greet=19, walk=[12, 13, 14, 15, 16],
                       face=dict(neutral=0, happy=10, angry=5)),
    "tourist": dict(src="tou", scale=1.0,
                    idle=[0, 1, 17, 18], wait=[2, 3, 4], angry=[5, 6, 7], rage=7,
                    happy=[10, 9], greet=19, walk=[12, 13, 14, 15, 16],
                    face=dict(neutral=0, happy=10, angry=6)),
}
# Бариста — крупная фигура из верхнего ряда листа 12 (кадр 07 после вырезки)
BARISTA = dict(dir="line", prefix="ln", frame=7)


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    proj = os.path.abspath(os.path.join(here, "..", ".."))
    frames = os.path.join(here, "frames")
    out_dir = os.path.join(proj, "assets", "art", "characters", "painted")
    lines = []

    def fr(src, i):
        return os.path.join(frames, src, f"{src}_{i:02d}.png")

    def fig(out, src_path, scale, sharpen=SHARPEN):
        lines.append(f"{out}|{src_path}|{FIG * scale:.1f}|{CW}|{CH}|{FEET:.1f}|0|{sharpen}")

    for cid, c in CHARACTERS.items():
        d = os.path.join(out_dir, cid)
        for key in ("idle", "wait", "angry", "happy", "walk"):
            for n, i in enumerate(c[key]):
                fig(os.path.join(d, f"{key}_{n}.png"), fr(c["src"], i), c["scale"])
        fig(os.path.join(d, "rage.png"), fr(c["src"], c["rage"]), c["scale"])
        fig(os.path.join(d, "greet.png"), fr(c["src"], c["greet"]), c["scale"])
        for mood, i in c["face"].items():
            lines.append(f"{os.path.join(out_dir, 'faces', f'{cid}_{mood}.png')}|{fr(c['src'], i)}|face|96|0.36")

    # бариста: холст 300×420, ноги на 409-й, рост 393 — как ждёт barista.gd
    b = os.path.join(frames, BARISTA["dir"], f"{BARISTA['prefix']}_{BARISTA['frame']:02d}.png")
    lines.append(f"{os.path.join(out_dir, 'barista', 'barista.png')}|{b}|393|300|420|409|0|0.35")
    lines.append(f"{os.path.join(out_dir, 'barista', 'barista_face.png')}|{b}|face|128|0.3")

    manifest = os.path.join(here, "manifest.txt")
    with open(manifest, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    print(f"manifest: {len(lines)} lines -> {manifest}")


if __name__ == "__main__":
    main()
