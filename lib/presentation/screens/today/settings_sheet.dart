import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/entities/app_remote_config.dart';
import '../../../core/design/bhakti_tokens.dart';
import '../../../core/design/liquid_glass.dart';
import '../../../core/theme/app_fonts.dart';
import '../../../services/aarti_reminder_service.dart';
import '../../providers/aarti_favorites_provider.dart';
import '../../providers/display_prefs_provider.dart';
import '../../providers/remote_config_provider.dart';
import '../../providers/locale_provider.dart';
import '../../providers/nitya_onboarding_providers.dart';
import '../../providers/panchang_provider.dart';
import '../../providers/premium_provider.dart';
import '../../widgets/premium_blurred_gate.dart';
import '../../widgets/request_deity_section.dart';
import '../deferred_screens.dart';
import '../ishta_devta_screen.dart';

String _t(String lang, String mr, String hi, String en) =>
    lang == 'en' ? en : (lang == 'hi' ? hi : mr);

const _ink = Color(0xFF3E2723);
const _muted = Color(0xFF5C534B);
const _rule = Color(0xFFF0E6D8);

/// The settings sheet opened from the gear on Today: language, text size,
/// simple display, reminders, Premium and help. It replaces the old
/// More tab; everything More had is reachable from here.
Future<void> showBhaktiSettingsSheet(BuildContext context) {
  HapticFeedback.lightImpact();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x40201008),
    elevation: 0,
    sheetAnimationStyle: const AnimationStyle(
      duration: Duration(milliseconds: 520),
      curve: Cubic(.2, 1.1, .3, 1),
      reverseDuration: Duration(milliseconds: 280),
    ),
    builder: (_) => const BhaktiSettingsSheet(),
  );
}

class BhaktiSettingsSheet extends ConsumerStatefulWidget {
  const BhaktiSettingsSheet({super.key});

  @override
  ConsumerState<BhaktiSettingsSheet> createState() =>
      _BhaktiSettingsSheetState();
}

class _BhaktiSettingsSheetState extends ConsumerState<BhaktiSettingsSheet> {
  bool _languageOpen = false;

  void _push(Widget Function() screen) {
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.push(MaterialPageRoute(builder: (_) => screen()));
  }

  void _permissionSnack(String lang) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          _t(
            lang,
            'फोन सेटिंग्जमध्ये भक्तिधाराच्या सूचना सुरू करा.',
            'फ़ोन सेटिंग्स में भक्तिधारा के नोटिफिकेशन चालू करें।',
            'Turn on notifications for BhaktiDhara in phone Settings.',
          ),
          style: AppFonts.mukta(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;
    final plain = ref.watch(plainGlassProvider);
    final scale = ref.watch(textScaleProvider);
    final reminders = ref.watch(aartiRemindersProvider);
    final festivalsOn = ref.watch(panchangReminderEnabledProvider);
    final isPremium = ref.watch(isPremiumProvider);
    final paywall = ref.watch(
      featureEnabledProvider(AppRemoteConfig.premiumPaywall),
    );

    Future<void> setReminders(AartiReminderSettings next) async {
      final ok = await ref
          .read(aartiRemindersProvider.notifier)
          .update(
            next,
            lang: lang,
            source: 'settings_sheet',
            aartiId: ref.read(aartiFavoritesProvider).firstOrNull,
          );
      if (!ok) _permissionSnack(lang);
    }

    Future<void> setFestivals(bool on) async {
      final ok = await ref
          .read(panchangReminderEnabledProvider.notifier)
          .setEnabled(
            on,
            lang: lang,
            city: ref.read(selectedPanchangCityProvider),
            source: 'settings_sheet',
          );
      if (!ok) _permissionSnack(lang);
    }

    void stepText(int delta) {
      final i = kTextScaleSteps.indexOf(scale);
      final next = (i < 0 ? 1 : i) + delta;
      if (next < 0 || next >= kTextScaleSteps.length) return;
      HapticFeedback.selectionClick();
      ref.read(textScaleProvider.notifier).set(kTextScaleSteps[next]);
    }

    final languages = const [
      ('mr', 'मराठी'),
      ('hi', 'हिंदी'),
      ('en', 'English'),
    ];
    final currentLanguage = languages
        .firstWhere((l) => l.$1 == lang, orElse: () => languages.first)
        .$2;

    final media = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(top: media.size.height * .08),
      child: LiquidGlass(
        key: const Key('settings-sheet'),
        kind: GlassKind.sheet,
        tone: GlassTone.warm,
        swell: false,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(38)),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 28 + media.padding.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: _ink.withValues(alpha: .25),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _t(lang, 'सेटिंग्ज', 'सेटिंग्स', 'Settings'),
                      style: AppFonts.mukta(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ),
                  LiquidGlass(
                    key: const Key('settings-close'),
                    kind: GlassKind.circle,
                    width: 48,
                    height: 48,
                    semanticsLabel: _t(lang, 'बंद करा', 'बंद करें', 'Close'),
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 24,
                      color: _ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _Group(
                children: [
                  _Row(
                    key: const Key('settings-language'),
                    icon: Icons.language_rounded,
                    iconBg: const Color(0xFFE7EEF7),
                    iconColor: const Color(0xFF2F5E8E),
                    title: _t(lang, 'भाषा', 'भाषा', 'Language'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          currentLanguage,
                          style: AppFonts.mukta(fontSize: 17, color: _muted),
                        ),
                        const SizedBox(width: 6),
                        AnimatedRotation(
                          turns: _languageOpen ? .25 : 0,
                          duration: const Duration(milliseconds: 420),
                          curve: kGlassSpring,
                          child: const Icon(
                            Icons.chevron_right_rounded,
                            color: Color(0xFF8A7F74),
                          ),
                        ),
                      ],
                    ),
                    onTap: () => setState(() => _languageOpen = !_languageOpen),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 420),
                    curve: kGlassSpring,
                    alignment: Alignment.topCenter,
                    child: !_languageOpen
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(70, 0, 12, 8),
                            child: Column(
                              children: [
                                for (final (code, name) in languages)
                                  _LanguageChoice(
                                    key: Key('settings-language-$code'),
                                    name: name,
                                    selected: code == lang,
                                    onTap: () {
                                      selectAppLanguage(ref, Locale(code));
                                      setState(() => _languageOpen = false);
                                    },
                                  ),
                              ],
                            ),
                          ),
                  ),
                  const _Rule(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const _IconTile(
                              icon: Icons.text_fields_rounded,
                              bg: Color(0xFFFDE8DA),
                              color: Color(0xFFB3360E),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                _t(
                                  lang,
                                  'अक्षरांचा आकार',
                                  'अक्षरों का आकार',
                                  'Text size',
                                ),
                                style: _titleStyle,
                              ),
                            ),
                            _StepButton(
                              key: const Key('settings-text-smaller'),
                              icon: Icons.remove_rounded,
                              label: _t(
                                lang,
                                'अक्षरे लहान करा',
                                'अक्षर छोटे करें',
                                'Smaller text',
                              ),
                              left: true,
                              enabled: scale > kTextScaleSteps.first,
                              onTap: () => stepText(-1),
                            ),
                            const SizedBox(width: 2),
                            _StepButton(
                              key: const Key('settings-text-bigger'),
                              icon: Icons.add_rounded,
                              label: _t(
                                lang,
                                'अक्षरे मोठी करा',
                                'अक्षर बड़े करें',
                                'Bigger text',
                              ),
                              left: false,
                              enabled: scale < kTextScaleSteps.last,
                              onTap: () => stepText(1),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'सुखकर्ता दुःखहर्ता वार्ता विघ्नाची',
                          style: AppFonts.tiroDevanagariMarathi(
                            fontSize: 24,
                            height: 1.5,
                            color: _ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const _Rule(),
                  _Row(
                    key: const Key('settings-plain-glass'),
                    icon: Icons.visibility_outlined,
                    iconBg: const Color(0xFFEDE7F5),
                    iconColor: const Color(0xFF5B3E8E),
                    title: _t(lang, 'साधे दिसणे', 'सादा रूप', 'Simple display'),
                    subtitle: _t(
                      lang,
                      'काचेचा परिणाम बंद, जास्त स्पष्ट',
                      'कांच का असर बंद, ज़्यादा साफ़',
                      'Glass effect off, clearer',
                    ),
                    trailing: _GlassSwitch(value: plain),
                    onTap: () =>
                        ref.read(plainGlassProvider.notifier).set(!plain),
                    toggled: plain,
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 18, 6, 8),
                child: Text(
                  _t(lang, 'आठवणी', 'रिमाइंडर', 'Reminders'),
                  style: AppFonts.mukta(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _muted,
                  ),
                ),
              ),
              _Group(
                children: [
                  _Row(
                    key: const Key('settings-reminder-kakad'),
                    icon: Icons.wb_twilight_rounded,
                    iconBg: const Color(0xFFFBF1DC),
                    iconColor: const Color(0xFF8A5A0E),
                    title: _t(lang, 'काकड आरती', 'काकड़ आरती', 'Kakad aarti'),
                    subtitle: _t(
                      lang,
                      'रोज सकाळी 6:00',
                      'रोज़ सुबह 6:00',
                      'Daily at 6:00 AM',
                    ),
                    trailing: _GlassSwitch(value: reminders.kakad),
                    toggled: reminders.kakad,
                    onTap: () => setReminders(
                      reminders.copyWith(kakad: !reminders.kakad),
                    ),
                  ),
                  const _Rule(),
                  _Row(
                    key: const Key('settings-reminder-evening'),
                    icon: Icons.local_fire_department_outlined,
                    iconBg: const Color(0xFFFBEFD5),
                    iconColor: const Color(0xFF8A5A0E),
                    title: _t(
                      lang,
                      'संध्याकाळची आरती',
                      'संध्या आरती',
                      'Evening aarti',
                    ),
                    subtitle: _t(
                      lang,
                      'रोज संध्याकाळी 6:30',
                      'रोज़ शाम 6:30',
                      'Daily at 6:30 PM',
                    ),
                    trailing: _GlassSwitch(value: reminders.evening),
                    toggled: reminders.evening,
                    onTap: () => setReminders(
                      reminders.copyWith(evening: !reminders.evening),
                    ),
                  ),
                  const _Rule(),
                  _Row(
                    key: const Key('settings-reminder-festivals'),
                    icon: Icons.auto_awesome_outlined,
                    iconBg: const Color(0xFFFDE8DA),
                    iconColor: const Color(0xFFB3360E),
                    title: _t(lang, 'सण व व्रत', 'त्योहार व व्रत', 'Festivals'),
                    subtitle: _t(
                      lang,
                      'आदल्या संध्याकाळी 7:00',
                      'एक शाम पहले 7:00',
                      'The evening before, 7:00 PM',
                    ),
                    trailing: _GlassSwitch(value: festivalsOn),
                    toggled: festivalsOn,
                    onTap: () => setFestivals(!festivalsOn),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _Group(
                children: [
                  _Row(
                    key: const Key('settings-ishta'),
                    icon: Icons.favorite_border_rounded,
                    iconBg: const Color(0xFFFDE8DA),
                    iconColor: const Color(0xFFB3360E),
                    title: _t(
                      lang,
                      'माझे इष्ट दैवत',
                      'मेरे इष्ट देव',
                      'My Ishta Devta',
                    ),
                    trailing: const _Chevron(),
                    onTap: () =>
                        _push(() => const IshtaDevtaScreen(changing: true)),
                  ),
                  if (paywall && !isPremium) ...[
                    const _Rule(),
                    _Row(
                      key: const Key('settings-premium'),
                      icon: Icons.workspace_premium_outlined,
                      iconBg: const Color(0xFFFBEFD5),
                      iconColor: const Color(0xFF9A6A12),
                      title: _t(
                        lang,
                        'जाहिराती काढा (प्रीमियम)',
                        'विज्ञापन हटाएं (प्रीमियम)',
                        'Remove ads (Premium)',
                      ),
                      trailing: const _Chevron(),
                      onTap: () {
                        Navigator.of(context).pop();
                        showPremiumPaywallSheet(context, ref, lang);
                      },
                    ),
                  ],
                  const _Rule(),
                  _Row(
                    key: const Key('settings-request-deity'),
                    icon: Icons.add_circle_outline_rounded,
                    iconBg: const Color(0xFFFDE8DA),
                    iconColor: const Color(0xFFB3360E),
                    title: _t(
                      lang,
                      'नवीन देवाची विनंती',
                      'नए देवता का अनुरोध',
                      'Request a deity',
                    ),
                    trailing: const _Chevron(),
                    onTap: () => _push(
                      () => DeferredScreens.requestDeityAarti(
                        initialText: '',
                        initialKind: DeityRequestKind.deity,
                        source: 'settings_sheet',
                      ),
                    ),
                  ),
                  const _Rule(),
                  _Row(
                    key: const Key('settings-more'),
                    icon: Icons.help_outline_rounded,
                    iconBg: BhaktiColors.success.withValues(alpha: .12),
                    iconColor: BhaktiColors.success,
                    title: _t(
                      lang,
                      'मदत, अभिप्राय व अधिक',
                      'मदद, सुझाव व अधिक',
                      'Help, feedback & more',
                    ),
                    trailing: const _Chevron(),
                    onTap: () => _push(DeferredScreens.more),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final _titleStyle = AppFonts.mukta(
  fontSize: 19,
  fontWeight: FontWeight.w600,
  color: _ink,
);

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F5C2814),
            blurRadius: 2,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, color: _rule);
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.bg, required this.color});

  final IconData icon;
  final Color bg;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 24, color: color),
    );
  }
}

class _Chevron extends StatelessWidget {
  const _Chevron();

  @override
  Widget build(BuildContext context) =>
      const Icon(Icons.chevron_right_rounded, color: Color(0xFF8A7F74));
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    this.subtitle,
    required this.trailing,
    required this.onTap,
    this.toggled,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  /// Set for switch rows, so screen readers announce on/off.
  final bool? toggled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: toggled == null,
      toggled: toggled,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: subtitle == null ? 64 : 70),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                _IconTile(icon: icon, bg: iconBg, color: iconColor),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, style: _titleStyle),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          style: AppFonts.mukta(fontSize: 15, color: _muted),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageChoice extends StatelessWidget {
  const _LanguageChoice({
    super.key,
    required this.name,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: AppFonts.mukta(
                    fontSize: 18,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? BhaktiColors.saffronText : _ink,
                  ),
                ),
              ),
              AnimatedScale(
                scale: selected ? 1 : 0,
                duration: const Duration(milliseconds: 380),
                curve: kGlassSpring,
                child: const Icon(
                  Icons.check_rounded,
                  color: BhaktiColors.saffronText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    super.key,
    required this.icon,
    required this.label,
    required this.left,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool left;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.horizontal(
      left: Radius.circular(left ? 14 : 0),
      right: Radius.circular(left ? 0 : 14),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        color: const Color(0xFFF3EBDF),
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: 52,
            height: 46,
            child: Icon(
              icon,
              size: 24,
              color: enabled ? _ink : _ink.withValues(alpha: .3),
            ),
          ),
        ),
      ),
    );
  }
}

/// The canvas's switch: the knob springs across and overshoots a little.
class _GlassSwitch extends StatelessWidget {
  const _GlassSwitch({required this.value});

  final bool value;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: 60,
      height: 36,
      decoration: BoxDecoration(
        color: value ? const Color(0xFF2E8B57) : const Color(0xFFD8CFC4),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: const Duration(milliseconds: 450),
            curve: kGlassSpring,
            top: 3,
            left: value ? 27 : 3,
            child: Container(
              width: 30,
              height: 30,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
