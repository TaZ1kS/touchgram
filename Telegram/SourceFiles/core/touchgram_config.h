/*
This file is part of Touchgram,
a lightweight 144+ Hz touch-first Telegram client for Droidian & Linux mobile.

Based on Telegram Desktop and materialgram.
For license and copyright information please follow this link:
https://github.com/telegramdesktop/tdesktop/blob/master/LEGAL
*/
#pragma once

namespace Touchgram {

extern const char kOptionMobileMode[];
extern const char kOptionHighRefresh[];
extern const char kOptionEfficiencyMode[];
extern const char kOptionEdgeSwipe[];
extern const char kOptionHaptics[];

[[nodiscard]] bool IsDroidian();
[[nodiscard]] bool IsMobileMode();
[[nodiscard]] bool HighRefreshEnabled();
[[nodiscard]] bool EfficiencyMode();
[[nodiscard]] bool EdgeSwipeEnabled();
[[nodiscard]] bool HapticsEnabled();

void ApplyInitialSettings();
void TriggerHapticFeedback();

} // namespace Touchgram
