# Store listing

The copy lives in `store_listings/<language>/`, one file per field, for both stores:

| File | Google Play (limit) | App Store (limit) |
|---|---|---|
| `title.txt` | Title (30) | Name (30) |
| `short.txt` | Short description (80) | not used |
| `subtitle.txt` | not used | Subtitle (30) |
| `keywords.txt` | not used | Keywords (100) |
| `promo.txt` | not used | Promotional text (170) |
| `full.txt` | Full description (4000) | Description (4000), then the two links below |
| `notes.txt` | Release notes (500) | What's New |

Languages: en-US, pt-BR, es-419 (App Store: es-MX), de-DE, fr-FR, hi-IN (App Store: hi). `test/store` checks the
limits. The app itself is in English, and every translated description says so.

On the App Store, end the description with the privacy policy and Terms of Use links already on the live listing
(Apple requires both for subscriptions).

Facts every line below relies on (so an edit does not drift from the truth):

- 150 campaign puzzles in four collections, 5x5 up to 20x20, plus a 150-day daily pool. All of it is bundled.
- Every puzzle is verified at build time: solvable by pure line logic, exactly one solution, no guessing.
- Fully offline. Only leaderboards, backup and purchase verification use the network, and none of them block play.
- No sign-up needed. Players start as anonymous guests with a generated, editable pen name. Signing in with
  Google or email is optional and keeps progress across devices.
- Ads: rewarded video on request, plus an optional rewarded ad or an interstitial between puzzles, never in a
  player's first 15 solves or first 3 days. No banners.
- Remove Ads ($1.99, one-time) turns off the interstitials. Rewarded videos for extra hints stay optional.
- Premium ($2.99/month or $14.99/year, both with free trials): unlimited hints, no ads, free missed dailies,
  early access to new collections.

---

Play asks that titles, icons and graphics carry no price or ranking words ("free", "best", "#1"). Keep them out.

## Graphics

The screenshots are the app's real screens, rendered by a test, then framed and captioned by a script:

```
STORE_SHOTS=<dir> flutter test test/store
python tool/store/make_store_graphics.py <dir> store_graphics
```

It writes `store_graphics/<language>/` (gitignored): eight screenshots per device size and the Play feature graphic, plus
two icons in `icon-tests/` for a Play store listing experiment against the current icon. Captions are in
`tool/store/captions.json`. Translated sets cover phones; tablets fall back to English.
The App Store sets are committed in `app-store-screenshots/2.4.0/` so the Mac has them.

Order: reveal, learn as you play, logic, gallery, daily, full color, offline, themes. The first three show in search
results, so they carry the pitch: what it is, that it is easy to start, and that it is never a guess.

---

## Trademark note (read before publishing)

**"Picross" is a trademark of Nintendo.** Gridwell is not affiliated with, endorsed by, or connected to
Nintendo in any way. The word is used here only as a common genre search term.

The risk:
- **Title, name and subtitle are the highest-risk places.** A trademark in the app name can draw an
  IP complaint (Google Play's intellectual property policy, App Store Review Guideline 5.2) and get the
  listing rejected or removed, or force a rename after launch, which costs ranking and reviews.
- **App Store keywords:** Apple's guidelines forbid trademarked terms you have no rights to in the keyword
  field. That is why "picross" is **not** in the keyword list above, even though it is a target term.
- **Description prose** ("if you know these puzzles as picross, griddlers, hanjie...") is the lowest-risk
  use: descriptive, lowercase, alongside other genre names, never as the product's name. Even this is a
  judgment call; drop it if a complaint arrives.

Never write "Picross" capitalized as if it were Gridwell's name or a feature, never use Nintendo
characters, art or fonts, and never compare Gridwell to a named Nintendo game.

**Decided 2026-11-04: the store title is "Gridwell: Nonogram Puzzles".** "Picross" appears once, in lowercase
English description prose, and nowhere in titles, subtitles, keywords or graphics.
