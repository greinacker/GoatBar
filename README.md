# GoatBar

GoatBar is a tiny macOS menu bar app that shows GoatCounter page views for the last 24 hours in your menu bar. It runs as a menu-bar only app (no Dock icon) and keeps the UI intentionally minimal.

## Screenshots

![Menu bar status](docs/menu-bar-status.png)

![Menu bar menu](docs/menu-bar-menu.png)

## What Is GoatCounter?

[GoatCounter](https://www.goatcounter.com) is a privacy-friendly, open-source web analytics platform. GoatBar uses the GoatCounter API to fetch the last 24 hours of page views. Huge thanks to the GoatCounter project!

## How It Works

- The menu bar displays the last 24 hours of page views.
- Click the menu bar icon to:
  - View an hourly chart for the last 24 hours
  - Refresh now
  - Open the GoatCounter dashboard
  - Open Settings to enter your Base URL and API token
  - View the About panel
  - Quit

## Settings & Security

- **Base URL** is stored in `UserDefaults`.
- **API Token** is stored in **Keychain** (you’ll see a system prompt the first time the app accesses the token).
- The app is **sandboxed**, and requires **Outgoing Network Connections** permission to call the GoatCounter API.

## Privacy

- GoatBar does not collect or send any analytics of its own.
- It only reads your GoatCounter stats using your API token.

## Build & Run

### Requirements

- macOS 15.6+ (Sequoia)
- Xcode 15+ (or newer)

### Steps

1. Clone the repo.
2. Open `GoatBar.xcodeproj` in Xcode.
3. Select the `GoatBar` scheme.
4. Build & run.

### First Run

- Open **Settings** from the menu bar.
- Enter your GoatCounter **Base URL** (e.g. `https://your-site.goatcounter.com`).
- Enter your **API token**.
- Click **Save** to trigger a refresh.

- On a fresh clone, Xcode may prompt you to select a **Development Team** for signing. This is normal for sandboxed macOS apps.

### GoatCounter API

- API request/response sample: [`docs/goatcounter-api-sample.md`](docs/goatcounter-api-sample.md)

## Contributing

Contributions are welcome! Please open an issue or PR with a clear description of the change. Keep the UI minimal and focused on the menu-bar experience.

## License

MIT — see [LICENSE.md](LICENSE.md).
