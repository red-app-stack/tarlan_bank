import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart'
    show LiquidGlassFlex, LiquidGlassLens, LiquidGlassShape, LiquidGlassTouch;
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/core/errors/app_failure.dart';
import 'package:tarlan_bank/core/theme/glass_settings.dart';
import 'package:tarlan_bank/core/utils/formatters.dart';
import 'package:tarlan_bank/core/widgets/app_icons.dart';
import 'package:tarlan_bank/core/widgets/app_snack_bar.dart';
import 'package:tarlan_bank/core/widgets/cached_user_avatar.dart';
import 'package:tarlan_bank/core/widgets/liquid_motion.dart' show LiquidPress;
import 'package:tarlan_bank/features/auth/providers/auth_providers.dart'
    show userProfileProvider;
import 'package:tarlan_bank/features/auth/providers/profile_picture_provider.dart';
import 'package:tarlan_bank/l10n/app_localizations.dart';

/// The server rejects anything larger; fail before spending the upload.
const int maxProfilePictureBytes = 5 * 1024 * 1024;

/// Picks one image from the gallery. Camera/photo-picker UI is owned by the
/// platform, so no permission handling lives here (image_picker 1.x).
Future<File?> pickProfilePicture() async {
  final XFile? picked = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    imageQuality: 90,
    maxWidth: 1600,
    maxHeight: 1600,
  );
  if (picked == null) return null;
  final bytes = await picked.readAsBytes();
  if (bytes.lengthInBytes > maxProfilePictureBytes) {
    throw const ValidationFailure('Profile photo exceeds 5 MB');
  }
  return File(picked.path);
}

/// Drops both the disk file and the in-memory entry for a photo URL, so a
/// replaced/removed picture is never served from cache on the next build.
Future<void> evictProfilePictureCache(String url) async {
  if (url.trim().isEmpty) return;
  await CachedNetworkImage.evictFromCache(url);
}

/// The single profile-photo control used by registration, profile completion
/// and the profile screen. [CachedUserAvatar] stays the image-loading core;
/// this widget only chooses the artwork, the size and the edit affordance.
///
/// * No photo and no local file -> the `AppIcons.add` SVG placeholder.
/// * A photo (remote or freshly picked) -> the cached image with a small
///   liquid-glass edit button in the corner.
/// * [onTap] set -> a tap only calls it. Registration uses this to pick a file
///   locally and upload it after the account exists.
/// * [editable] false -> display only, no edit button and no upload.
class ProfilePictureAvatar extends ConsumerStatefulWidget {
  const ProfilePictureAvatar({
    super.key,
    required this.photoUrl,
    required this.fullName,
    this.size = 96,
    this.localFile,
    this.previousUrl = '',
    this.onTap,
    this.onUploaded,
    this.editable = true,
  });

  /// Current Firestore URL. Empty means "no picture yet".
  final String photoUrl;

  /// Used for initials when a cached image fails to decode.
  final String fullName;

  final double size;

  /// Locally picked file awaiting upload (registration flow).
  final File? localFile;

  /// Explicit previous URL; falls back to [photoUrl] when empty.
  final String previousUrl;

  /// Overrides the built-in pick + upload on a whole-avatar tap.
  final VoidCallback? onTap;

  final ValueChanged<String>? onUploaded;

  final bool editable;

  @override
  ConsumerState<ProfilePictureAvatar> createState() =>
      _ProfilePictureAvatarState();
}

class _ProfilePictureAvatarState extends ConsumerState<ProfilePictureAvatar> {
  File? _picked;
  String? _uploadedUrl;
  bool _uploading = false;

  Future<void> _pickAndUpload() async {
    final l = AppLocalizations.of(context);
    File file;
    try {
      final picked = await pickProfilePicture();
      if (picked == null) return;
      file = picked;
    } on AppFailure {
      _failed(l);
      return;
    } catch (_) {
      _failed(l);
      return;
    }
    if (!mounted) return;
    setState(() {
      _picked = file;
      _uploading = true;
    });

    try {
      final previous = widget.previousUrl.trim().isNotEmpty
          ? widget.previousUrl
          : widget.photoUrl;
      final url = await ref
          .read(profilePictureServiceProvider)
          .upload(file, previousUrl: previous);
      await evictProfilePictureCache(url);
      if (!mounted) return;
      setState(() {
        _uploadedUrl = url;
        _picked = null;
      });
      ref.invalidate(userProfileProvider);
      widget.onUploaded?.call(url);
      showAppSnackBar(context, message: l.profilePictureUpdated);
    } on AppFailure {
      if (!mounted) return;
      setState(() => _picked = null);
      _failed(l);
    } catch (_) {
      if (!mounted) return;
      setState(() => _picked = null);
      _failed(l);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _failed(AppLocalizations l) {
    if (!mounted) return;
    showAppSnackBar(context, message: l.profilePictureFailed, title: l.error);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context);
    final cs = theme.colorScheme;
    final size = widget.size;
    final url = _uploadedUrl ?? widget.photoUrl;
    final file = _picked ?? widget.localFile;
    final hasPhoto = file != null || url.trim().isNotEmpty;
    final canEdit = widget.editable;

    Widget image() {
      if (file != null) {
        return ClipOval(
          child: Image.file(file, width: size, height: size, fit: BoxFit.cover),
        );
      }
      if (url.trim().isNotEmpty) {
        return CachedUserAvatar(
          imageUrl: url,
          initials: getInitials(widget.fullName),
          size: size,
          backgroundColor: cs.primary.withValues(alpha: 0.1),
          foregroundColor: cs.primary,
        );
      }
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: cs.primaryContainer,
          shape: BoxShape.circle,
        ),
        alignment: Alignment.center,
        child: AppIcons.svg(
          AppIcons.add,
          size: size * 0.34,
          color: cs.onPrimaryContainer,
        ),
      );
    }

    final avatar = SizedBox(
      width: size,
      height: size,
      child: canEdit
          ? LiquidPress(
              semanticLabel: hasPhoto
                  ? l.profilePictureEdit
                  : l.profilePictureAdd,
              onTap: widget.onTap ?? _pickAndUpload,
              child: image(),
            )
          : image(),
    );

    final double badgeSize = size * 0.34;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        if (canEdit && hasPhoto && !_uploading)
          Positioned(
            right: 0,
            bottom: 0,
            // Mirrors _notificationsButton in shell_top_bar.dart: a circular
            // glass lens with a flexing touch, so the ripple is not hidden.
            child: SizedBox(
              width: badgeSize,
              height: badgeSize,
              child: LiquidGlassLens(
                style: themedGlassStyle(
                  theme,
                  shape: LiquidGlassShape.roundedRectangle(
                    cornerRadius: badgeSize / 2,
                  ),
                  accent: cs.secondaryContainer,
                ),
                touch: const LiquidGlassTouch.flexing(LiquidGlassFlex()),
                child: Tooltip(
                  message: l.profilePictureEdit,
                  child: Semantics(
                    button: true,
                    label: l.profilePictureEdit,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onTap ?? _pickAndUpload,
                      child: Center(
                        child: AppIcons.svg(
                          AppIcons.edit,
                          size: badgeSize * 0.5,
                          color: cs.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        if (_uploading)
          Positioned.fill(
            child: ClipOval(
              child: Container(
                color: Colors.black26,
                alignment: Alignment.center,
                child: SizedBox(
                  width: size * 0.4,
                  height: size * 0.4,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: cs.onPrimary,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
