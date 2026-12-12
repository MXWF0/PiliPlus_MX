import 'dart:async';

import 'package:PiliPlus/mx/player/playback_failover.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('opening buffer edges do not count as stalls after opening', (
    tester,
  ) async {
    final actions = <PlaybackRecovery>[];
    final failover =
        PlaybackFailoverController(
            allowSoftware: () => false,
            allowLines: () => true,
            onRecovery: (action) async => actions.add(action),
          )
          ..reset('live', 2)
          ..beginOpening()
          ..setActive(true);
    for (var i = 0; i < 3; i++) {
      failover
        ..bufferingChanged(true)
        ..bufferingChanged(false);
    }
    failover
      ..finishOpening(buffering: false)
      ..bufferingChanged(true);
    expect(actions, isEmpty);
    await tester.pump(const Duration(seconds: 6));
    expect(actions, [PlaybackRecovery.nextLine]);
    failover.setActive(false);
  });

  testWidgets('opening defers both hardware and network errors in order', (
    tester,
  ) async {
    final actions = <PlaybackRecovery>[];
    final fallback = Completer<void>();
    final failover =
        PlaybackFailoverController(
            allowSoftware: () => true,
            allowLines: () => true,
            onRecovery: (action) async {
              actions.add(action);
              if (action == .software) await fallback.future;
            },
          )
          ..reset('track', 2)
          ..beginOpening()
          ..setActive(true)
          ..bufferingChanged(true)
          ..error('Hardware decoder failed')
          ..error('HTTP error 403');
    await tester.pump(const Duration(seconds: 11));
    expect(actions, isEmpty);
    failover.finishOpening(buffering: false);
    expect(actions, [PlaybackRecovery.software]);
    fallback.complete();
    await tester.pump();
    expect(actions, [PlaybackRecovery.software, PlaybackRecovery.nextLine]);
    failover.setActive(false);
  });

  testWidgets('reloading an exhausted source starts at the first line again', (
    tester,
  ) async {
    final actions = <PlaybackRecovery>[];
    final failover =
        PlaybackFailoverController(
            allowSoftware: () => true,
            allowLines: () => true,
            cooldown: Duration.zero,
            onRecovery: (action) async => actions.add(action),
          )
          ..reset(1, 2)
          ..setActive(true)
          ..error('HTTP error 403');
    await tester.pump();
    failover.sourceFailed();
    await tester.pump();
    expect(actions, [PlaybackRecovery.nextLine, PlaybackRecovery.exhausted]);
    failover
      ..restart()
      ..setActive(true);
    expect(failover.line, 0);
    failover.error('HTTP error 403');
    expect(actions.last, PlaybackRecovery.nextLine);
  });

  testWidgets('a single live line still requests a broadcast check', (
    tester,
  ) async {
    final actions = <PlaybackRecovery>[];
    final failover =
        PlaybackFailoverController(
            allowSoftware: () => false,
            allowLines: () => false,
            checkExhausted: () => true,
            onRecovery: (action) async => actions.add(action),
          )
          ..reset('room', 1)
          ..setActive(true)
          ..sourceFailed();
    await tester.pump();
    failover.sourceFailed();
    expect(actions, [PlaybackRecovery.exhausted]);
  });

  test('audio-only playback deduplicates the actual audio line', () {
    const lines = [
      (video: 'v1', audio: 'a1'),
      (video: 'v2', audio: 'a1'),
      (video: 'v2', audio: 'a2'),
      (video: 'combined', audio: null),
      (video: 'a1', audio: null),
    ];
    expect(distinctPlaybackLines(lines, audioOnly: false), lines);
    expect(distinctPlaybackLines(lines, audioOnly: true), [
      lines[0],
      lines[2],
      lines[3],
    ]);
  });
  testWidgets('hardware fallback runs once per media session', (tester) async {
    final actions = <PlaybackRecovery>[];
    final failover =
        PlaybackFailoverController(
            allowSoftware: () => true,
            allowLines: () => true,
            onRecovery: (action) async => actions.add(action),
          )
          ..reset('first', 2)
          ..setActive(true)
          ..error('Hardware decoder initialization failed');
    await tester.pump();
    failover
      ..reset('first', 2)
      ..setActive(true)
      ..error('Could not open codec');
    await tester.pump();
    expect(actions, [PlaybackRecovery.software]);
    failover
      ..reset('second', 2)
      ..setActive(true)
      ..error('Could not open codec');
    await tester.pump();
    expect(actions, [PlaybackRecovery.software, PlaybackRecovery.software]);
  });

  testWidgets(
    'pause and seek cancel the timeout; unchanged buffering restarts it',
    (
      tester,
    ) async {
      final actions = <PlaybackRecovery>[];
      final failover =
          PlaybackFailoverController(
              allowSoftware: () => true,
              allowLines: () => true,
              stallTimeout: const Duration(seconds: 10),
              onRecovery: (action) async => actions.add(action),
            )
            ..reset(1, 2)
            ..setActive(true)
            ..bufferingChanged(true);
      await tester.pump(const Duration(seconds: 9));
      failover.setActive(false);
      await tester.pump(const Duration(seconds: 2));
      failover
        ..setActive(true)
        ..setSeeking(true)
        ..bufferingChanged(true)
        ..error('HTTP error 403 Forbidden');
      await tester.pump(const Duration(seconds: 20));
      expect(actions, isEmpty);
      failover.setSeeking(false);
      await tester.pump(const Duration(seconds: 9));
      expect(actions, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      expect(actions, [PlaybackRecovery.nextLine]);
      failover.setActive(false);
    },
  );

  testWidgets('a resumed seek can supply the current native buffering state', (
    tester,
  ) async {
    final actions = <PlaybackRecovery>[];
    final failover =
        PlaybackFailoverController(
            allowSoftware: () => true,
            allowLines: () => true,
            onRecovery: (action) async => actions.add(action),
          )
          ..reset(1, 2)
          ..setActive(true)
          ..setSeeking(true)
          ..setSeeking(false, buffering: true);
    await tester.pump(const Duration(seconds: 6));
    expect(actions, [PlaybackRecovery.nextLine]);
    failover.setActive(false);
  });

  testWidgets(
    'codec failure during a line reload is retried once in software',
    (
      tester,
    ) async {
      final actions = <PlaybackRecovery>[];
      final lineReload = Completer<void>();
      final failover =
          PlaybackFailoverController(
              allowSoftware: () => true,
              allowLines: () => true,
              onRecovery: (action) async {
                actions.add(action);
                if (action == .nextLine) await lineReload.future;
              },
            )
            ..reset(1, 2)
            ..setActive(true)
            ..sourceFailed()
            ..error('Could not open codec')
            ..error('Hardware decoder initialization failed');
      expect(actions, [PlaybackRecovery.nextLine]);
      lineReload.complete();
      await tester.pump();
      failover.error('Could not open codec');
      expect(actions, [PlaybackRecovery.nextLine, PlaybackRecovery.software]);
    },
  );

  testWidgets(
    'an opening error with codec fallback disabled still handles its network error',
    (
      tester,
    ) async {
      final actions = <PlaybackRecovery>[];
      final failover =
          PlaybackFailoverController(
              allowSoftware: () => true,
              allowLines: () => true,
              onRecovery: (action) async => actions.add(action),
            )
            ..reset(1, 2)
            ..setActive(true);
      const openingError = ('Could not open codec: HTTP error 403', false);
      final (event, allowCodecError) = openingError;
      expect(
        PlaybackFailoverController.handles(
          event,
          allowCodecError: allowCodecError,
        ),
        isTrue,
      );
      failover.error(event, allowCodecError: allowCodecError);
      await tester.pump();
      expect(actions, [PlaybackRecovery.nextLine]);
      expect(failover.software, isFalse);
    },
  );

  testWidgets('network errors are coalesced and exhausted is emitted once', (
    tester,
  ) async {
    var elapsed = Duration.zero;
    final actions = <PlaybackRecovery>[];
    final failover =
        PlaybackFailoverController(
            elapsed: () => elapsed,
            allowSoftware: () => true,
            allowLines: () => true,
            cooldown: const Duration(seconds: 8),
            onRecovery: (action) async => actions.add(action),
          )
          ..reset(1, 2)
          ..setActive(true)
          ..error('Failed to open https://cdn.example/v');
    await tester.pump();
    failover
      ..error('HTTP error 403 Forbidden')
      ..error('tcp: ffurl_read returned 1');
    await tester.pump(const Duration(seconds: 7));
    expect(actions, [PlaybackRecovery.nextLine]);
    elapsed += const Duration(seconds: 8);
    await tester.pump(const Duration(seconds: 1));
    failover.error('HTTP error 403 Forbidden');
    expect(actions, [PlaybackRecovery.nextLine, PlaybackRecovery.exhausted]);
  });

  testWidgets(
    'short buffer cycles and ongoing playback keep the current line',
    (
      tester,
    ) async {
      final clock = tester.binding.clock;
      final started = clock.now();
      final actions = <PlaybackRecovery>[];
      final failover =
          PlaybackFailoverController(
              elapsed: () => clock.now().difference(started),
              allowSoftware: () => false,
              allowLines: () => true,
              onRecovery: (action) async => actions.add(action),
            )
            ..reset('video', 3)
            ..setActive(true);
      for (var i = 0; i < 4; i++) {
        failover.bufferingChanged(true);
        await tester.pump(const Duration(milliseconds: 650));
        failover
          ..bufferingChanged(false)
          ..advancing();
      }
      failover.bufferingChanged(true);
      await tester.pump(const Duration(seconds: 4));
      failover.advancing();
      await tester.pump(const Duration(seconds: 5));
      expect(actions, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      expect(actions, [PlaybackRecovery.nextLine]);
      failover.setActive(false);
    },
  );

  testWidgets('a read warning cannot reopen a stream while it advances', (
    tester,
  ) async {
    final actions = <PlaybackRecovery>[];
    final failover =
        PlaybackFailoverController(
            allowSoftware: () => false,
            allowLines: () => true,
            onRecovery: (action) async => actions.add(action),
          )
          ..reset('video', 3)
          ..setActive(true)
          ..advancing();

    for (final warning in ['tcp: ffurl_read returned -110', 'HTTP error 503']) {
      failover.error(warning);
      await tester.pump(const Duration(milliseconds: 1500));
      failover.advancing();
      await tester.pump(const Duration(seconds: 3));
    }
    failover.error('tcp: ffurl_read returned 1');
    await tester.pump(const Duration(seconds: 3));
    expect(actions, isEmpty);
    failover.error('connection timed out');
    await tester.pump(const Duration(seconds: 2));
    expect(actions, [PlaybackRecovery.nextLine]);
  });

  testWidgets('single-line buffering does not report exhaustion', (
    tester,
  ) async {
    final actions = <PlaybackRecovery>[];
    final failover =
        PlaybackFailoverController(
            allowSoftware: () => false,
            allowLines: () => true,
            onRecovery: (action) async => actions.add(action),
          )
          ..reset('video', 1)
          ..setActive(true)
          ..bufferingChanged(true);
    await tester.pump(const Duration(seconds: 10));
    expect(actions, isEmpty);
    failover.sourceFailed();
    expect(actions, [PlaybackRecovery.exhausted]);
  });
}
