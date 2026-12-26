import 'package:app_constants/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:tabbed_home/screens/components/flipping_avatar.dart';
import 'package:tabbed_home/screens/components/profile/profile_models.dart';
import 'package:tabbed_home/screens/components/profile/profile_widgets.dart';
import 'package:verdelia_core/app/AppUser.dart';
import 'package:verdelia_localizations/gen_l10n/app_localizations.dart';

class ProfileCoverHeader extends StatelessWidget {
  final AppUser user;
  final bool isOwner;
  final AppLocalizations l10n;

  const ProfileCoverHeader({
    super.key,
    required this.user,
    required this.isOwner,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fullName = user.displayName;
    final avatarSize =
        (MediaQuery.sizeOf(context).width * 0.28).clamp(84.0, 140.0);
    const buttonOverhang = 18.0;
    final avatarBox = avatarSize * 2 + buttonOverhang;
    const coverHeight = 180.0;
    const avatarDrop = 8.0;

    final showBack = !isOwner;
    final topInset = MediaQuery.paddingOf(context).top;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= Breakpoint.medium;
        final rowTop = coverHeight - (avatarBox / 2 - avatarDrop);
        final totalCoverHeight = coverHeight + topInset;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: -topInset,
              left: 0,
              right: 0,
              height: totalCoverHeight,
              child: _CoverBand(colors: cs),
            ),
            Padding(
              padding: EdgeInsets.only(top: rowTop),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: isWide
                    ? _WideIdentityRow(
                        user: user,
                        isOwner: isOwner,
                        l10n: l10n,
                        avatarSize: avatarSize,
                        avatarBox: avatarBox,
                        buttonOverhang: buttonOverhang,
                        fullName: fullName,
                      )
                    : _NarrowIdentityRow(
                        user: user,
                        isOwner: isOwner,
                        l10n: l10n,
                        avatarSize: avatarSize,
                        avatarBox: avatarBox,
                        buttonOverhang: buttonOverhang,
                        fullName: fullName,
                      ),
              ),
            ),
            if (showBack)
              Positioned(
                top: 0,
                left: 0,
                child: Padding(
                  padding: EdgeInsets.only(top: topInset + 8, left: 8),
                  child: _BackButton(onTap: () => _handleBack(context)),
                ),
              ),
          ],
        );
      },
    );
  }

  void _handleBack(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.home,
        (route) => false,
      );
    }
  }
}

class _BackButton extends StatelessWidget {
  final VoidCallback onTap;
  const _BackButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withOpacity(0.35),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: const SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            Icons.arrow_back_rounded,
            color: Colors.white,
            size: 22,
          ),
        ),
      ),
    );
  }
}

class _CoverBand extends StatelessWidget {
  final ColorScheme colors;
  const _CoverBand({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                colors.primary.withOpacity(0.85),
                colors.primary.withOpacity(0.55),
                colors.tertiary.withOpacity(0.45),
              ],
              stops: const [0.0, 0.55, 1.0],
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _DotPatternPainter(
                color: Colors.white.withOpacity(0.06),
                spacing: 22,
                radius: 1.4,
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 60,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.10),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DotPatternPainter extends CustomPainter {
  final Color color;
  final double spacing;
  final double radius;

  _DotPatternPainter({
    required this.color,
    this.spacing = 24,
    this.radius = 1.5,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (double x = 0; x < size.width; x += spacing) {
      for (double y = 0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotPatternPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.spacing != spacing ||
        oldDelegate.radius != radius;
  }
}

class _WideIdentityRow extends StatelessWidget {
  final AppUser user;
  final bool isOwner;
  final AppLocalizations l10n;
  final double avatarSize;
  final double avatarBox;
  final double buttonOverhang;
  final String fullName;

  const _WideIdentityRow({
    required this.user,
    required this.isOwner,
    required this.l10n,
    required this.avatarSize,
    required this.avatarBox,
    required this.buttonOverhang,
    required this.fullName,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _Avatar(
          user: user,
          avatarSize: avatarSize,
          avatarBox: avatarBox,
          buttonOverhang: buttonOverhang,
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  fullName.isEmpty ? '—' : fullName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    color: cs.onSurface,
                    height: 1.1,
                  ),
                ),
                if ((user.appUserName ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    '@${user.appUserName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                IdentityBadgesRow(user: user, l10n: l10n),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
      ],
    );
  }
}

class _NarrowIdentityRow extends StatelessWidget {
  final AppUser user;
  final bool isOwner;
  final AppLocalizations l10n;
  final double avatarSize;
  final double avatarBox;
  final double buttonOverhang;
  final String fullName;

  const _NarrowIdentityRow({
    required this.user,
    required this.isOwner,
    required this.l10n,
    required this.avatarSize,
    required this.avatarBox,
    required this.buttonOverhang,
    required this.fullName,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Column(
      children: [
        _Avatar(
          user: user,
          avatarSize: avatarSize,
          avatarBox: avatarBox,
          buttonOverhang: buttonOverhang,
        ),
        const SizedBox(height: 14),
        Text(
          fullName.isEmpty ? '—' : fullName,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: cs.onSurface,
            height: 1.15,
          ),
        ),
        if ((user.appUserName ?? '').isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            '@${user.appUserName}',
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 12),
        IdentityBadgesRow(user: user, l10n: l10n),
      ],
    );
  }
}

class _Avatar extends StatelessWidget {
  final AppUser user;
  final double avatarSize;
  final double avatarBox;
  final double buttonOverhang;

  const _Avatar({
    required this.user,
    required this.avatarSize,
    required this.avatarBox,
    required this.buttonOverhang,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return SizedBox(
      width: avatarBox,
      height: avatarBox,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            top: 0,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cs.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.18),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [cs.primary, cs.tertiary],
                  ),
                ),
                child: FlippingAvatar(
                  imageUrl: user.appUserImageUrl ?? '',
                  qrData: 'user:${user.idAppUser ?? 0}',
                  size: avatarSize,
                  borderColor: cs.surface,
                  backgroundColor: cs.surfaceVariant,
                ),
              ),
            ),
          ),
          if (user.verifiedAppUser != null)
            Positioned(
              right: buttonOverhang + 4,
              top: 4,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: user.isVerified ? Colors.green : Colors.grey,
                  shape: BoxShape.circle,
                  border: Border.all(color: cs.surface, width: 3),
                ),
                child: user.isVerified
                    ? Icon(
                        Icons.check_rounded,
                        size: 12,
                        color: cs.surface,
                      )
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}
