# 4. Model danych i trwałość

## Logiczny model stanu gracza (nie SQL)

```mermaid
erDiagram
    PLAYER ||--|| PLAYER_DATA : posiada
    PLAYER_DATA ||--o{ MATERIAL_STACK : przechowuje
    PLAYER_DATA ||--o{ CRAFTED_ROD : posiada
    PLAYER_DATA ||--o{ MAGNET_UNLOCK : odblokowuje
    PLAYER_DATA ||--o{ QUEST_PROGRESS : realizuje
    PLAYER_DATA ||--o{ POTION_STATE : aktywuje
    PLAYER_DATA {
      number cash
      number baseLevel
      string equippedMagnet
      number dailyDay
      number dailyLast
    }
    MATERIAL_STACK {
      string itemName
      number count
    }
    CRAFTED_ROD {
      number recipeId
    }
    MAGNET_UNLOCK {
      string tier
      boolean owned
    }
    QUEST_PROGRESS {
      number questId
      number progress
      boolean claimed
    }
    POTION_STATE {
      string potionName
      number quantity
      number untilTimestamp
    }
```

**Ważne:** jest to diagram **konceptualny** na podstawie tablic Luau, nie relacyjna baza danych. Faktyczny zapis korzysta z Roblox `DataStoreService` pod kluczem `p<UserId>` i nazwą magazynu `CYFR_v1`.

## Przepływ zapisu i odczytu

```mermaid
sequenceDiagram
    participant P as Players
    participant S as CYFRServer
    participant D as DataStoreService
    P->>S: PlayerAdded
    S->>D: GetAsync("p" + UserId)
    D-->>S: Odczytane dane / błąd
    S->>S: Zastosuj domyślne wartości i walidację
    S-->>P: Stan i leaderstats
    P->>S: PlayerRemoving
    S->>D: SetAsync("p" + UserId, payload)
    Note over S,D: Dodatkowo: BindToClose zapisuje graczy przy zamykaniu
```

## Pola zapisane w skrypcie

`cash`, `bag`, `up`, `rods`, `index`, `magnets`, `equippedMagnet`, `baseLevel`, `potions`, `potionUntil`, `questDate`, `questProgress`, `questClaimed`, `dailyDay`, `dailyLast`, `luckBoost`, `luckUntil`, `speedBoost`, `speedUntil`.

Osobne `OrderedDataStore` służą rankingom `Cash`, `Rebirths`, `Income` i `Materials` w module leaderboardów. Trwałość danych wymaga testów (uprawnienia API, błędy sieci, zapis przy wyjściu).
