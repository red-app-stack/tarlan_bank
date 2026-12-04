import 'dart:math' as math show Random;

import 'package:flutter_riverpod/flutter_riverpod.dart'
    show Notifier, NotifierProvider;

class MeshSeedState {
  final int seed;
  final int
  version; // increments on every refresh so snackbar fires even if seed repeats

  const MeshSeedState({required this.seed, required this.version});
}

class MeshSeedNotifier extends Notifier<MeshSeedState> {
  final _rng = math.Random();

  @override
  MeshSeedState build() => MeshSeedState(seed: _rng.nextInt(1000), version: 0);

  int regenerate() {
    final nextSeed = _rng.nextInt(1000);
    state = MeshSeedState(seed: nextSeed, version: state.version + 1);
    return nextSeed;
  }
}

final meshSeedProvider = NotifierProvider<MeshSeedNotifier, MeshSeedState>(
  MeshSeedNotifier.new,
);
