// Bridge to the Kotlin engine (android/app/src/main/kotlin/dev/samuel/rotapet/).

import 'package:flutter/services.dart';

import 'run/run_game.dart';

/// Read-only snapshot of the pet + where the RG Rotate is.
class PetView {
  PetView(Map<Object?, Object?> m)
      : species = m['species'] as String? ?? 'egg',
        stage = m['stage'] as String? ?? 'egg',
        ageDays = _i(m['ageDays']),
        hunger = _i(m['hunger'], 4),
        happy = _i(m['happy'], 4),
        discipline = _i(m['discipline']),
        weight = _i(m['weight'], 5),
        poops = _i(m['poops']),
        sick = m['sick'] as bool? ?? false,
        asleep = m['asleep'] as bool? ?? false,
        lightsOn = m['lightsOn'] as bool? ?? true,
        attention = m['attention'] as bool? ?? false,
        calling = m['calling'] as bool? ?? false,
        dead = m['dead'] as bool? ?? false,
        careMistakes = _i(m['careMistakes']),
        place = m['place'] as String? ?? 'outside',
        placeKnown = m['placeKnown'] as bool? ?? false,
        onWifi = m['onWifi'] as bool? ?? false,
        homeCount = _i(m['homeCount']),
        soundOn = m['soundOn'] as bool? ?? true,
        musicTitle = m['musicTitle'] as String?,
        musicArtist = m['musicArtist'] as String?,
        musicAccess = m['musicAccess'] as bool? ?? false,
        clothes = ((m['clothes'] as List?) ?? const []).whereType<String>().toList(),
        screenRotation = _i(m['screenRotation'], -1);

  static int _i(Object? v, [int fallback = 0]) => (v as num?)?.toInt() ?? fallback;

  static final initial = PetView(const {});

  final String species;
  final String stage;
  final int ageDays;
  final int hunger; // 0..4 hearts
  final int happy; // 0..4 hearts
  final int discipline; // 0..4 quarters
  final int weight;
  final int poops;
  final bool sick;
  final bool asleep;
  final bool lightsOn;
  final bool attention;
  final bool calling;
  final bool dead;
  final int careMistakes;

  /// 'home' | 'cafe' | 'outside'
  final String place;

  /// Location permission granted (needed to read the Wi‑Fi name).
  final bool placeKnown;
  final bool onWifi;
  final int homeCount;
  final bool soundOn;

  /// Spotify track while it is playing (null when paused / not running).
  final String? musicTitle;
  final String? musicArtist;

  /// Notification access granted (needed to see Spotify).
  final bool musicAccess;

  bool get musicPlaying => musicTitle != null;

  /// Clothing ids the pet owns (see Kotlin `Clothes.ALL`).
  final List<String> clothes;

  /// Display rotation (0..3, -1 = unknown). On the RG Rotate 0 = opened (run screen, see
  /// `kRunRotation`), 1 = closed (pet screen).
  final int screenRotation;

  bool get isEgg => species == 'egg';
}

class PetBridge {
  static const _commands = MethodChannel('rotapet/commands');
  static const _events = EventChannel('rotapet/state');

  Stream<PetView> get states => _events
      .receiveBroadcastStream()
      .map((e) => PetView(e as Map<Object?, Object?>));

  /// Plays a sound effect (`res/raw/sfx_NAME.wav`); fire-and-forget.
  void sfx(String name) => _commands.invokeMethod<bool>('sfx', {'name': name});

  /// Reports a finished run; false = refused (the pet can't take it now).
  Future<bool> runFinished(RunResult r) => send('runFinished', {
        'won': r.won,
        'meals': r.meals,
        'snacks': r.snacks,
        'clothes': r.clothes,
      });

  /// Sends an action; returns whether the pet accepted it.
  Future<bool> send(String method, [Map<String, Object?>? args]) async {
    try {
      return await _commands.invokeMethod<bool>(method, args) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
