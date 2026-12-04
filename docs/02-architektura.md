# 2. Architektura techniczna

## Model klient–serwer Roblox

```mermaid
flowchart TD
    subgraph Client["Klient Roblox"]
      UI["Interfejs i narzędzia gracza"]
      Local["LocalScript / obsługa wejścia"]
    end
    subgraph Shared["ReplicatedStorage"]
      A["CYFR.Action (RemoteEvent)"]
      FX["CYFR.CastFX / CYFR.FishingEvent"]
      F["FishingEvent (osobny prototyp)"]
    end
    subgraph Server["Serwer Roblox"]
      Main["CYFRServer.legacy.luau"]
      Aux["EventController / BaseSigns / Premium / Leaderboards"]
      Proto["src/server/init.server.luau (prototyp)"]
    end
    DB[("DataStoreService / CYFR_v1")]
    World["Workspace.CYFRWorld / Bases / Lake"]
    UI --> Local
    Local <--> A
    A <--> Main
    Main <--> DB
    Main --> World
    Aux --> World
    Proto <--> F
    FX --- Main
```

**Granica zaufania:** klient wysyła żądania przez `RemoteEvent`; to serwer musi sprawdzać zasoby, dystans, cooldown i uprawnienia przed zmianą ekonomii gry. W głównym skrypcie widać walidacje akcji `fish`, `craft`, `sell`, `upgrade` i `readyCast`.

Diagram łączy logiczne elementy zidentyfikowane w repozytorium; nie potwierdza, że wszystkie wymagane instancje `ReplicatedStorage.CYFR` i `Workspace.CYFRWorld` są dostarczane przez obecne pliki projektu Rojo.

## Mapowanie Rojo (deklarowane)

```mermaid
flowchart LR
    S["src/shared"] --> RS["ReplicatedStorage.Shared"]
    C["src/client"] --> SP["StarterPlayer.StarterPlayerScripts.Client"]
    V["src/server"] --> SS["ServerScriptService.Server"]
    J["default.project.json"] --> S
    J --> C
    J --> V
```

To mapowanie wynika z `default.project.json`, ale aktualna wersja pliku na `main` zawiera konflikt Git i wymaga naprawy przed użyciem.

## Komponenty w repozytorium

| Plik | Odpowiedzialność widoczna w kodzie |
| --- | --- |
| `ServerScriptService/CYFRServer.legacy.luau` | Ekonomia, rzuty magnesem, crafting, dochód, dane gracza |
| `ServerScriptService/CYFREventController.legacy.luau` | Wydarzenia, modyfikatory i efekty |
| `ServerScriptService/CYFRRebirthLeaderboard.legacy.luau` | Globalne rankingi i OrderedDataStore |
| `ServerScriptService/CYFRPotionEffects.luau` | Moduł efektów potionów (nie jest samodzielnym `.server.luau`) |
| `ServerScriptService/CYFRPremium.legacy.luau` | Weryfikacja gamepassów |
| `ServerScriptService/CYFRBaseSigns.legacy.luau` | Tabliczki właścicieli baz |
| `src/client/init.client.luau`, `src/server/init.server.luau` | Niezależny prosty prototyp łowienia ryb |

**Niepewność:** nie przeanalizowano całego miejsca `.rbxlx` ani zewnętrznych skryptów klienckich; powiązania tych modułów z finalną sceną wymagają testów.
