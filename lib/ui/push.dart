import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../config.dart';
import '../data/notification_repository.dart';
import '../l10n/l10n.dart';

/// Whether this device shows push notifications.
enum PushState {
  on,
  off,

  /// Refused in the browser: only its settings can allow them again.
  blocked,

  /// iPhone or iPad with the app open in the browser: they work only from the
  /// Home Screen.
  needsInstall,

  /// The browser can't, or this installation has no VAPID key (README.md).
  unsupported,
}

/// Web Push of the browser: no Firebase and no package needed. The messages
/// are shown by web/push_sw.js.
class Push {
  static bool get _supported =>
      AppConfig.vapidPublicKey.isNotEmpty &&
      globalContext.has('PushManager') &&
      globalContext.has('Notification') &&
      (web.window.navigator as JSObject).has('serviceWorker');

  static Future<PushState> state() async {
    if (!_supported) {
      final ios = RegExp('iPhone|iPad').hasMatch(web.window.navigator.userAgent);
      return ios && AppConfig.vapidPublicKey.isNotEmpty
          ? PushState.needsInstall
          : PushState.unsupported;
    }
    if (web.Notification.permission == 'denied') return PushState.blocked;
    return await _subscription() == null ? PushState.off : PushState.on;
  }

  /// Asks for permission and links this device to the person signed in. Must
  /// be called directly by a button: browsers ignore the question otherwise.
  static Future<PushState> enable() async {
    final answer = (await web.Notification.requestPermission().toDart).toDart;
    if (answer != 'granted') return state();

    final reg = await web.window.navigator.serviceWorker
        .register('push_sw.js'.toJS, web.RegistrationOptions(scope: 'push/'))
        .toDart;
    // The first time, the service worker needs a moment to start.
    for (var i = 0; i < 50 && reg.active == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    final sub = await reg.pushManager
        .subscribe(web.PushSubscriptionOptionsInit(
          userVisibleOnly: true,
          applicationServerKey:
              base64Url.decode(base64Url.normalize(AppConfig.vapidPublicKey)).toJS,
        ))
        .toDart
        // The first time on a device this can take half a minute.
        .timeout(const Duration(seconds: 90),
            onTimeout: () => throw Exception(
                tr('The notification service does not answer. Try again later.')));
    await _save(sub);
    return PushState.on;
  }

  static Future<PushState> disable() async {
    await NotificationRepo.instance.forgetDevice();
    await (await _subscription())?.unsubscribe().toDart;
    return PushState.off;
  }

  /// When the app opens: links a device with notifications on to the person
  /// signed in now, who may not be the one who switched them on.
  static Future<void> refresh() async {
    if (!_supported || web.Notification.permission != 'granted') return;
    final sub = await _subscription();
    if (sub != null) await _save(sub);
  }

  static Future<web.PushSubscription?> _subscription() async {
    final reg = await web.window.navigator.serviceWorker
        .getRegistration('push/')
        .toDart;
    // Without ours, the browser may answer with another one for this page.
    if (reg == null || !reg.scope.endsWith('/push/')) return null;
    return reg.pushManager.getSubscription().toDart;
  }

  static Future<void> _save(web.PushSubscription sub) {
    String key(String name) =>
        base64Url.encode(Uint8List.view(sub.getKey(name)!.toDart)).replaceAll('=', '');
    return NotificationRepo.instance
        .saveDevice(sub.endpoint, key('p256dh'), key('auth'));
  }
}
