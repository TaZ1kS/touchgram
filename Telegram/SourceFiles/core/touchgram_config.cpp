/*
This file is part of Touchgram,
a lightweight 144+ Hz touch-first Telegram client for Droidian & Linux mobile.

Based on Telegram Desktop and materialgram.
For license and copyright information please follow this link:
https://github.com/telegramdesktop/tdesktop/blob/master/LEGAL
*/
#include "core/touchgram_config.h"

#include "base/options.h"
#include "ui/effects/animations.h"
#include "ui/widgets/touch_kinetic_engine.h"

#ifdef Q_OS_LINUX
#include "platform/linux/touchgram_haptics_linux.h"
#endif // Q_OS_LINUX

#include <QtCore/QByteArray>
#include <QtCore/QFileInfo>

#include <cstdlib>

namespace Touchgram {
namespace {

[[nodiscard]] bool DetectDroidian() {
	if (qEnvironmentVariableIntValue("TOUCHGRAM_DROIDIAN") > 0) {
		return true;
	}
	if (QFileInfo::exists(u"/etc/droidian-release"_q)
		|| QFileInfo::exists(u"/usr/lib/droidian"_q)) {
		return true;
	}
	const auto desktop = qgetenv("XDG_CURRENT_DESKTOP").toLower();
	return desktop.contains("phosh")
		|| desktop.contains("lomiri")
		|| desktop.contains("plasma-mobile")
		|| desktop.contains("sxmo");
}

[[nodiscard]] bool DefaultMobileMode() {
	if (qEnvironmentVariableIsSet("TOUCHGRAM_MOBILE")) {
		return qEnvironmentVariableIntValue("TOUCHGRAM_MOBILE") > 0;
	}
	return DetectDroidian();
}

base::options::toggle OptionMobileMode({
	.id = kOptionMobileMode,
	.name = "Touchgram: Mobile form factor",
	.description = "Use single-column phone layout, top folder tabs, "
		"and snappy mobile transitions (auto-enabled on Droidian/Phosh).",
	.defaultValue = DefaultMobileMode(),
});

base::options::toggle OptionHighRefresh({
	.id = kOptionHighRefresh,
	.name = "Touchgram: 144+ Hz adaptive animations",
	.description = "Phase-lock animations and touch inertia to the active "
		"display refresh rate up to 480 Hz (override with TOUCHGRAM_REFRESH_RATE).",
	.defaultValue = true,
});

base::options::toggle OptionEfficiencyMode({
	.id = kOptionEfficiencyMode,
	.name = "Touchgram: Mobile power & RAM efficiency",
	.description = "Throttle background animations to 15 Hz and release "
		"idle caches/heap pages when Touchgram is inactive.",
	.defaultValue = DetectDroidian(),
});

base::options::toggle OptionEdgeSwipe({
	.id = kOptionEdgeSwipe,
	.name = "Touchgram: Edge swipe gestures",
	.description = "Swipe from the left screen edge to go back from chats "
		"or open the main drawer menu in mobile layout.",
	.defaultValue = true,
});

base::options::toggle OptionHaptics({
	.id = kOptionHaptics,
	.name = "Touchgram: Touch haptic feedback",
	.description = "Trigger subtle tactile pulses via feedbackd on long-press, "
		"edge swipe-back, and swipe-to-reply (Droidian/Phosh).",
	.defaultValue = DetectDroidian(),
});

} // namespace

const char kOptionMobileMode[] = "touchgram-mobile-mode";
const char kOptionHighRefresh[] = "touchgram-high-refresh";
const char kOptionEfficiencyMode[] = "touchgram-efficiency-mode";
const char kOptionEdgeSwipe[] = "touchgram-edge-swipe";
const char kOptionHaptics[] = "touchgram-haptics";

bool IsDroidian() {
	static const auto result = DetectDroidian();
	return result;
}

bool IsMobileMode() {
	return OptionMobileMode.value();
}

bool HighRefreshEnabled() {
	return OptionHighRefresh.value();
}

bool EfficiencyMode() {
	return OptionEfficiencyMode.value();
}

bool EdgeSwipeEnabled() {
	return OptionEdgeSwipe.value();
}

bool HapticsEnabled() {
	return OptionHaptics.value();
}

void ApplyInitialSettings() {
	const auto applyRefresh = [] {
		if (HighRefreshEnabled()) {
			// Auto-detect screen Hz (or TOUCHGRAM_REFRESH_RATE env var).
			Ui::Animations::Manager::SetTargetRefreshRate(0.0);
		} else {
			Ui::Animations::Manager::SetTargetRefreshRate(60.0);
		}
	};
	applyRefresh();

	// Silky mobile kinetic glide curve (lower friction on 144+ Hz touchscreens).
	Ui::TouchKineticEngine::SetDefaultFriction(IsMobileMode() ? 2.9 : 3.4);

	Ui::TouchKineticEngine::SetHapticCallback([] {
		TriggerHapticFeedback();
	});

	static auto RefreshLifetime = rpl::lifetime();
	RefreshLifetime.destroy();
	OptionHighRefresh.changes() | rpl::on_next(applyRefresh, RefreshLifetime);
}

void TriggerHapticFeedback() {
	if (!HapticsEnabled()) {
		return;
	}
#ifdef Q_OS_LINUX
	Platform::TriggerTouchgramHaptic();
#endif // Q_OS_LINUX
}

} // namespace Touchgram
