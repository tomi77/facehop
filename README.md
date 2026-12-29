# Rzut

Prototyp gry logicznej w Godot 4.8. Plansza jest trójwymiarowa, ale widać tylko jej
rzut na XY, XZ albo YZ. Liczy się to, co widać: wchodząc na pole, postać przejmuje
jego głębokość. Dojdź do zielonego pola, zmieniając widok jak najmniej razy.

Uruchomienie: `godot --path .`

Sterowanie: strzałki/WASD ruch, 1/2/3 widok, Z cofnij, R restart, Enter następny poziom.

Testy:

    godot --headless --path . --import
    godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -gexit

Zasady i format poziomów: `docs/superpowers/plans/2026-12-29-rzut-prototyp.md`.
