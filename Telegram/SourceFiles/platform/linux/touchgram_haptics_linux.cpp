/*
This file is part of Touchgram,
a lightweight 144+ Hz touch-first Telegram client for Droidian & Linux mobile.

Based on Telegram Desktop and materialgram.
For license and copyright information please follow this link:
https://github.com/telegramdesktop/tdesktop/blob/master/LEGAL
*/
#include "platform/linux/touchgram_haptics_linux.h"

#include <gio/gio.h>

#include <atomic>

namespace Platform {
namespace {

std::atomic<bool> FeedbackdUnavailable{ false };

void OnFeedbackReply(GObject *source, GAsyncResult *res, gpointer) {
	GError *error = nullptr;
	auto *result = g_dbus_connection_call_finish(
		G_DBUS_CONNECTION(source),
		res,
		&error);
	if (result) {
		g_variant_unref(result);
		return;
	}
	if (error) {
		// Cache permanent unavailability (service missing / unknown interface)
		// so subsequent touches incur zero D-Bus overhead on non-Phosh systems.
		if (g_error_matches(error, G_DBUS_ERROR, G_DBUS_ERROR_SERVICE_UNKNOWN)
			|| g_error_matches(error, G_DBUS_ERROR, G_DBUS_ERROR_NAME_HAS_NO_OWNER)
			|| g_error_matches(error, G_DBUS_ERROR, G_DBUS_ERROR_UNKNOWN_METHOD)
			|| g_error_matches(error, G_DBUS_ERROR, G_DBUS_ERROR_UNKNOWN_OBJECT)) {
			FeedbackdUnavailable.store(true, std::memory_order_relaxed);
		}
		g_error_free(error);
	}
}

void OnSessionBusReady(GObject *, GAsyncResult *res, gpointer) {
	GError *error = nullptr;
	auto *bus = g_bus_get_finish(res, &error);
	if (!bus) {
		FeedbackdUnavailable.store(true, std::memory_order_relaxed);
		if (error) {
			g_error_free(error);
		}
		return;
	}

	auto *hints = g_variant_new_array(G_VARIANT_TYPE("{sv}"), nullptr, 0);
	auto *params = g_variant_new(
		"(ss@a{sv}i)",
		"io.github.taziks.touchgram",
		"button-pressed",
		hints,
		-1);

	g_dbus_connection_call(
		bus,
		"org.sigxcpu.Feedback",
		"/org/sigxcpu/Feedback",
		"org.sigxcpu.Feedback",
		"TriggerFeedback",
		params,
		G_VARIANT_TYPE("(u)"),
		G_DBUS_CALL_FLAGS_NO_AUTO_START,
		150,
		nullptr,
		OnFeedbackReply,
		nullptr);
	g_object_unref(bus);
}

} // namespace

void TriggerTouchgramHaptic() {
	if (FeedbackdUnavailable.load(std::memory_order_relaxed)) {
		return;
	}
	g_bus_get(G_BUS_TYPE_SESSION, nullptr, OnSessionBusReady, nullptr);
}

} // namespace Platform
