# 5. Uruchomienie, testowanie i ograniczenia

## Wymagania

- Roblox Studio z wtyczką Rojo.
- Narzędzie Rojo z `aftman.toml` (`rojo-rbx/rojo@7.7.1`).
- Projekt w VS Code lub innym edytorze.
- Spójny, poprawny `default.project.json`.

## Proces lokalny

```mermaid
flowchart LR
    Git["Repozytorium Git"] --> VS["VS Code / pliki Luau"]
    VS --> Rojo["rojo serve"]
    Rojo --> Studio["Roblox Studio: Connect"]
    Studio --> Test["Play Test / Output"]
    Test --> Fix["Poprawki i commit"]
    Fix --> Git
```

1. Zsynchronizuj gałąź z repozytorium.
2. **Najpierw usuń konflikty Git** (`<<<<<<<`, `=======`, `>>>>>>>`) w JSON i Luau.
3. W katalogu projektu uruchom `rojo serve`.
4. Połącz wtyczkę Rojo w Roblox Studio z adresem/portem pokazanym w terminalu.
5. Sprawdź `Output` i uruchom test z więcej niż jednym graczem.
6. Zobacz, czy `ReplicatedStorage.CYFR`, `Workspace.CYFRWorld` oraz wymagane GUI i instancje faktycznie istnieją w miejscu Roblox Studio.

## Macierz minimalnych testów

| Test | Oczekiwanie |
| --- | --- |
| Start serwera Rojo | Poprawny odczyt `default.project.json` bez błędu parsera |
| Dołączenie gracza | Dane/leaderstats inicjalizują się bez wyjątku |
| Rzut magnesem | Serwer odrzuca nieprawidłowy dystans i cooldown |
| Sprzedaż | Stan ekwipunku zmniejsza się, gotówka rośnie |
| Crafting | Wymagane materiały i wolne miejsce w bazie |
| Stojaki | Pasywny przychód nie pojawia się bez wędek |
| Zapis i ponowne dołączenie | Postęp zostaje odtworzony |
| Równoległe prototypy | Nie powstają podwójne eventy ani duplikaty skryptów |
| Test multiplayer | Nie można modyfikować stanu innego gracza |
| Rankingi i eventy | Brak błędów odwołań do instancji i danych |

## Znane problemy do usunięcia osobnym PR

1. Pozostałe znaczniki merge conflict w `main`.
2. Potencjalne duplikaty i niespójne ścieżki `ServerScriptService/` versus `src/server/`.
3. Rozdzielenie prototypu `FishingEvent` od docelowego systemu `CYFR.Action`.
4. Weryfikacja, które elementy sceny i UI znajdują się w Roblox Studio, a nie w repozytorium.

Ta dokumentacja nie naprawia automatycznie powyższych problemów i nie deklaruje ich rozwiązania.
