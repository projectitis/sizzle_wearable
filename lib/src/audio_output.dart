import 'dart:async';

import 'package:flutter/services.dart';

/// Whether a headset is connected for media audio, so a game can stay off the
/// watch's own speaker.
///
/// "Headset" means an output only the wearer hears: Bluetooth media (A2DP),
/// Bluetooth LE audio, a hearing aid, and on a phone a wired or USB headset.
/// Bluetooth SCO, the call channel, is not counted, because a headset that
/// offers only SCO does not play media.
///
/// Reached through `SizzleWearable.audioOutput`. Works on any Android device
/// the plugin is registered on, not only a watch. Off Android [isSupported]
/// is false and [headset] stays false.
///
/// Android moves media to the speaker the moment a headset drops, so a game
/// that plays only on a headset has to act on [listen]'s callback at once.
class AudioOutput {
  /// @nodoc
  AudioOutput(this._methods, this._events);

  final MethodChannel _methods;
  final EventChannel _events;

  StreamSubscription<dynamic>? _subscription;
  void Function(bool headset)? _onChanged;
  bool _headset = false;
  bool _supported = false;

  /// Whether the platform answered, so [headset] means something. False off
  /// Android, where [headset] is always false.
  bool get isSupported => _supported;

  /// Whether a headset was connected at the last [refresh] or change.
  bool get headset => _headset;

  /// Reads the current state once. Called by `SizzleWearable.attach()`, so the
  /// game starts with the truth rather than waiting for the first change.
  Future<void> refresh() async {
    try {
      final bool? answer = await _methods.invokeMethod<bool>(
        'headsetConnected',
      );
      _supported = answer != null;
      _headset = answer ?? false;
    } on MissingPluginException {
      _supported = false;
      _headset = false;
    } on PlatformException {
      _supported = false;
      _headset = false;
    }
  }

  /// Calls [onChanged] whenever a headset connects or the last one drops,
  /// with the new [headset]. A second call replaces the callback.
  void listen({required void Function(bool headset) onChanged}) {
    _onChanged = onChanged;
    if (_subscription != null) return;
    try {
      _subscription = _events.receiveBroadcastStream().listen(
        (dynamic raw) {
          if (raw is! bool || raw == _headset) return;
          _headset = raw;
          _onChanged?.call(raw);
        },
        onError: (Object _) {},
      );
    } on MissingPluginException {
      // Not Android; the state stays false.
    }
  }

  /// Stops listening.
  void cancel() {
    _subscription?.cancel();
    _subscription = null;
    _onChanged = null;
  }
}
