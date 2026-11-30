import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:tarlan_bank/app/providers/service_providers.dart';

import 'package:tarlan_bank/features/auth/data/profile_picture_service.dart';

/// Server profile-photo endpoint. Same swap point as the other Dio-backed
/// repositories: tests override this provider instead of the network.
final profilePictureServiceProvider = Provider<ProfilePictureService>(
  (ref) => ProfilePictureService(dioManager: ref.watch(dioManagerProvider)),
);
