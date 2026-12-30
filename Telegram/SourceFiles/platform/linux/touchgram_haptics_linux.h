/*
This file is part of Touchgram,
a lightweight 144+ Hz touch-first Telegram client for Droidian & Linux mobile.

Based on Telegram Desktop and materialgram.
For license and copyright information please follow this link:
https://github.com/telegramdesktop/tdesktop/blob/master/LEGAL
*/
#pragma once

namespace Platform {

// Sends a non-blocking tactile pulse via org.sigxcpu.Feedback (feedbackd)
// on Droidian / Phosh / Mobian. Fails silently and caches unavailability
// when no feedbackd daemon is present.
void TriggerTouchgramHaptic();

} // namespace Platform
