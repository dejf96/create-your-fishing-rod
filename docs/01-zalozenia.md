# 1. Założenia i główna pętla gry

## Cel

Gracz rozwija swój warsztat: zdobywa materiały z wody, przetwarza je w wędki, umieszcza wędki w bazie i zwiększa dochód. W `README.md` opisano to jako główną cechę gry, odróżniając ją od zwykłego kupowania gotowych wędek.

## Diagram pętli rozgrywki

```mermaid
flowchart LR
    A["Magnes i wyławianie"] --> B["Materiały w plecaku"]
    B --> C{"Co zrobić?"}
    C -->|Sprzedaż| D["Gotówka"]
    C -->|Crafting| E["Nowa wędka"]
    D --> F["Ulepszenia magnesu i bazy"]
    F --> A
    E --> G["Stojak w bazie"]
    G --> H["Dochód pasywny"]
    H --> F
```

## Zakres

| Element | Źródło | Status dokumentacyjny |
| --- | --- | --- |
| Magnesy, rzadkości, materiały | `CYFRServer.legacy.luau` | Obecne w kodzie |
| Sprzedaż przedmiotów, ulepszanie | `CYFRServer.legacy.luau` | Obsługa akcji w kodzie |
| Receptury i stojaki generujące dochód | `CYFRServer.legacy.luau` | Obecne w kodzie |
| Zapis stanu gracza | `DataStoreService` w skrypcie głównym | Obecny w kodzie |
| Eventy czasowe | `CYFREventController.legacy.luau` | Obecne w kodzie |
| Pets, handel | `README.md` | Kierunki przyszłej rozbudowy |

## Przykładowe receptury

W kodzie pojawiają się m.in. `Scrap Rod` (3 Scrap, 2 Bolt, dochód 2) oraz `Mechanical Rod` (4 Bolt, 2 Gear, dochód 8). W skrypcie występują również kolejne wędki generowane na podstawie poziomów rzadkości. Są to wartości ze źródeł, nie wyniki testu gry.

## Diagram przypadków użycia

```mermaid
flowchart TD
    P(["Gracz"])
    U1["Wyławianie materiałów"]
    U2["Sprzedaż materiałów"]
    U3["Zakup ulepszeń"]
    U4["Tworzenie wędki"]
    U5["Ustawianie wędki na stojaku"]
    U6["Odbiór dochodu pasywnego"]
    U7["Codzienne nagrody i zadania"]
    U8["Odrodzenie / rankingi"]
    P --- U1
    P --- U2
    P --- U3
    P --- U4
    P --- U5
    P --- U6
    P --- U7
    P --- U8
```

**Uwaga:** schemat przedstawia możliwości zidentyfikowane w kodzie i planie; nie stanowi formalnej weryfikacji wszystkich interfejsów użytkownika.
