# Subscription Tracker

A macOS desktop widget, and a small app behind it, that shows what your subscriptions cost each month and what renews,
ends or starts charging next. It is written in SwiftUI and WidgetKit and is meant to look like it shipped with macOS:
Calendar-style red headings, light numbers, real brand logos and, on macOS 26 or later, the system's Liquid Glass.

![The widget, extra large](docs/images/widget-extraLarge.png)

<p>
<img src="docs/images/widget-large.png" width="49%" alt="The widget, large, light">
<img src="docs/images/widget-large-dark.png" width="49%" alt="The widget, large, dark">
</p>

![The editor](docs/images/editor.png)

All pictures use made-up subscriptions and are drawn from code (see [Pictures](#pictures)).

## Features

- **One monthly total** in US dollars, with yearly plans spread over twelve months and euro or Turkish lira prices converted at
  the European Central Bank's daily rates. Seats are counted too: a plan with a quantity of three costs three times its price.
- **A bar split by subscription**, each part in the service's brand colour, so the expensive ones stand out.
- **Every subscription with its logo, plan, price and next date**, soonest first, in a calendar-style date box:
  - *Active*: "renews" on its date, which moves on by a month or a year by itself once it passes;
  - *Cancelled*: struck through, "ends" on its last day, then disappears from the widget;
  - *Free trial*: "$0 → $12.99", "free until" the day it starts charging, then it becomes active;
  - *Free*: listed, but not counted.
- **Logos found for you** from the [Simple Icons](https://simpleicons.org) set, with the App Store icon or the site's icon
  (for names such as `example.com`) when the set has none. You can also choose any picture.
- **Two or three sizes**: large (2 × 2) and extra large (4 × 2, two columns); on macOS 27 a build made with Xcode 27 also
  offers tall (2 × 4). Light and dark desktops both work.
- **Manual entry, no accounts.** Nothing is read from your bank or e-mail. You type in what you pay for, once.

## Install

1. Download `Subscription-Tracker-<version>.dmg` (or the `.zip`) from the
   [latest release](https://github.com/sezer-muhammed/MacOS-Native-Looking-Subscription-Tracker/releases/latest)
   and drag **Subscription Tracker** into **Applications**.
2. The release is **not notarized by Apple** (that needs a paid Apple Developer account), so macOS blocks it at first with
   *"Subscription Tracker" cannot be opened* or *is damaged*. Clear the download flag once in Terminal:

   ```sh
   xattr -dr com.apple.quarantine "/Applications/Subscription Tracker.app"
   ```

   Or try to open the app, then go to **System Settings › Privacy & Security** and press **Open Anyway**.
3. Open **Subscription Tracker** and add your subscriptions.
4. Right-click the desktop, choose **Edit Widgets**, search for **Subscription Tracker** and drag the widget out.

Requires macOS 15 (Sequoia) or later, on Apple silicon or Intel.

If you would rather build and sign it yourself, see [Build from source](#build-from-source).

## Use

- **Click the widget** to open the editor. You can also open the app from Applications or Spotlight.
- **Add** creates a subscription; fill in its name, plan, price, currency, monthly or yearly, quantity and status.
  Every change is saved at once and the widget redraws.
- Turn on **Renews on / Ends on / Free until a known date** to give it a date; without one it is listed after the dated ones,
  dearest first.
- **Find logo** looks the name up again; **Choose Image…** uses any picture you have.
- **Delete** removes the selected subscription.

Closing the window quits the app. Nothing runs in the background: the widget moves dates forward on its own after midnight,
and the exchange rates are refreshed when you open the app (at most once a day).

Your list is a single JSON file, `~/Library/Application Support/Subscription Tracker/subscriptions.json`. Back it up or edit
it by hand if you like; logos you chose are stored inside it.

The tracker started as one of the widgets of Skyboard, a personal dashboard app. If a Skyboard list exists
(`~/Library/Application Support/Skyboard/subscriptions.json`) and the tracker has none yet, it is copied once at first launch.

## What leaves your Mac

- The **names** of your subscriptions, to `cdn.simpleicons.org` and `cdn.jsdelivr.net` to find a logo, and, when the icon set
  has none, to the App Store search (`itunes.apple.com`) or, for a name that looks like a domain, Google's site-icon service.
  Logos are looked up once per subscription.
- A request for exchange rates to [`api.frankfurter.dev`](https://frankfurter.dev) (ECB reference rates), at most once a day.

Nothing else is sent anywhere: no prices, no dates, no analytics, no accounts.

## Build from source

You need a Mac with Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```sh
git clone https://github.com/sezer-muhammed/MacOS-Native-Looking-Subscription-Tracker.git
cd MacOS-Native-Looking-Subscription-Tracker

swift test                        # unit tests
./scripts/build-unsigned.sh       # the same unsigned app, zip and DMG as the release, in ./dist
./scripts/install.sh [TEAM_ID]    # or: build signed with your own Apple team and install in ~/Applications
```

`install.sh` needs an Apple ID added in **Xcode › Settings › Accounts** (a free one works, but its signature lasts 7 days).
A team-signed build shares the list with its widget through an App Group; the unsigned build's sandboxed widget reads the
app's folder directly through a read-only sandbox exception.

### Layout

| Path | What |
|---|---|
| `Sources/SubscriptionsCore` | The model (`Subscription`, `SubscriptionBook`), the JSON store, exchange rates and the logo finder. |
| `Sources/SubscriptionsUI` | The widget's SwiftUI views. |
| `Sources/SubscriptionTrackerApp` | The app: the editor window, and the code that draws the pictures and the icon. |
| `Widgets` | The WidgetKit extension. |
| `project.yml` | The Xcode project, generated with XcodeGen. |
| `.github/workflows` | CI, the release build and the pictures. |

### Pictures

The README pictures and the app icon are drawn by the app itself from a made-up list (`Example.swift`), never from your own:

```sh
./scripts/render-pictures.sh      # writes docs/images/*.png and App/AppIcon.icns
```

The **Pictures** workflow in GitHub Actions runs the same script on a macOS runner and uploads the results.

### Releasing

Push a tag such as `v0.1.0`. The **Release** workflow tests, builds the unsigned app and attaches the DMG, the zip and their
checksums to a GitHub release.

## Licence

[MIT](LICENSE). Logos are fetched at run time and are not part of this repository; Simple Icons are CC0, and the brands
themselves are trademarks of their owners.
