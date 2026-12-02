import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tarlan_bank/app/shell/shell_hero.dart';

/// Circular profile image backed by a disk cache: repeated loads (cold starts,
/// shell rebuilds, profile screen) reuse the cached file instead of hitting the
/// network again. Falls back to initials when there is no URL or it fails.
///
/// Pass [heroTag] (usually [ShellHeroTags.avatar]) to make the avatar fly
/// between screens: give the avatar on both screens the same tag. The image
/// lays itself out from the size it is given, so it stays crisp and correctly
/// proportioned while it scales during the flight.
class CachedUserAvatar extends StatelessWidget {
  const CachedUserAvatar({
    super.key,
    required this.imageUrl,
    required this.initials,
    required this.backgroundColor,
    required this.foregroundColor,
    this.size = 44,
    this.heroTag,
  });

  final String imageUrl;
  final String initials;
  final Color backgroundColor;
  final Color foregroundColor;
  final double size;

  /// Shared-element tag; null disables the flight.
  final Object? heroTag;

  /// Shorthand for the user avatar shared by the shell top bar and profile.
  static const Object userHeroTag = ShellHeroTags.avatar;

  @override
  Widget build(BuildContext context) {
    final body = _AvatarBody(
      imageUrl: imageUrl.trim(),
      initials: initials,
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
      size: size,
      dpr: MediaQuery.devicePixelRatioOf(context),
    );
    final tag = heroTag;
    return tag == null ? body : ShellHero(tag: tag, child: body);
  }
}

/// The circle itself. [size] is the resting size; under tighter or larger
/// constraints (a hero flight) everything follows the constraints instead.
class _AvatarBody extends StatelessWidget {
  const _AvatarBody({
    required this.imageUrl,
    required this.initials,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.size,
    required this.dpr,
  });

  final String imageUrl;
  final String initials;
  final Color backgroundColor;
  final Color foregroundColor;
  final double size;
  final double dpr;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = constraints.biggest.shortestSide;
            final placeholder = ColoredBox(
              color: backgroundColor,
              child: Center(
                child: Text(
                  initials,
                  style: TextStyle(
                    color: foregroundColor,
                    fontSize: side * 0.34,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            );
            if (imageUrl.isEmpty) return placeholder;
            return CachedNetworkImage(
              imageUrl: imageUrl,
              width: side,
              height: side,
              fit: BoxFit.cover,
              // Decode at the resting size; flights only scale it.
              memCacheWidth: (size * dpr).round(),
              fadeInDuration: const Duration(milliseconds: 180),
              placeholder: (_, _) => placeholder,
              errorWidget: (_, _, _) => placeholder,
            );
          },
        ),
      ),
    );
  }
}
