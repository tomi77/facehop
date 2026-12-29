# Rzut

Prototyp gry logicznej w Godot 4.8. Plansza jest trójwymiarowa, ale widać tylko jej
rzut na XY, XZ albo YZ. Liczy się to, co widać: wchodząc na pole, postać przejmuje
jego głębokość. Dojdź do zielonego pola, zmieniając widok jak najmniej razy.

Uruchomienie: `godot --path .`

Sterowanie: strzałki/WASD ruch, 1/2/3 widok, Z cofnij, R restart, Enter następny poziom.

Po prawej widać wszystkie trzy rzuty. Kropki to pola, na które dojdziesz bez zmiany
widoku, więc pokazują, gdzie możesz wyjść w innym rzucie. Czerwona ramka oznacza, że
postać jest tam zasłonięta i teraz nie da się przełączyć.

Poziomy (raport trudności, a potem wygenerowanie na nowo poziomu 5 z seedem 1234,
co nadpisuje jego plik):

    godot --headless --path . -s res://tools/generate_levels.gd
    godot --headless --path . -s res://tools/generate_levels.gd -- 5 1234

Po zmianie poziomu sprawdź `EXPECTED` w `tests/test_levels.gd`.

Testy:

    godot --headless --path . --import
    godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -gexit

Zasady i format poziomów: `docs/superpowers/plans/2026-12-29-rzut-prototyp.md`.
