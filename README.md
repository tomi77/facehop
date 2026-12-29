# Facehop

Prototyp gry logicznej w Godot 4.8. Plansza to sześcian z klocków, ale widać tylko płaski
rzut jednej z jego sześciu ścian. Dojdź do zielonego pola z pierścieniem, obracając sześcian jak najmniej razy.

Uruchomienie: `godot --path .`

## Zasady

- Liczy się to, co widać: w każdej kolumnie rzutu decyduje klocek najbliższy kamerze.
  Na gładkie pole można wejść, a postać przejmuje wtedy jego głębokość. Klocek
  z krzyżykiem i puste miejsce blokują.
- Sześcian obraca się o 90° na jedną z czterech sąsiednich ścian. Nie można obrócić,
  jeśli po obrocie coś zasłaniałoby postać.
- Dalsze klocki bledną jak we mgle, a kulka maleje.
- Ciemna krawędź planszy oznacza, że w tę stronę nie można teraz obrócić.
- Przeciąganie przechyla kostkę, żeby zajrzeć na boki. Obrót liczy się dopiero po puszczeniu,
  gdy bliżej kamery jest już nowa ściana. Wcześniej kostka wraca za darmo.

## Sterowanie

| | Dotyk lub mysz |
|---|---|
| Ruch | dotknięcie sąsiedniego pola |
| Obrót | przeciągnięcie o ponad połowę planszy |
| Zajrzenie na bok | krótsze przeciągnięcie |
| Cofnij / restart | przyciski |

Po dojściu do celu następny poziom wczytuje się sam. Gra pamięta postęp, a strzałki `<` `>`
przy nazwie poziomu przenoszą między odblokowanymi poziomami.

Głośnik wycisza dźwięki. Ton lądowania jest wyższy, gdy kulka jest bliżej kamery.

Przycisk „Wyniki” udostępnia podsumowanie dla testerów: obroty, podglądy, cofnięcia, restarty
i czas pierwszej wygranej na każdym poziomie. Gra sama niczego nie wysyła.

## Poziomy

Pliki `levels/NN.txt`: nagłówek `name` i `size`, potem `size` warstw poprzedzonych `---`,
od `z=0` (tył) do przodu. Pierwszy wiersz warstwy to góra. Znaki: `.` pusto, `o` pole,
`#` ściana, `A` start, `B` cel. Start musi być widoczny od przodu.

Raport trudności, a potem wygenerowanie na nowo poziomu 5 z seedem 1234 (nadpisuje plik):

    godot --headless --path . -s res://tools/generate_levels.gd
    godot --headless --path . -s res://tools/generate_levels.gd -- 5 1234

Po zmianie poziomu sprawdź `EXPECTED` w `tests/test_levels.gd`.

## Testy

    godot --headless --path . --import
    godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests -gexit

## Wersja webowa

    mkdir -p build/web
    godot --headless --path . --export-release "Web" build/web/index.html

Przed wydaniem zmień `config/version` w `project.godot`, bo numer widać w oknie „O grze”.

Wypchnięcie tagu `v*` uruchamia testy, eksport i publikację na GitHub Pages
(`.github/workflows/pages.yml`). W ustawieniach repozytorium źródłem Pages musi być „GitHub Actions”.

Plan w `docs/superpowers/plans/` opisuje pierwszą wersję z trzema rzutami i jest już historyczny.

## Licencje

Gra jest zrobiona w [Godot Engine](https://godotengine.org), udostępnianym na
[licencji MIT](https://godotengine.org/license):

> Copyright (c) 2014-present Godot Engine contributors.
> Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Pełna treść licencji i lista składników Godota są w grze, w oknie „O grze”. Testy korzystają
z [GUT](https://github.com/bitwes/Gut), też na licencji MIT (`addons/gut/LICENSE.md`).
