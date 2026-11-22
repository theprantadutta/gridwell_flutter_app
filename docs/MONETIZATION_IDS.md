# Monetization IDs: fill these in

Store products are created only **after** the app is approved (Play Console → Monetize, and App
Store Connect → In-App Purchases / Subscriptions). Until then the app runs on Google's test ad units
and placeholder product ids. Fill each blank below, then hand this file back. Every value goes into
exactly one place, listed in the **Goes in** column.

None of these values are secrets: they ship inside the app binary.

> **Quickest path for ads:** fill in `ADMOB_IDS_TEMPLATE.txt` at the repo root (same format as
> Screw Out) and say "admob ids are filled". Sections 1 and 2 below explain where each value ends up.

## 1. AdMob app IDs (native config)

The format is `ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY`. It contains a **tilde** (`~`).

| Platform | Value | Goes in |
|---|---|---|
| Android app ID | `ca-app-pub-9242904787767394~4349249949` | `android/app/src/main/AndroidManifest.xml`, `com.google.android.gms.ads.APPLICATION_ID` |
| iOS app ID | `ca-app-pub-9242904787767394~6672160958` | `ios/Runner/Info.plist`, `GADApplicationIdentifier` |

## 2. AdMob ad unit IDs (Dart)

The format is `ca-app-pub-XXXXXXXXXXXXXXXX/YYYYYYYYYY`. It contains a **slash** (`/`).

Gridwell uses three formats: **rewarded** (hints, unlocking a missed daily), **rewarded
interstitial** (optional bonus-hint offer between puzzles, with a skippable intro) and
**interstitial** (the same slot, when no rewarded interstitial is available). There are no banners.

| Unit | Android | iOS | Goes in |
|---|---|---|---|
| Rewarded | `ca-app-pub-9242904787767394/3986947003` | `ca-app-pub-9242904787767394/5339110017` | `lib/services/ads/ad_config.dart` |
| Rewarded interstitial | `ca-app-pub-9242904787767394/6421538657` | `ca-app-pub-9242904787767394/5108456984` | `lib/services/ads/ad_config.dart` |
| Interstitial | `ca-app-pub-9242904787767394/3718694550` | `ca-app-pub-9242904787767394/9577525894` | `lib/services/ads/ad_config.dart` |

Debug builds always use Google's official test units, whatever is filled in here. Serving your own
real ads during development is an AdMob policy violation.

## 3. In-app products (Dart + backend)

Use the same id on both stores where possible. Ids may contain only lowercase letters, digits,
underscores and dots (for example `com.pranta.gridwell.remove_ads`).

| Product | Type | Price | Play product id | App Store product id |
|---|---|---|---|---|
| Remove Ads | One-time (non-consumable) | $1.99 | `remove_ads` | `com.pranta.gridwell.remove_ads` |
| Premium monthly | Auto-renewing subscription | $2.99 / month, trial: 7 days on iOS | `premium_monthly` | `com.pranta.gridwell.premium_monthly` |
| Premium yearly | Auto-renewing subscription | $14.99 / year, trial: 7 days on iOS | `premium_yearly` | `com.pranta.gridwell.premium_yearly` |

App Store product ids must be unique across the whole developer account (`remove_ads` was already taken
by another app), so iOS uses the bundle-prefixed ids; `ProductIds` picks per platform. The iOS products
live in App Store Connect under the subscription group "Gridwell Premium" (created 2026-11-13).

These go in two places:
- The app: `lib/services/purchases/product_ids.dart`
- The API's `.env`: `PRODUCT_REMOVE_ADS`, `PRODUCT_PREMIUM_MONTHLY`, `PRODUCT_PREMIUM_YEARLY`, and
  `PRODUCT_IOS_REMOVE_ADS`, `PRODUCT_IOS_PREMIUM_MONTHLY`, `PRODUCT_IOS_PREMIUM_YEARLY` (defaults match)

For subscriptions on Google Play, also note the **base plan id** for each plan (for example
`monthly`, `yearly`): `monthly` / `yearly`

**Google Play status (created 2026-11-22, all active, 174-175 countries, US base prices):**
- One-time products `remove_ads`, the six `theme_*` and `theme_bundle`, each with one purchase option
  `buy` (type Buy, "Backwards compatible", which the billing plugin needs).
- Subscriptions `premium_monthly` (base plan `monthly`, $2.99, 7-day grace period) and
  `premium_yearly` (base plan `yearly`, $14.99, 14-day grace period). Each base plan is "Backwards
  compatible" and has one offer `free-trial`: 7 days free, new customer acquisition, eligibility
  "never had any subscription" in this app (so switching plans never gives a second trial).
- License testers (Play Console > Manage account > License testing, list "Personal"):
  `kdsgmt.it@gmail.com`, `prantadutta1997@gmail.com`, `realjohndoe276@gmail.com` and one more.
  Their purchases are free test purchases.

### Themes (one-time, non-consumable)

Paid themes are sold one by one and as an All themes bundle; Premium also unlocks every theme. The
free looks (Gridwell and Paper) have no products. Create each as a **one-time product** on Google
Play and a **non-consumable** in App Store Connect.

| Product | Price | Play product id | App Store product id |
|---|---|---|---|
| Theme: Midnight | $0.99 | `theme_midnight` | `com.pranta.gridwell.theme_midnight` |
| Theme: Blossom | $0.99 | `theme_blossom` | `com.pranta.gridwell.theme_blossom` |
| Theme: Ink | $0.99 | `theme_ink` | `com.pranta.gridwell.theme_ink` |
| Theme: Sky | $0.99 | `theme_sky` | `com.pranta.gridwell.theme_sky` |
| Theme: Ember | $0.99 | `theme_ember` | `com.pranta.gridwell.theme_ember` |
| Theme: Violet | $0.99 | `theme_violet` | `com.pranta.gridwell.theme_violet` |
| All themes (every paid theme, now and later) | $2.99 | `theme_bundle` | `com.pranta.gridwell.theme_bundle` |

Theme ids follow one rule, `theme_<key>` (bundle-prefixed on iOS), and both the app
(`ProductIds.theme`) and the API (`ThemeProducts`) match it, so a new theme needs only its palette
in `lib/ui/theme/palette.dart`, its entry in `lib/state/themes.dart` and a new store product. No API
configuration or `.env` change.

Display names and descriptions for the store listings of these products:
- Name: `Midnight theme` (and so on); description: `Deep navy and aqua for the board, clues and
  pictures. Yours to keep.`
- Bundle name: `All themes`; description: `Every Gridwell theme, including future ones. Yours to keep.`

## 4. Backend store credentials (API `.env` only, never in the app)

| Value | Format | Status |
|---|---|---|
| Google Play service account JSON | file `google-play-service-account.json` | Already in place |
| Play Pub/Sub verification token | random string, also used in the push subscription URL `?token=` | In `.env`; still to configure in Google Cloud |
| Apple In-App Purchase key ID | 10 characters, e.g. `ABC123DEFG` | `____________` |
| Apple issuer ID | UUID | `____________` |
| Apple private key (.p8) | file, or its contents on one line with `\n` | `____________` |
| Apple App Store Server Notifications v2 URL | `https://gridwell.pranta.dev/api/v1/purchases/webhook/app-store` | Paste this into App Store Connect |

## 5. Consent and tracking

- **EEA/UK consent (Google UMP):** create a GDPR message in AdMob → Privacy & messaging. The app
  shows it before the first ad.
- **iOS App Tracking Transparency:** Info.plist `NSUserTrackingUsageDescription` (set):
  "Your choice lets Gridwell show ads that are less random. The game works the same either way."
