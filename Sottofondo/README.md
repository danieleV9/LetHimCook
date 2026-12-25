# 🎧 Sottofondo

App iOS per ascoltare la propria musica di **Spotify**: playlist, brani che ti piacciono, ricerca e controlli di riproduzione.

L'audio esce sempre dall'app ufficiale di Spotify (iPhone, computer o cassa): Sottofondo la comanda tramite la [Web API](https://developer.spotify.com/documentation/web-api), come un telecomando. Se Spotify non è attivo, l'app propone di aprirlo e fa ripartire il brano al tuo ritorno.

## Requisiti

- iOS 26 e Xcode 26
- Spotify **Premium** e l'app Spotify installata su un dispositivo

## Configurazione

1. Apri la [dashboard di Spotify](https://developer.spotify.com/dashboard) e crea un'app, scegliendo **Web API**.
2. Come *Redirect URI* inserisci esattamente `sottofondo://callback`.
3. Copia il **Client ID** in [`SpotifyConfig.swift`](Sottofondo/Data/Spotify/SpotifyConfig.swift). Il *Client Secret* non serve e non va mai inserito nel codice.
4. Apri `Sottofondo.xcodeproj`, scegli il tuo iPhone e premi `⌘R`.

Se usi un account Spotify diverso da quello con cui hai creato l'app, aggiungilo in *User Management* nella dashboard.

## Struttura

```
Sottofondo/
├── App/            # Avvio e composizione delle dipendenze
├── Domain/         # Modelli e protocolli, senza riferimenti a Spotify
├── Data/           # Rete, Keychain e implementazione Spotify
├── Presentation/   # View model e schermate SwiftUI
└── Resources/      # Asset e traduzioni (it/en)
```

Per usare un altro servizio basta implementare `MusicSession`, `MusicLibrary` e `MusicPlayer`, e sostituirli in `AppModel`.
