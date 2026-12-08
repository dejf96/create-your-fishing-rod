# Create Your Fishing Rod — dokumentacja techniczna i projektowa

> **Stan opracowania: 30 listopada 2026 r.** Dokumentacja została opracowana na podstawie `README.md`, `default.project.json` oraz skryptów dostępnych w gałęzi `main`. Rozróżniamy **funkcje opisane w założeniach**, **funkcje występujące w kodzie** i **elementy wymagające weryfikacji w Roblox Studio**. Nie jest to potwierdzenie działania kompletnej gry.

## Spis treści

1. [Założenia i pętla rozgrywki](01-zalozenia.md)
2. [Architektura techniczna](02-architektura.md)
3. [Procesy i przypadki użycia](03-procesy.md)
4. [Model danych i zapis postępu](04-dane.md)
5. [Uruchomienie i testowanie](05-uruchomienie.md)
6. [Indeks diagramów](../diagramy/README.md)

## O projekcie

**Create Your Fishing Rod** to gra typu simulator/tycoon na Roblox. Docelowa pętla to wyławianie materiałów magnesem, sprzedaż i ulepszanie, wytwarzanie wędek, ustawianie ich na stojakach oraz zarabianie pasywnego dochodu. W opisie projektu wymieniono również lokacje, rzadkości przedmiotów i możliwe przyszłe rozwinięcia.

**Istotna różnica:** kod zawiera także prosty, niezależny prototyp łowienia ryb przez `FishingEvent` w `src/server/init.server.luau`; nie należy mylić go z rozbudowanym systemem wyławiania materiałów przez `CYFR.Action` w `ServerScriptService/CYFRServer.legacy.luau`.

## Status i ryzyka

- **W kodzie:** materiały, poziomy rzadkości, magnesy, receptury wędek, stojaki, wpływy pasywne, bazy, potiony, rebirth/rankingi, wydarzenia, nagrody dzienne i zadania (zakres potwierdzony wyłącznie przez odczyt źródeł).
- **Plan/opis:** odkrywanie kolejnych lokacji, skrzynie, warianty Golden/Diamond/Rainbow, Pets i handel — realizacja wymaga osobnego sprawdzenia.
- **Blokery:** na `main` pliki `default.project.json`, `src/client/init.client.luau` i `src/server/init.server.luau` mają znaczniki konfliktu scalania (`<<<<<<<`, `=======`, `>>>>>>>`). To uniemożliwia normalne użycie konfiguracji Rojo i skryptów. Ta gałąź dokumentacyjna **nie zmienia kodu gry**.
- W repozytorium widoczne są równoległe kopie skryptów w `src/server` oraz `ServerScriptService/Server`. Nie należy zakładać, że wszystkie są uruchamiane jednocześnie.
- Istniejąca dokumentacja PDF w `dokumentacja/` została **zachowana bez zmian**; jej zawartości nie udało się odczytać przez dostępny interfejs. Niniejszy zestaw jest nowym, edytowalnym uzupełnieniem, a nie zweryfikowaną redakcją tego PDF.

## Źródła

- [README projektu](../README.md)
- [Opis projektu](../opis%20projektu)
- [Konfiguracja Rojo](../default.project.json)
- [Kod główny CYFR](../ServerScriptService/CYFRServer.legacy.luau)
- [Kod prototypu klienta](../src/client/init.client.luau)
- [Kod prototypu serwera](../src/server/init.server.luau)
