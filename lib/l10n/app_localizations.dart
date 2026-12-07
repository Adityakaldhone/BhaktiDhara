import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_mr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('hi'),
    Locale('mr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'BhaktiDhara'**
  String get appTitle;

  /// No description provided for @appSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Aarti Sangrah'**
  String get appSubtitle;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Stream of devotion, every home, every day'**
  String get appTagline;

  /// No description provided for @clearFilter.
  ///
  /// In en, this message translates to:
  /// **'Clear Filter'**
  String get clearFilter;

  /// No description provided for @noAartiFound.
  ///
  /// In en, this message translates to:
  /// **'No Aarti found for this deity.'**
  String get noAartiFound;

  /// No description provided for @readAndPlay.
  ///
  /// In en, this message translates to:
  /// **'Read & Play'**
  String get readAndPlay;

  /// No description provided for @screenAwake.
  ///
  /// In en, this message translates to:
  /// **'Screen stays awake automatically'**
  String get screenAwake;

  /// No description provided for @playBell.
  ///
  /// In en, this message translates to:
  /// **'Play Bell Sound'**
  String get playBell;

  /// No description provided for @blowConch.
  ///
  /// In en, this message translates to:
  /// **'Blow Conch'**
  String get blowConch;

  /// No description provided for @bellPlayed.
  ///
  /// In en, this message translates to:
  /// **'🔔 Sacred Bell Chimed'**
  String get bellPlayed;

  /// No description provided for @conchBlown.
  ///
  /// In en, this message translates to:
  /// **'🐚 Shankh Naad Blown'**
  String get conchBlown;

  /// No description provided for @loadingError.
  ///
  /// In en, this message translates to:
  /// **'Could not load catalog.\nPlease check your connection.'**
  String get loadingError;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search Aarti, Chalisa, Bhajan...'**
  String get searchHint;

  /// No description provided for @sacredCollection.
  ///
  /// In en, this message translates to:
  /// **'Sacred Collection'**
  String get sacredCollection;

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See All'**
  String get seeAll;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navBhandar.
  ///
  /// In en, this message translates to:
  /// **'Bhandar'**
  String get navBhandar;

  /// No description provided for @navHoroscope.
  ///
  /// In en, this message translates to:
  /// **'Horoscope'**
  String get navHoroscope;

  /// No description provided for @navLanguage.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get navLanguage;

  /// No description provided for @navPanchang.
  ///
  /// In en, this message translates to:
  /// **'Panchang'**
  String get navPanchang;

  /// No description provided for @searchNoResults.
  ///
  /// In en, this message translates to:
  /// **'No Aartis found matching your search.'**
  String get searchNoResults;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @voiceSearch.
  ///
  /// In en, this message translates to:
  /// **'Voice Search'**
  String get voiceSearch;

  /// No description provided for @listening.
  ///
  /// In en, this message translates to:
  /// **'Listening...'**
  String get listening;

  /// No description provided for @speakNow.
  ///
  /// In en, this message translates to:
  /// **'Speak now...'**
  String get speakNow;

  /// No description provided for @speechNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'Voice search is not available on this device'**
  String get speechNotAvailable;

  /// No description provided for @speechError.
  ///
  /// In en, this message translates to:
  /// **'Could not recognize speech. Please try again.'**
  String get speechError;

  /// No description provided for @micPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Microphone permission is required for voice search.'**
  String get micPermissionRequired;

  /// No description provided for @deityGanesha.
  ///
  /// In en, this message translates to:
  /// **'Ganesha'**
  String get deityGanesha;

  /// No description provided for @deityHanuman.
  ///
  /// In en, this message translates to:
  /// **'Hanuman'**
  String get deityHanuman;

  /// No description provided for @deityShiva.
  ///
  /// In en, this message translates to:
  /// **'Shiva'**
  String get deityShiva;

  /// No description provided for @deityDurga.
  ///
  /// In en, this message translates to:
  /// **'Durga'**
  String get deityDurga;

  /// No description provided for @navMandir.
  ///
  /// In en, this message translates to:
  /// **'Mandir'**
  String get navMandir;

  /// No description provided for @navGranth.
  ///
  /// In en, this message translates to:
  /// **'Granth'**
  String get navGranth;

  /// No description provided for @navMore.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get navMore;

  /// No description provided for @moreGranthSubtitle.
  ///
  /// In en, this message translates to:
  /// **'18 Mahapuranas, Bhagavad Gita & sacred scriptures'**
  String get moreGranthSubtitle;

  /// No description provided for @moreKundaliTitle.
  ///
  /// In en, this message translates to:
  /// **'Kundali Chart'**
  String get moreKundaliTitle;

  /// No description provided for @moreKundaliSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your Vedic birth chart from date, time & place of birth'**
  String get moreKundaliSubtitle;

  /// No description provided for @moreGrahanTitle.
  ///
  /// In en, this message translates to:
  /// **'Grahan (Eclipses)'**
  String get moreGrahanTitle;

  /// No description provided for @moreGrahanSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Upcoming solar & lunar eclipses, sutak times & reminders'**
  String get moreGrahanSubtitle;

  /// No description provided for @moreMilanTitle.
  ///
  /// In en, this message translates to:
  /// **'Kundali Milan'**
  String get moreMilanTitle;

  /// No description provided for @moreMilanSubtitle.
  ///
  /// In en, this message translates to:
  /// **'36-guna Ashtakoota matching for marriage & Manglik check'**
  String get moreMilanSubtitle;

  /// No description provided for @bhajanSangrah.
  ///
  /// In en, this message translates to:
  /// **'Bhakti Sangrah'**
  String get bhajanSangrah;

  /// No description provided for @bhajanSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Bhajans, Mantras, Stotras & Chants'**
  String get bhajanSubtitle;

  /// No description provided for @bhajanSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search Bhajan, Mantra, Stotra...'**
  String get bhajanSearchHint;

  /// No description provided for @noBhajanFound.
  ///
  /// In en, this message translates to:
  /// **'No devotionals found matching your search.'**
  String get noBhajanFound;

  /// No description provided for @chooseStateAction.
  ///
  /// In en, this message translates to:
  /// **'Choose your state'**
  String get chooseStateAction;

  /// No description provided for @changeStateAction.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeStateAction;

  /// No description provided for @stateUnknownHint.
  ///
  /// In en, this message translates to:
  /// **'Showing common deities across India'**
  String get stateUnknownHint;

  /// No description provided for @popularInStateHeading.
  ///
  /// In en, this message translates to:
  /// **'Popular in {state}'**
  String popularInStateHeading(String state);

  /// No description provided for @commonAcrossIndiaHeading.
  ///
  /// In en, this message translates to:
  /// **'Common across India'**
  String get commonAcrossIndiaHeading;

  /// No description provided for @nearbyStatesHeading.
  ///
  /// In en, this message translates to:
  /// **'From nearby states'**
  String get nearbyStatesHeading;

  /// No description provided for @browseAllDeitiesHeading.
  ///
  /// In en, this message translates to:
  /// **'All states, saints & local deities'**
  String get browseAllDeitiesHeading;

  /// No description provided for @allStatesFilter.
  ///
  /// In en, this message translates to:
  /// **'All States'**
  String get allStatesFilter;

  /// No description provided for @allCategoriesFilter.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allCategoriesFilter;

  /// No description provided for @prayerComingSoonBadge.
  ///
  /// In en, this message translates to:
  /// **'Prayer coming soon'**
  String get prayerComingSoonBadge;

  /// No description provided for @speakDeityHint.
  ///
  /// In en, this message translates to:
  /// **'Speak deity, village or shrine name'**
  String get speakDeityHint;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'hi', 'mr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
    case 'mr':
      return AppLocalizationsMr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
