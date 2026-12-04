#!/usr/bin/env python3
"""Пишет resources/customer_types/<id>.tres — характер каждого гостя:
имя, способность, терпение, чаевые, любимый напиток, рост и портреты.

Тела гостей — 3D-модели (scripts/gameplay/character_model.gd, по id), поэтому
здесь только портреты для окна заказа: assets/art/characters/portraits/<id>_*.png
(их снимает tools/portraits/render_portraits.gd).
Прежние нарисованные кадры лежат в docs/art_source/painted_frames/ и игрой не используются.
Запуск из папки проекта:  py tools/sprites/make_customer_types.py
"""
import os

TYPES = {
    "student": dict(name="Студент", ability="sweet", ability_name="СЛАДКОЕЖКА",
                    patience=1.0, tip=1.1, fav="latte", fav_chance=0.45, pastry=0.55, size=0.95),
    "freelancer": dict(name="Фрилансер", ability="blogger", ability_name="БЛОГЕР",
                       patience=1.1, tip=1.3, fav="cappuccino", fav_chance=0.5, pastry=0.3, size=0.9),
    "tourist": dict(name="Турист", ability="courier", ability_name="ЩЕДРЫЙ",
                    patience=0.9, tip=1.5, fav="americano", fav_chance=0.4, pastry=0.35, size=1.0),
    "intellectual": dict(name="Интеллектуал", ability="critic", ability_name="КРИТИК",
                         patience=0.8, tip=2.0, fav="espresso", fav_chance=0.5, pastry=0.15, size=0.98),
}


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    proj = os.path.abspath(os.path.join(here, "..", ".."))
    faces = "res://assets/art/characters/portraits/"
    for cid, t in TYPES.items():
        ext = [
            '[ext_resource type="Script" path="res://scripts/resources/customer_type.gd" id="s"]',
            f'[ext_resource type="Texture2D" path="{faces}{cid}_neutral.png" id="face_n"]',
            f'[ext_resource type="Texture2D" path="{faces}{cid}_happy.png" id="face_h"]',
            f'[ext_resource type="Texture2D" path="{faces}{cid}_angry.png" id="face_a"]',
        ]
        props = [
            'script = ExtResource("s")',
            f'id = "{cid}"',
            f'display_name = "{t["name"]}"',
            f'patience_mult = {t["patience"]}',
            f'tip_mult = {t["tip"]}',
            f'favorite_recipe = "{t["fav"]}"',
            f'favorite_chance = {t["fav_chance"]}',
            f'pastry_chance = {t["pastry"]}',
            f'ability = "{t["ability"]}"',
            f'ability_name = "{t["ability_name"]}"',
            'face_neutral = ExtResource("face_n")',
            'face_happy = ExtResource("face_h")',
            'face_angry = ExtResource("face_a")',
            f'size_scale = {t["size"]}',
        ]
        text = (f'[gd_resource type="Resource" script_class="CustomerType" load_steps={len(ext) + 1} format=3]\n\n'
                + "\n".join(ext) + "\n\n[resource]\n" + "\n".join(props) + "\n")
        path = os.path.join(proj, "resources", "customer_types", f"{cid}.tres")
        with open(path, "w", encoding="utf-8", newline="\n") as fh_:
            fh_.write(text)
        print("written", path)


if __name__ == "__main__":
    main()
