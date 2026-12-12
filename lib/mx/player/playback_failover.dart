import 'dart:async';

typedef PlaybackLine = ({String video, String? audio});

List<PlaybackLine> distinctPlaybackLines(
  Iterable<PlaybackLine> lines, {
  required bool audioOnly,
}) {
  final seen = <Object>{};
  return lines
      .where((line) {
        final audio = line.audio;
        return seen.add(
          audioOnly
              ? (audio == null || audio.isEmpty ? line.video : audio)
              : line,
        );
      })
      .take(5)
      .toList();
}

enum PlaybackRecovery { software, nextLine, exhausted }

class PlaybackFailoverController {
  PlaybackFailoverController({
    required this.onRecovery,
    required this.allowSoftware,
    required this.allowLines,
    this.checkExhausted,
    this.stallTimeout = const Duration(seconds: 6),
    this.cooldown = const Duration(seconds: 5),
    Duration Function()? elapsed,
  }) : _elapsed =
           elapsed ??
           (() {
             final timer = Stopwatch()..start();
             return () => timer.elapsed;
           })();

  final Future<void> Function(PlaybackRecovery) onRecovery;
  final bool Function() allowSoftware;
  final bool Function() allowLines;
  final bool Function()? checkExhausted;
  final Duration stallTimeout;
  final Duration cooldown;
  final Duration Function() _elapsed;
  static const _networkGrace = Duration(seconds: 2);
  Timer? _stallTimer, _networkTimer, _retryTimer;
  Duration? _lastAdvance;
  Duration? _lastSwitch;
  Object? _session;
  bool _active = false;
  bool _seeking = false;
  bool _buffering = false;
  bool _busy = false;
  bool _opening = false;
  bool _exhausted = false;
  bool _retryAfterOpen = false;
  bool _softwareAfterOpen = false;
  int _generation = 0;

  bool software = false;
  int line = 0;
  int _lineCount = 0;
  bool get active => _active;

  void reset(Object? session, int lineCount) {
    if (session != _session) software = false;
    _session = session;
    ++_generation;
    line = 0;
    _lineCount = lineCount;
    _lastSwitch = null;
    _lastAdvance = null;
    _busy = _opening = _exhausted = _seeking = _buffering = _retryAfterOpen =
        false;
    _softwareAfterOpen = false;
    setActive(false);
  }

  void restart() => reset(_session, _lineCount);

  void beginOpening() {
    _opening = true;
    _lastAdvance = null;
    _retryAfterOpen = false;
    _cancelPending();
  }

  void finishOpening({required bool buffering}) {
    _opening = false;
    _buffering = buffering;
    _continueRecovery();
  }

  void setActive(bool value) {
    if (_active == value && value) return;
    _active = value;
    _cancelPending();
    if (!value) _retryAfterOpen = _softwareAfterOpen = false;
    if (value && _buffering) _startStallTimer();
  }

  void setSeeking(bool value, {bool? buffering}) {
    if (_seeking == value) return;
    _seeking = value;
    _cancelPending();
    _buffering = buffering ?? _buffering;
    if (!value && _active && _buffering) _startStallTimer();
  }

  void advancing() {
    _lastAdvance = _elapsed();
    _networkTimer?.cancel();
    _networkTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
  }

  void preferencesChanged() {
    if (!allowLines()) {
      _cancelPending();
    } else if (_stallTimer == null) {
      _startStallTimer();
    }
  }

  void bufferingChanged(bool value) {
    if (_buffering == value) return;
    _buffering = value;
    _stallTimer?.cancel();
    _stallTimer = null;
    if (value) _startStallTimer();
  }

  void _startStallTimer([Duration? wait]) {
    if (!_active ||
        !_buffering ||
        _seeking ||
        _busy ||
        _opening ||
        _exhausted ||
        !allowLines() ||
        line + 1 >= _lineCount) {
      return;
    }
    _stallTimer?.cancel();
    final started = _elapsed();
    _stallTimer = Timer(wait ?? stallTimeout, () {
      _stallTimer = null;
      final progress = _lastAdvance;
      if (progress != null && progress > started) {
        final remaining = stallTimeout - (_elapsed() - progress);
        if (remaining > Duration.zero) {
          _startStallTimer(remaining);
          return;
        }
      }
      _requestLine(requiresBuffering: true);
    });
  }

  void error(String event, {bool allowCodecError = true}) {
    if (!_active || _seeking) return;
    final message = event.toLowerCase();
    final codecError =
        allowCodecError &&
        !software &&
        _codecError.hasMatch(message) &&
        allowSoftware();
    final openError = _openError.hasMatch(message);
    if (_busy || _opening) {
      if (codecError) {
        _softwareAfterOpen = true;
      }
      if (openError) {
        _retryAfterOpen = true;
      }
      return;
    }
    if (codecError) {
      _retryAfterOpen |= openError;
      software = true;
      unawaited(_recover(.software));
    } else if (openError && _lastAdvance == null) {
      sourceFailed();
    } else if (openError || _readError.hasMatch(message)) {
      // A demuxer can report a failed read while its buffered frames still play.
      _networkTimer ??= Timer(_networkGrace, () {
        _networkTimer = null;
        _requestLine();
      });
    }
  }

  void sourceFailed() {
    if (!_active || _seeking) return;
    if (_busy || _opening) {
      _retryAfterOpen = true;
    } else {
      _requestLine();
    }
  }

  static final _codecError = RegExp(
    r'could not open codec|(?:hwdec|hardware decod|mediacodec).*(?:failed|error|initialization fail)|failed to (?:initialize|open).*hardware decod',
  );
  static final _openError = RegExp(
    r'(?:failed to open|can not open external file) (?:https?|edl)://|http (?:error )?(?:403|404|410|5\d\d)\b|403 forbidden',
  );
  static final _readError = RegExp(
    r'tcp: ffurl_read returned -\d+|connection timed out',
  );

  static bool handles(String event, {required bool allowCodecError}) {
    final message = event.toLowerCase();
    return _openError.hasMatch(message) ||
        _readError.hasMatch(message) ||
        allowCodecError && _codecError.hasMatch(message);
  }

  void _requestLine({bool requiresBuffering = false}) {
    if (!_active || _seeking || _busy || _opening || _exhausted) return;
    final allowSwitch = allowLines();
    if (requiresBuffering &&
        (!_buffering || !allowSwitch || line + 1 >= _lineCount)) {
      return;
    }
    if (!allowSwitch && checkExhausted?.call() != true) return;
    if (_lastSwitch case final previous?) {
      final remaining = cooldown - (_elapsed() - previous);
      if (remaining > Duration.zero) {
        if (!requiresBuffering) {
          _retryTimer?.cancel();
          _retryTimer = null;
        }
        _retryTimer ??= Timer(remaining, () {
          _retryTimer = null;
          _requestLine(requiresBuffering: requiresBuffering);
        });
        return;
      }
    }
    if (!allowSwitch || line + 1 >= _lineCount || line >= 4) {
      _exhausted = true;
      unawaited(_recover(.exhausted));
      return;
    }
    line++;
    _lastSwitch = _elapsed();
    unawaited(_recover(.nextLine));
  }

  Future<void> _recover(PlaybackRecovery recovery) async {
    final generation = _generation;
    _busy = true;
    _cancelPending();
    try {
      await onRecovery(recovery);
    } finally {
      if (generation == _generation) {
        _busy = false;
        _continueRecovery();
      }
    }
  }

  void _continueRecovery() {
    if (_busy || _opening) return;
    final softwarePending = _softwareAfterOpen;
    _softwareAfterOpen = false;
    if (softwarePending &&
        _active &&
        !_seeking &&
        !software &&
        allowSoftware()) {
      software = true;
      unawaited(_recover(.software));
    } else if (_retryAfterOpen) {
      _retryAfterOpen = false;
      _requestLine();
    } else if (_active && _buffering && !_exhausted) {
      _startStallTimer();
    }
  }

  void _cancelPending() {
    _stallTimer?.cancel();
    _stallTimer = null;
    _networkTimer?.cancel();
    _networkTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
  }
}
