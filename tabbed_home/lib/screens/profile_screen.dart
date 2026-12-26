import 'package:decimal/decimal.dart';
import 'package:event/preferenceChangeNotifier.dart';
import 'package:event/user_change_notifier.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tabbed_home/screens/components/profile/profile_cover_header.dart';
import 'package:tabbed_home/screens/components/profile/profile_models.dart';
import 'package:tabbed_home/screens/components/profile/profile_widgets.dart';
import 'package:tabbed_home/screens/components/profile_wallet_card.dart';
import 'package:ui/components/gender/gender_widgets.dart';
import 'package:ui/components/payment_dtos.dart';
import 'package:verdelia_core/app/AppUser.dart';
import 'package:verdelia_core/app/finance/Plan.dart';
import 'package:verdelia_core/app/finance/Subscription.dart';
import 'package:verdelia_localizations/gen_l10n/app_localizations.dart';

import 'package:intl/intl.dart';

typedef _ProfileSections = ({
  List<Widget> personal,
  List<Widget> business,
  List<Widget> account,
  Widget? preferences,
});

class ProfileScreen extends StatefulWidget {
  final ProfileMode mode;
  final AppUser? user;

  const ProfileScreen({
    super.key,
    this.mode = ProfileMode.owner,
    this.user,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  bool get _isOwner => widget.mode == ProfileMode.owner;

  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.user == null && _isOwner) {
      return Scaffold(
        floatingActionButton: const UpgradePlanFab(),
        body: SafeArea(
          top: true,
          bottom: true,
          child: Consumer<AppUserNotifier>(
            builder: (context, notifier, _) {
              final user = notifier.appUser;
              if (user is! AppUser) {
                return const LoadingState();
              }
              return _buildBody(context, user, notifier);
            },
          ),
        ),
      );
    }

    final user = widget.user;
    if (user == null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Text(AppLocalizations.of(context)?.noUserToDisplay ?? '—'),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        top: true,
        bottom: true,
        child: _buildBody(context, user, null),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    AppUser user,
    AppUserNotifier? notifier,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final locale =
        context.read<LocaleProvider>().locale?.toLanguageTag() ?? 'en';
    final cs = Theme.of(context).colorScheme;

    final Subscription? subscription =
        user.subscription ?? notifier?.subscription;

    Plan? plan;
    final planId = subscription?.subscriptionPlanId;
    if (planId != null && planId > 0) {
      plan = notifier?.planById(planId);
    }

    if (_isOwner && plan == null && planId != null && planId > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        notifier?.fetchPlans();
      });
    }

    final sections = _buildSections(
      user: user,
      l10n: l10n,
      locale: locale,
      subscription: subscription,
      plan: plan,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final isExpanded = constraints.maxWidth >= Breakpoint.expanded;

        return CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: ProfileCoverHeader(
                user: user,
                isOwner: _isOwner,
                l10n: l10n,
              ),
            ),
            if (_isOwner)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: ProfileStatusStrip(
                    user: user,
                    subscription: subscription,
                    l10n: l10n,
                  ),
                ),
              ),
            SliverPersistentHeader(
              pinned: true,
              delegate: ProfileTabBarDelegate(
                controller: _tabController,
                l10n: l10n,
                colors: cs,
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: true,
              child: isExpanded
                  ? ProfileExpandedBody(
                      tabController: _tabController,
                      personal: sections.personal,
                      business: sections.business,
                      account: sections.account,
                      preferences: sections.preferences,
                      bottomPadding: _isOwner ? 96 : 32,
                    )
                  : ProfileCompactBody(
                      tabController: _tabController,
                      personal: sections.personal,
                      business: sections.business,
                      account: sections.account,
                      preferences: sections.preferences,
                      bottomPadding: _isOwner ? 96 : 32,
                    ),
            ),
          ],
        );
      },
    );
  }

  _ProfileSections _buildSections({
    required AppUser user,
    required AppLocalizations l10n,
    required String locale,
    required Subscription? subscription,
    required Plan? plan,
  }) {
    final personal = <Widget>[
      EntrySection(
        icon: Icons.person_pin_outlined,
        title: l10n.personalInfoText,
        entries: _personalEntries(user, l10n, locale),
      ),
      if (_isOwner && _hasContact(user))
        EntrySection(
          icon: Icons.contact_page_outlined,
          title: l10n.contactInfoText,
          entries: _contactEntries(user, l10n),
        ),
      if (_isOwner && _hasLocation(user))
        EntrySection(
          icon: Icons.place_outlined,
          title: l10n.locationInfoText,
          entries: _locationEntries(user, l10n),
        ),
    ];

    final business = <Widget>[
      if (_isOwner && subscription != null)
        EntrySection(
          icon: Icons.workspace_premium_outlined,
          title: l10n.subscriptionInfoText,
          entries: _subscriptionEntries(subscription, plan, l10n),
        ),
      if (_isOwner && user.hasInlinedWallet) ...[
        SectionHeader(
          icon: Icons.account_balance_wallet_outlined,
          title: l10n.walletSectionText,
        ),
        const SizedBox(height: 10),
        ProfileWalletCard(
          wallet: _toWalletAccount(user.wallet!),
          selfPayeeId: user.wallet!.idWallet.toString(),
          onSubmit: _submitPayment,
        ),
        const SizedBox(height: Rhythm.sectionGap),
      ],
    ];

    final account = <Widget>[
      if (_isOwner)
        EntrySection(
          icon: Icons.shield_outlined,
          title: l10n.accountStatusText,
          entries: _accountEntries(user, l10n, locale),
        ),
    ];

    return (
      personal: personal,
      business: business,
      account: account,
      preferences: _isOwner ? PreferencesSection(user: user, l10n: l10n) : null,
    );
  }

  // ==================== Entry builders ====================

  bool _hasContact(AppUser user) {
    return (user.personPhone ?? '').isNotEmpty ||
        (user.personEmail ?? '').isNotEmpty;
  }

  Future<String?> _submitPayment(
    Decimal amount,
    String method,
    String notes,
  ) async {
    return null;
  }

  bool _hasLocation(AppUser user) {
    return (user.locationName ?? '').isNotEmpty ||
        (user.addressStreet ?? '').isNotEmpty ||
        (user.addressCity ?? '').isNotEmpty ||
        (user.addressCountry ?? '').isNotEmpty ||
        (user.locationLatitude ?? 0) != 0 ||
        (user.locationLongitude ?? 0) != 0;
  }

  List<Entry> _personalEntries(
    AppUser user,
    AppLocalizations l10n,
    String locale,
  ) {
    final genderLabel = user.personGender.isKnown
        ? localizedGenderLabel(l10n, user.personGender)
        : null;

    return [
      Entry(
        icon: Icons.badge_outlined,
        label: l10n.firstNameText,
        value: user.personFirstName,
      ),
      Entry(
        icon: Icons.badge_outlined,
        label: l10n.lastNameText,
        value: user.personLastName,
      ),
      Entry(
        icon: Icons.cake_outlined,
        label: l10n.birthdayText,
        value: _formatDateOnly(user.personBirthDate, locale),
      ),
      Entry(
        icon: Icons.wc_outlined,
        label: l10n.genderText,
        value: genderLabel,
      ),
      Entry(
        icon: Icons.bloodtype_outlined,
        label: l10n.bloodTypeText,
        value: user.bloodType,
      ),
    ];
  }

  List<Entry> _contactEntries(AppUser user, AppLocalizations l10n) {
    return [
      Entry(
        icon: Icons.phone_outlined,
        label: l10n.phoneText,
        value: user.personPhone,
        copyable: true,
        copyLabel: l10n.phoneText,
      ),
      Entry(
        icon: Icons.email_outlined,
        label: l10n.emailText,
        value: user.personEmail,
        copyable: true,
        copyLabel: l10n.emailText,
      ),
    ];
  }

  List<Entry> _locationEntries(AppUser user, AppLocalizations l10n) {
    final coords = _formatCoordinates(
      user.locationLatitude,
      user.locationLongitude,
    );

    return [
      Entry(
        icon: Icons.label_outline,
        label: l10n.locationNameText,
        value: user.locationName,
      ),
      Entry(
        icon: Icons.signpost_outlined,
        label: l10n.streetText,
        value: user.addressStreet,
      ),
      Entry(
        icon: Icons.location_city_outlined,
        label: l10n.cityText,
        value: user.addressCity,
      ),
      Entry(
        icon: Icons.markunread_mailbox_outlined,
        label: l10n.postalCodeText,
        value: user.addressPostalCode,
      ),
      Entry(
        icon: Icons.public_outlined,
        label: l10n.countryText,
        value: user.addressCountry,
      ),
      Entry(
        icon: Icons.my_location_outlined,
        label: l10n.coordinatesText,
        value: coords,
        copyable: true,
        copyLabel: l10n.coordinatesText,
      ),
    ];
  }

  List<Entry> _subscriptionEntries(
    Subscription sub,
    Plan? plan,
    AppLocalizations l10n,
  ) {
    return [
      if (plan != null && plan.planName.isNotEmpty)
        Entry(
          icon: Icons.card_membership_outlined,
          label: l10n.subscriptionPlanText,
          value: plan.planName,
        ),
      if (plan != null)
        Entry(
          icon: Icons.payments_outlined,
          label: l10n.subscriptionPriceText,
          value: '${plan.planPrice.toStringAsFixed(2)} ${l10n.currencySymbol}',
        ),
      if (plan != null)
        Entry(
          icon: Icons.repeat_outlined,
          label: l10n.billingCycleText,
          value: _formatBillingCycle(l10n, plan.billingCycle),
        ),
      Entry(
        icon: Icons.speed_outlined,
        label: l10n.subscriptionQuotaText,
        value: sub.subscriptionQuota?.toString(),
      ),
      Entry(
        icon: Icons.event_outlined,
        label: l10n.subscriptionExpiryText,
        value: sub.subscriptionExpiry == null
            ? l10n.subscriptionNeverExpiresLabel
            : _formatDateTime(context, sub.subscriptionExpiry!),
      ),
      Entry(
        icon: Icons.event_available_outlined,
        label: l10n.subscriptionCreatedText,
        value: _formatDateTime(context, sub.subscriptionCreatedAt),
      ),
      Entry(
        icon: Icons.check_circle_outline,
        label: l10n.subscriptionStatusText,
        value: sub.isActive
            ? l10n.subscriptionActiveLabel
            : l10n.subscriptionInactiveLabel,
      ),
    ];
  }

  List<Entry> _accountEntries(
    AppUser user,
    AppLocalizations l10n,
    String locale,
  ) {
    return [
      if (user.appUserLoginOption != null)
        Entry(
          icon: user.appUserLoginOption == LoginOption.google
              ? Icons.g_mobiledata
              : Icons.lock_outline,
          label: l10n.loginMethodText,
          value: _formatLoginOption(l10n, user.appUserLoginOption!),
        ),
      Entry(
        icon: Icons.timer_outlined,
        label: l10n.lastActiveText,
        value: _formatDateTime(context, user.appUserLastActive),
      ),
      Entry(
        icon: Icons.calendar_today_outlined,
        label: l10n.accountCreatedText,
        value: _formatDateTime(context, user.appUserCreation),
      ),
      Entry(
        icon: Icons.update_outlined,
        label: l10n.accountUpdatedText,
        value: _formatDateTime(context, user.appUserLastUpdated),
      ),
    ];
  }

  // ==================== Formatters ====================

  String _formatLoginOption(AppLocalizations l10n, LoginOption option) {
    switch (option) {
      case LoginOption.google:
        return l10n.loginOptionGoogle;
      case LoginOption.verdelia:
        return l10n.loginOptionVerdelia;
    }
  }

  String _formatBillingCycle(AppLocalizations l10n, BillingCycle cycle) {
    switch (cycle) {
      case BillingCycle.monthly:
        return l10n.billingCycleMonthly;
      case BillingCycle.semestrial:
        return l10n.billingCycleSemestrial;
      case BillingCycle.yearly:
        return l10n.billingCycleYearly;
      case BillingCycle.lifetime:
        return l10n.billingCycleLifetime;
    }
  }

  String? _formatCoordinates(double? lat, double? lng) {
    if (lat == null || lng == null) return null;
    if (lat == 0.0 && lng == 0.0) return null;
    return '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
  }

  String? _formatDateOnly(String? raw, String locale) {
    if (raw == null || raw.isEmpty) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    return DateFormat.yMd(locale).format(parsed);
  }

  String? _formatDateTime(BuildContext context, DateTime? date) {
    if (date == null) return null;
    final locale =
        context.read<LocaleProvider>().locale?.toLanguageTag() ?? 'en';
    return DateFormat.yMd(locale).add_Hm().format(date.toLocal());
  }
}

WalletAccount _toWalletAccount(Wallet w) => WalletAccount(
      id: w.idWallet.toString(),
      label: w.walletType,
      balance: Decimal.parse(w.walletBalance.toStringAsFixed(2)),
      currency: w.walletCurrency,
      isLocked: !w.isActive,
    );
