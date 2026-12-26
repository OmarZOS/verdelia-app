import 'dart:convert';

import 'package:app_constants/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:tabbed_home/screens/components/profile/profile_models.dart';
import 'package:verdelia_core/app/AppUser.dart';
import 'package:verdelia_core/app/finance/Subscription.dart';
import 'package:verdelia_localizations/gen_l10n/app_localizations.dart';
import 'package:event/user_change_notifier.dart';

// ══════════════════════════════════════════════════════════════════
// Loading state
// ══════════════════════════════════════════════════════════════════

class LoadingState extends StatelessWidget {
  const LoadingState({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: cs.primary,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            AppLocalizations.of(context)?.loading ?? 'Loading…',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// Tab bar delegate (pinned header)
// ══════════════════════════════════════════════════════════════════

class ProfileTabBarDelegate extends SliverPersistentHeaderDelegate {
  final TabController controller;
  final AppLocalizations l10n;
  final ColorScheme colors;

  ProfileTabBarDelegate({
    required this.controller,
    required this.l10n,
    required this.colors,
  });

  @override
  double get minExtent => 52;
  @override
  double get maxExtent => 52;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final theme = Theme.of(context);
    return Container(
      color: colors.surface,
      child: Column(
        children: [
          TabBar(
            controller: controller,
            labelColor: colors.primary,
            unselectedLabelColor: colors.onSurfaceVariant,
            indicatorColor: colors.primary,
            indicatorWeight: 3,
            indicatorSize: TabBarIndicatorSize.tab,
            labelStyle: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
            unselectedLabelStyle: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w500,
            ),
            tabs: [
              Tab(text: l10n.personalInfoText),
              Tab(text: l10n.subscriptionInfoText),
              Tab(text: l10n.accountStatusText),
            ],
          ),
          Divider(
            height: 1,
            thickness: 1,
            color: colors.outlineVariant.withOpacity(0.5),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant ProfileTabBarDelegate oldDelegate) {
    return oldDelegate.controller != controller ||
        oldDelegate.l10n != l10n ||
        oldDelegate.colors != colors;
  }
}

// ══════════════════════════════════════════════════════════════════
// Compact body
// ══════════════════════════════════════════════════════════════════

class ProfileCompactBody extends StatelessWidget {
  final TabController tabController;
  final List<Widget> personal;
  final List<Widget> business;
  final List<Widget> account;
  final Widget? preferences;
  final double bottomPadding;

  const ProfileCompactBody({
    super.key,
    required this.tabController,
    required this.personal,
    required this.business,
    required this.account,
    required this.preferences,
    required this.bottomPadding,
  });

  @override
  Widget build(BuildContext context) {
    return TabBarView(
      controller: tabController,
      children: [
        _TabScroll(sections: personal, bottomPadding: bottomPadding),
        _TabScroll(
          sections: business,
          trailing: preferences,
          bottomPadding: bottomPadding,
        ),
        _TabScroll(sections: account, bottomPadding: bottomPadding),
      ],
    );
  }
}

class _TabScroll extends StatelessWidget {
  final List<Widget> sections;
  final Widget? trailing;
  final double bottomPadding;

  const _TabScroll({
    required this.sections,
    this.trailing,
    required this.bottomPadding,
  });

  @override
  Widget build(BuildContext context) {
    if (sections.isEmpty && trailing == null) {
      return const _EmptyTab();
    }

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(16, 20, 16, bottomPadding),
      children: [
        ...sections,
        if (trailing != null) trailing!,
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// Expanded body
// ══════════════════════════════════════════════════════════════════

class ProfileExpandedBody extends StatelessWidget {
  final TabController tabController;
  final List<Widget> personal;
  final List<Widget> business;
  final List<Widget> account;
  final Widget? preferences;
  final double bottomPadding;

  const ProfileExpandedBody({
    super.key,
    required this.tabController,
    required this.personal,
    required this.business,
    required this.account,
    required this.preferences,
    required this.bottomPadding,
  });

  @override
  Widget build(BuildContext context) {
    return TabBarView(
      controller: tabController,
      children: [
        _CenteredColumn(children: personal, bottomPadding: bottomPadding),
        _CenteredColumn(
          children: [...business, if (preferences != null) preferences!],
          bottomPadding: bottomPadding,
        ),
        _CenteredColumn(children: account, bottomPadding: bottomPadding),
      ],
    );
  }
}

class _CenteredColumn extends StatelessWidget {
  final List<Widget> children;
  final double bottomPadding;

  const _CenteredColumn({
    required this.children,
    required this.bottomPadding,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(24, 24, 24, bottomPadding),
          children: children,
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// Empty tab
// ══════════════════════════════════════════════════════════════════

class _EmptyTab extends StatelessWidget {
  const _EmptyTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 48,
              color: cs.onSurfaceVariant.withOpacity(0.5),
            ),
            const SizedBox(height: 12),
            Text(
              AppLocalizations.of(context)?.noInformationAvailable ??
                  'Nothing to show here yet',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// Status strip
// ══════════════════════════════════════════════════════════════════

class ProfileStatusStrip extends StatelessWidget {
  final AppUser user;
  final Subscription? subscription;
  final AppLocalizations l10n;

  const ProfileStatusStrip({
    super.key,
    required this.user,
    required this.subscription,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[];

    if (subscription != null && user.wallet != null) {
      cards.add(
        _StatusCard(
          icon: Icons.account_balance_wallet_rounded,
          label: l10n.walletBalanceText,
          value:
              '${user.wallet!.walletBalance.toStringAsFixed(2)} ${user.wallet!.walletCurrency}',
          tone: user.wallet!.isActive ? BadgeTone.positive : BadgeTone.neutral,
        ),
      );
    }

    cards.add(
      _StatusCard(
        icon: Icons.bolt_rounded,
        label: l10n.quotaText,
        value: '${user.quota}',
        tone: user.quota > 0 ? BadgeTone.positive : BadgeTone.neutral,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        final perCard = available >= 360 ? (available - 10) / 2 : available;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: cards
              .map(
                (card) => SizedBox(width: perCard, child: card),
              )
              .toList(growable: false),
        );
      },
    );
  }
}

class _StatusCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final BadgeTone tone;

  const _StatusCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final (bg, fg) = tone.colors(cs);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: fg.withOpacity(0.18)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: fg.withOpacity(0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 14, color: fg),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: fg,
                    height: 1.1,
                    letterSpacing: -0.2,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: fg.withOpacity(0.75),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// Sections + entry tiles
// ══════════════════════════════════════════════════════════════════

class EntrySection extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Entry> entries;

  const EntrySection({
    super.key,
    required this.icon,
    required this.title,
    required this.entries,
  });

  static const double _minTileWidth = 210;

  @override
  Widget build(BuildContext context) {
    final filled = entries.where((e) => e.hasValue).toList();
    if (filled.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: Rhythm.sectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(icon: icon, title: title),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = _columnsForWidth(
                constraints.maxWidth,
                itemMinWidth: _minTileWidth,
              );

              if (columns <= 1 || filled.length == 1) {
                return _StackedCard(entries: filled);
              }

              return _GridOfTiles(
                constraints: constraints,
                entries: filled,
                columns: columns,
              );
            },
          ),
        ],
      ),
    );
  }

  int _columnsForWidth(
    double width, {
    required double itemMinWidth,
    double spacing = 10,
  }) {
    if (!width.isFinite || width <= 0) return 1;
    final count = ((width + spacing) / (itemMinWidth + spacing)).floor();
    return count.clamp(1, 4);
  }
}

class SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const SectionHeader({super.key, required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(left: 2),
      child: Row(
        children: [
          Icon(icon, size: 16, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: cs.onSurface,
                letterSpacing: -0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StackedCard extends StatelessWidget {
  final List<Entry> entries;

  const _StackedCard({required this.entries});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final spaced = <Widget>[];
    for (var i = 0; i < entries.length; i++) {
      spaced.add(_EntryTile(entry: entries[i]));
      if (i != entries.length - 1) {
        spaced.add(Divider(
          height: 1,
          thickness: 1,
          indent: 16,
          endIndent: 16,
          color: cs.outlineVariant.withOpacity(0.4),
        ));
      }
    }

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withOpacity(0.35),
        borderRadius: BorderRadius.circular(Rhythm.cardRadius),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: spaced),
      ),
    );
  }
}

class _GridOfTiles extends StatelessWidget {
  final BoxConstraints constraints;
  final List<Entry> entries;
  final int columns;

  const _GridOfTiles({
    required this.constraints,
    required this.entries,
    required this.columns,
  });

  @override
  Widget build(BuildContext context) {
    const spacing = 10.0;
    final totalSpacing = spacing * (columns - 1);
    final tileWidth = (constraints.maxWidth - totalSpacing) / columns;

    return Wrap(
      spacing: spacing,
      runSpacing: spacing,
      children: entries
          .map(
            (entry) => SizedBox(
              width: tileWidth,
              child: _TitledCard(child: _EntryTile(entry: entry)),
            ),
          )
          .toList(growable: false),
    );
  }
}

class _TitledCard extends StatelessWidget {
  final Widget child;

  const _TitledCard({required this.child});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Material(
      color: cs.surfaceContainerHighest.withOpacity(0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Rhythm.cardRadius),
        side: BorderSide(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _EntryTile extends StatelessWidget {
  final Entry entry;

  const _EntryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final display = entry.value!;

    final tile = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(
            entry.icon,
            size: 18,
            color: cs.onSurfaceVariant.withOpacity(0.7),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.4,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  display,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface,
                    height: 1.25,
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
          if (entry.copyable)
            Icon(
              Icons.content_copy_rounded,
              size: 14,
              color: cs.onSurfaceVariant.withOpacity(0.4),
            ),
        ],
      ),
    );

    if (!entry.copyable) return tile;

    return InkWell(
      borderRadius: BorderRadius.circular(Rhythm.cardRadius),
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: display));
        if (!context.mounted) return;
        final l10n = AppLocalizations.of(context)!;
        final label = entry.copyLabel ?? entry.label;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: Theme.of(context).colorScheme.onInverseSurface,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(l10n.copiedToClipboard(label))),
                ],
              ),
              duration: const Duration(milliseconds: 1400),
              behavior: SnackBarBehavior.floating,
              width: 280,
            ),
          );
      },
      child: tile,
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// Preferences
// ══════════════════════════════════════════════════════════════════

class PreferencesSection extends StatelessWidget {
  final AppUser user;
  final AppLocalizations l10n;

  const PreferencesSection({
    super.key,
    required this.user,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final prefs = _decodePreferences(user.appUserPreferences);
    if (prefs.isEmpty) return const SizedBox.shrink();

    final cs = Theme.of(context).colorScheme;
    final rows = <Widget>[];

    void addIfPresent(String key, IconData icon, String label) {
      final v = prefs[key];
      if (v == null) return;
      String display;
      if (v is bool) {
        display = v ? l10n.enabledLabel : l10n.disabledLabel;
      } else {
        display = v.toString();
        if (display.isEmpty) return;
      }
      rows.add(_PrefChip(icon: icon, label: label, value: display));
    }

    addIfPresent('language', Icons.language_outlined, l10n.languageText);
    addIfPresent('timezone', Icons.access_time_outlined, l10n.timezoneText);
    addIfPresent('currency', Icons.attach_money_outlined, l10n.currencyText);
    addIfPresent('theme', Icons.brightness_6_outlined, l10n.themeText);
    addIfPresent(
        'notifications', Icons.notifications_outlined, l10n.notificationsText);
    addIfPresent(
        'date_format', Icons.calendar_month_outlined, l10n.dateFormatText);

    if (rows.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: Rhythm.sectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(
            icon: Icons.tune_outlined,
            title: l10n.preferencesText,
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withOpacity(0.35),
              borderRadius: BorderRadius.circular(Rhythm.cardRadius),
              border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: rows,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _decodePreferences(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      dynamic decoded = jsonDecode(raw);
      if (decoded is String) decoded = jsonDecode(decoded);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return {};
    } catch (_) {
      return {};
    }
  }
}

class _PrefChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _PrefChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: cs.primary),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: cs.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.2,
                ),
                maxLines: 1,
              ),
              Text(
                value,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════
// Badge tone / status badge / identity badges
// ══════════════════════════════════════════════════════════════════

enum BadgeTone { positive, neutral, warning }

extension BadgeToneColors on BadgeTone {
  (Color background, Color foreground) colors(ColorScheme cs) {
    switch (this) {
      case BadgeTone.positive:
        return (
          const Color(0xFF1E8E5A).withOpacity(0.12),
          const Color(0xFF1E8E5A)
        );
      case BadgeTone.warning:
        return (
          const Color(0xFFB26A00).withOpacity(0.12),
          const Color(0xFFB26A00)
        );
      case BadgeTone.neutral:
        return (
          cs.surfaceContainerHighest.withOpacity(0.6),
          cs.onSurfaceVariant
        );
    }
  }
}

class StatusBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final BadgeTone tone;

  const StatusBadge({
    super.key,
    required this.icon,
    required this.label,
    required this.tone,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final (bg, fg) = tone.colors(cs);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: fg.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: theme.textTheme.labelSmall?.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class IdentityBadgesRow extends StatelessWidget {
  final AppUser user;
  final AppLocalizations l10n;

  const IdentityBadgesRow({
    super.key,
    required this.user,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (user.verifiedAppUser != null)
          StatusBadge(
            icon: user.isVerified ? Icons.verified_rounded : Icons.help_outline,
            label: _verificationLabel(user.verifiedAppUser!),
            tone: user.isVerified ? BadgeTone.positive : BadgeTone.neutral,
          ),
        StatusBadge(
          icon: Icons.workspace_premium_outlined,
          label: _userTypeLabel(user.appUserType),
          tone: BadgeTone.neutral,
        ),
      ],
    );
  }

  String _verificationLabel(VerifiedAppUser status) {
    switch (status) {
      case VerifiedAppUser.verified:
        return l10n.verifiedLabel;
      case VerifiedAppUser.unverified:
        return l10n.unverifiedLabel;
      case VerifiedAppUser.unknown:
        return l10n.unknownLabel;
    }
  }

  String _userTypeLabel(AppUserType? type) {
    switch (type) {
      case AppUserType.customer:
        return l10n.customer;
      case AppUserType.provider:
        return l10n.provider;
      case AppUserType.guest:
      default:
        return l10n.guest;
    }
  }
}

// ══════════════════════════════════════════════════════════════════
// Upgrade plan FAB
// ══════════════════════════════════════════════════════════════════

class UpgradePlanFab extends StatelessWidget {
  const UpgradePlanFab({super.key});

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context)!;

    return Consumer<AppUserNotifier>(
      builder: (context, notifier, _) {
        final hasPaidSubscription = _hasPaidSubscription(notifier);

        final label =
            hasPaidSubscription ? loc.managePlanFab : loc.choosePlanFab;

        final icon = hasPaidSubscription
            ? Icons.workspace_premium_rounded
            : Icons.rocket_launch_rounded;

        final route = hasPaidSubscription
            ? AppRoutes.manageSubscription
            : AppRoutes.plans;

        return FloatingActionButton.extended(
          heroTag: 'profile_upgrade_plan_fab',
          onPressed: () => _open(context, route),
          icon: Icon(icon, size: 20),
          label: Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
            maxLines: 1,
            softWrap: false,
          ),
          tooltip: label,
        );
      },
    );
  }

  bool _hasPaidSubscription(AppUserNotifier notifier) {
    if (!notifier.isSubscriptionActive) return false;

    final sub = notifier.subscription;
    if (sub == null) return false;

    final planId = sub.subscriptionPlanId;
    if (planId == null) return false;

    final plan = notifier.planById(planId);
    if (plan == null) return false;

    return plan.isPaid;
  }

  Future<void> _open(BuildContext context, String route) async {
    HapticFeedback.selectionClick();
    final navigator = Navigator.of(context);

    final changed = await navigator.pushNamed(route);

    if (changed == true && context.mounted) {
      final loc = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(loc.planUpdatedConfirmation),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            margin: const EdgeInsets.all(12),
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }
}
