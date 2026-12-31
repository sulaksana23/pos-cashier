# POS Cashier

English | [Bahasa Indonesia](README.id.md)

[![CI](https://github.com/sulaksana23/pos-cashier/actions/workflows/ci.yml/badge.svg)](https://github.com/sulaksana23/pos-cashier/actions/workflows/ci.yml) [![License](https://img.shields.io/badge/License-MIT-16a34a)](LICENSE) ![Flutter](https://img.shields.io/badge/Flutter-Android-02569b?logo=flutter&logoColor=white)

An Android cashier app for the [POS server](https://github.com/sulaksana23/pos). It keeps selling when the connection drops, then sends the sales once the server is back. The interface is in Indonesian.

![Four screens: picking items, choosing options, taking payment, and a receipt saved while offline](docs/screens.png)

Screenshots use sample data.

## Features

- **Sell from a phone:** product grid or list, search, barcode entry, options, notes and discounts
- **Payments:** cash with change worked out, QRIS, bank transfer and card
- **Offline sales:** saved on the phone and sent automatically, with each sale recorded only once
- **Shifts:** open and close the cash drawer from the phone
- **Receipts:** share a receipt after each sale

## Quick start

You need Flutter and a running [POS server](https://github.com/sulaksana23/pos#quick-start) that includes the phone API.

```shell
git clone https://github.com/sulaksana23/pos-cashier.git
cd pos-cashier
flutter pub get
flutter run
```

On the sign-in screen, enter the server address (such as `192.168.1.10:8003`) and a cashier's email and password. The phone and server must be on the same Wi-Fi unless the server has an `https://` address.

## How offline sales work

1. Every sale is saved in SQLite on the phone with a random `client_id`, then sent to the server.
2. If the server doesn't answer, the sale waits in a queue and its receipt gets a temporary `OFF-` number.
3. The queue is retried every 30 seconds while the app is open. The `client_id` lets the server record each sale only once.
4. A sale the server rejects stays in the unsent list with the reason, to retry or delete.

The server accepts offline sale dates up to 7 days back. Older sales are recorded as 7 days ago.

## Tests and builds

```shell
flutter analyze
flutter test
flutter build apk --release --split-per-abi --target-platform android-arm64
```

Release builds are still signed with the debug key. [Create your own key](https://docs.flutter.dev/deployment/android#sign-the-app) before sharing an APK or publishing to the Play Store, and keep it out of the repository.

## Project structure

| Path | What it holds |
| --- | --- |
| `lib/app_state.dart` | Basket, queue and syncing |
| `lib/data/` | Server API, local storage and data types |
| `lib/logic/` | Totals, money and receipts |
| `lib/screens/`, `lib/widgets/` | Interface |
| `test/` | Tests that run without a server |
| `test_server/` | Tests against a real server with a throwaway database |

## License

[MIT](LICENSE), © 2026 Bali Tech Solution.
