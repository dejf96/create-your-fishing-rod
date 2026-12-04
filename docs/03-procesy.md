# 3. Diagramy procesów i sekwencji

## Wyławianie materiałów — proces serwerowy CYFR

```mermaid
flowchart TD
    A(["Gracz zgłasza rzut"]) --> B{"Serwer ma dane gracza?"}
    B -->|Nie| Z(["Odrzuć"])
    B -->|Tak| C{"Kontrola miejsca i czasu rzutu"}
    C -->|Niepoprawne| Z
    C -->|Poprawne| D["Oblicz bonusy: ulepszenia, magnes, potiony, event"]
    D --> E["Wylosuj przedmiot według wag"]
    E --> F["Określ wyzwanie / postęp wyciągania"]
    F --> G{"Pomyślnie ukończone?"}
    G -->|Nie| Z
    G -->|Tak| H["Dodaj materiały i aktualizuj postęp"]
    H --> I["Wyślij aktualizację klientowi"]
```

Diagram upraszcza logikę `CYFRServer.legacy.luau`: obsługa `readyCast`, `fish`, ważenie przedmiotów i kończenie rzutu.

## Crafting i dochód pasywny

```mermaid
sequenceDiagram
    actor P as Gracz
    participant UI as Klient/UI
    participant R as CYFR.Action
    participant S as Serwer CYFR
    participant B as Baza i stojaki
    P->>UI: Wybiera recepturę
    UI->>R: craft(receptura)
    R->>S: OnServerEvent
    S->>S: Sprawdź recepturę, materiały, miejsce
    alt Weryfikacja pozytywna
      S->>S: Odejmij materiały, dodaj wędkę
      S->>B: Zaktualizuj stojaki
      S-->>UI: Odśwież stan gracza
      loop Co około 5 sekund
        S->>S: Suma income umieszczonych wędek
        S->>S: Dodaj gotówkę z bonusami
      end
    else Brak zasobów lub miejsca
      S-->>UI: Komunikat odmowy
    end
```

Pętla dochodu co ok. 5 s i akcja `craft` są widoczne w głównym skrypcie. Dokładny interfejs klienta nie został potwierdzony.

## Osobny prototyp FishingEvent — sekwencja

```mermaid
sequenceDiagram
    actor P as Gracz
    participant C as init.client.luau
    participant R as FishingEvent
    participant S as init.server.luau
    P->>C: Aktywuje Fishing Rod
    C->>R: FireServer()
    R->>S: OnServerEvent(gracz)
    S->>S: Sprawdź busy i wyposażoną wędkę
    alt Dozwolone
      S-->>C: START
      S->>S: Czekaj 3–6 s i losuj rybę
      S->>S: Fish +1; Coins += value
      S-->>C: CAUGHT(nazwa, wartość)
      C-->>P: Powiadomienie
    else Niedozwolone
      S-->>P: Brak połowu
    end
```

Ten drugi diagram dokumentuje odrębny skrypt prototypowy, a **nie** cały system magnesów.
