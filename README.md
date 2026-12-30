# Touchgram

**Lightweight 144+ Hz touch-first Telegram client for Droidian & Linux mobile.**

Touchgram is a mobile-focused fork of [materialgram](https://github.com/kukuruzka165/materialgram) and [Telegram Desktop](https://github.com/telegramdesktop/tdesktop), built specifically for phones running **Droidian / Phosh** (and other Wayland Linux mobile shells).

## Highlights

- **Silky Touch Input (`Ui::TouchKineticEngine`)**
  - Unified kinetic engine powering both `Ui::ScrollArea` and chat message history (`HistoryView::ListWidget`), replacing the legacy Qt 4.8 FlickCharm 15ms timer loop.
  - Sub-pixel exponential inertia with floating-point carry so slow coasting stays smooth at 144–240+ Hz.
  - Trailing 120ms weighted velocity estimator that handles coalesced Wayland touch frames (`dt == 0`).
  - Single-pointer ID tracking (ignores accidental palm/second-finger touches), DPI-aware touch slop & axis locking, tap-to-stop inertia without accidental clicks.
  - Immediate long-press (`420ms`) with **feedbackd** tactile haptics (`org.sigxcpu.Feedback`), plus haptic pulses on swipe-to-reply and edge swipe-back.
  - Skips synthetic hover `MouseMove` events while touch-scrolling to save CPU and battery.
- **144+ Hz Adaptive Animations (`Ui::Animations::Manager`)**
  - Phase-locked microsecond (`steady_clock`) frame accumulator replacing the hardcoded 8ms/125Hz cap and 4ms update drop window.
  - Automatically detects and live-tracks `QScreen::refreshRate()` (up to 480 Hz) on VRR/mode changes, or override manually with `TOUCHGRAM_REFRESH_RATE`.
  - Crisp mobile slide transitions (`easeOutQuint`, 210ms) synced to the display refresh rate.
- **Lightness & Efficiency**
  - Auto-selects native **Wayland** (`QT_QPA_PLATFORM=wayland`) with `QT_WAYLAND_DISABLE_WINDOWDECORATION=1` on Droidian/Phosh for zero XWayland overhead and native Squeekboard (`text-input-v3`) OSK.
  - Throttles animations to **15 Hz** while inactive/backgrounded, clears emoji source caches, and trims idle glibc heap pages (`malloc_trim(0)`).
  - Keeps single-arena glibc allocation (`M_ARENA_MAX=1`).
- **Mobile Form Factor UI**
  - Auto-enables single-column phone layout (`OneColumn`) and horizontal top folder tabs on Droidian/Phosh.
  - Left-edge swipe gestures: swipe right from the left edge to go back from chats/sections or open the main menu drawer on the chat list.
  - Compact minimum window size (`240×180`) for Phosh tiling and Squeekboard split-screen viewports.
  - Tighter mobile chat bubble margins for narrow 360–420px phone displays.
  - `X-Purism-FormFactor=Workstation;Mobile;` desktop integration.

## Runtime Options

All Touchgram options are configurable in **Settings → Advanced → Experimental Settings → Touchgram (Mobile & 144+ Hz)**:

| Option ID | Default | Purpose |
| --- | --- | --- |
| `touchgram-mobile-mode` | Auto on Droidian/Phosh | Single-column phone layout, top folder tabs, snappy transitions |
| `touchgram-high-refresh` | `true` | Phase-locked 144+ Hz adaptive animations (up to 480 Hz) |
| `touchgram-efficiency-mode` | Auto on Droidian/Phosh | 15 Hz background throttling + cache/heap trimming |
| `touchgram-edge-swipe` | `true` | Left-edge swipe-back & drawer gestures |
| `touchgram-haptics` | Auto on Droidian/Phosh | Tactile pulses via `feedbackd` |

## Environment Variables

- `TOUCHGRAM_DROIDIAN=1` — Force Droidian detection profile.
- `TOUCHGRAM_MOBILE=1|0` — Override default mobile layout mode.
- `TOUCHGRAM_REFRESH_RATE=144` — Pin animation target refresh rate (30–480 Hz).

## Packaging & CI

- Droidian launcher wrapper: [`packaging/droidian/touchgram-droidian`](packaging/droidian/touchgram-droidian)
- ARM64 `.deb` builder script: [`packaging/droidian/build-droidian-deb.sh`](packaging/droidian/build-droidian-deb.sh)
- GitHub Actions:
  - [`.github/workflows/linux.yml`](.github/workflows/linux.yml) — x86_64 release tarball
  - [`.github/workflows/droidian-arm64.yml`](.github/workflows/droidian-arm64.yml) — native ARM64 build & `.deb` artifact for Droidian

## Upstream Attribution

- Forked from [kukuruzka165/materialgram](https://github.com/kukuruzka165/materialgram) (UI library fork: [TaZ1kS/touchgram_lib_ui](https://github.com/TaZ1kS/touchgram_lib_ui)).
- Based on [Telegram Desktop](https://github.com/telegramdesktop/tdesktop) — licensed under **GPL-3.0-or-later** (see [LICENSE](LICENSE) and [LEGAL](LEGAL)).

---

### Українською

**Touchgram** — легкий мобільний клієнт Telegram на базі `materialgram` спеціально для телефонів під **Droidian / Phosh**: плавний сенсорний ввід із субпіксельною інерцією, фазово-синхронізовані анімації **144+ Гц**, жести свайпу від лівого краю, вібровідгук через `feedbackd`, економний фоновий режим (15 Гц + очищення RAM) та перероблений мобільний одноколонковий інтерфейс з горизонтальними вкладками папок.
