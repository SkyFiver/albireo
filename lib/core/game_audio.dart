import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

enum Soundtrack {
  orbit('Orbit', 'orbit.mp3', .31),
  tower('Tower of Heaven', 'tower_of_heaven.mp3', .21);

  const Soundtrack(this.label, this.asset, this.gain);
  final String label, asset;
  final double gain;
}

enum Cue { select, launch, reward, miss }

// One channel per sound keeps engine noise and button taps independent.
class _Channel {
  _Channel(this.asset, {this.loop = false});
  String asset;
  final bool loop;
  AudioPlayer? _player;
  Future<void> _tail = Future.value();

  void _queue(Future<void> Function() task) {
    _tail = _tail.then((_) => task()).catchError((Object error) {
      debugPrint('Audio $asset: $error');
    });
  }

  Future<AudioPlayer> _prepare() async {
    final current = _player;
    if (current != null) return current;
    final player = AudioPlayer();
    try {
      await player.setAudioContext(
        AudioContextConfig(
          focus: AudioContextConfigFocus.mixWithOthers,
          respectSilence: defaultTargetPlatform == TargetPlatform.iOS,
        ).build(),
      );
      if (!loop && defaultTargetPlatform == TargetPlatform.android) {
        await player.setPlayerMode(PlayerMode.lowLatency);
      }
      await player.setReleaseMode(loop ? ReleaseMode.loop : ReleaseMode.stop);
      await player.setSource(AssetSource('audio/$asset'));
      return _player = player;
    } catch (_) {
      await player.dispose();
      rethrow;
    }
  }

  void preload() => _queue(() async {
    await _prepare();
  });

  void play(double volume, {String? track}) => _queue(() async {
    if (track != null && track != asset) {
      await _player?.dispose();
      _player = null;
      asset = track;
    }
    final p = await _prepare();
    if (!loop) await p.stop();
    await p.setVolume(volume);
    if (!loop || p.state != PlayerState.playing) await p.resume();
  });

  void silence() => _queue(() async {
    final p = _player;
    if (p == null) return;
    if (loop) {
      await p.pause();
    } else {
      await p.stop();
    }
  });

  void dispose() => _queue(() async {
    await _player?.dispose();
    _player = null;
  });
}

class GameAudio {
  final _theme = _Channel(Soundtrack.orbit.asset, loop: true);
  final _effects = {
    for (final cue in Cue.values) cue: _Channel('${cue.name}.wav'),
  };
  double _volume = 0;
  Soundtrack _track = Soundtrack.orbit;
  bool _enabled = false;
  bool _disposed = false;

  void sync({
    required bool effects,
    required double musicVolume,
    required Soundtrack track,
  }) {
    if (_disposed) return;
    if (effects != _enabled) {
      _enabled = effects;
      for (final channel in _effects.values) {
        if (effects) {
          channel.preload();
        } else {
          channel.silence();
        }
      }
    }
    if (_volume == musicVolume && _track == track) return;
    _track = track;
    _volume = musicVolume;
    if (_volume == 0) {
      _theme.silence();
    } else {
      _theme.play(_volume * track.gain, track: track.asset);
    }
  }

  void play(Cue cue) {
    if (!_enabled || _disposed) return;
    _effects[cue]!.play(switch (cue) {
      Cue.select => .32,
      Cue.launch => .74,
      Cue.reward => .60,
      Cue.miss => .44,
    });
  }

  void dispose() {
    _disposed = true;
    _theme.dispose();
    for (final channel in _effects.values) {
      channel.dispose();
    }
  }
}
