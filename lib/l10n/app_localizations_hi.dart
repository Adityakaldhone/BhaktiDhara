// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'भक्तिधारा';

  @override
  String get appSubtitle => 'आरती संग्रह';

  @override
  String get appTagline => 'भक्ति की धारा, हर घर, हर दिन';

  @override
  String get clearFilter => 'फ़िल्टर हटाएं';

  @override
  String get noAartiFound => 'इस देवता के लिए कोई आरती नहीं मिली।';

  @override
  String get readAndPlay => 'पढ़ें और बजाएं';

  @override
  String get screenAwake => 'स्क्रीन हमेशा चालू रहेगी';

  @override
  String get playBell => 'घंटी बजाएं';

  @override
  String get blowConch => 'शंख बजाएं';

  @override
  String get bellPlayed => '🔔 पवित्र घंटी बजी';

  @override
  String get conchBlown => '🐚 शंखनाद हुआ';

  @override
  String get loadingError =>
      'कैटलॉग लोड नहीं हो सका।\nकृपया अपना कनेक्शन जांचें।';

  @override
  String get searchHint => 'खोजें आरती, चालीसा, भजन...';

  @override
  String get sacredCollection => 'पवित्र संग्रह';

  @override
  String get seeAll => 'सभी देखें';

  @override
  String get filterAll => 'सभी';

  @override
  String get navHome => 'मुख्य';

  @override
  String get navBhandar => 'भंडार';

  @override
  String get navHoroscope => 'राशिफल';

  @override
  String get navLanguage => 'भाषा';

  @override
  String get navPanchang => 'पंचांग';

  @override
  String get searchNoResults => 'आपकी खोज से मेल खाती कोई आरती नहीं मिली।';

  @override
  String get clearSearch => 'खोज साफ़ करें';

  @override
  String get voiceSearch => 'आवाज़ से खोजें';

  @override
  String get listening => 'सुन रहे हैं...';

  @override
  String get speakNow => 'अब बोलिए...';

  @override
  String get speechNotAvailable => 'इस डिवाइस पर आवाज़ से खोज उपलब्ध नहीं है';

  @override
  String get speechError => 'आवाज़ पहचानी नहीं जा सकी। कृपया पुनः प्रयास करें।';

  @override
  String get micPermissionRequired =>
      'आवाज़ से खोज के लिए माइक्रोफ़ोन की अनुमति आवश्यक है।';

  @override
  String get deityGanesha => 'गणेश जी';

  @override
  String get deityHanuman => 'हनुमान जी';

  @override
  String get deityShiva => 'शिव जी';

  @override
  String get deityDurga => 'दुर्गा माँ';

  @override
  String get navMandir => 'मंदिर';

  @override
  String get navGranth => 'ग्रंथ';

  @override
  String get navMore => 'अधिक';

  @override
  String get moreGranthSubtitle =>
      '१८ महापुराण, श्रीमद्भगवद्गीता एवं पवित्र ग्रंथ';

  @override
  String get moreKundaliTitle => 'कुंडली';

  @override
  String get moreKundaliSubtitle =>
      'जन्म तिथि, समय और स्थान से आपकी वैदिक जन्म कुंडली';

  @override
  String get moreGrahanTitle => 'ग्रहण';

  @override
  String get moreGrahanSubtitle =>
      'आगामी सूर्य व चंद्र ग्रहण, सूतक समय व रिमाइंडर';

  @override
  String get moreMilanTitle => 'कुंडली मिलान';

  @override
  String get moreMilanSubtitle =>
      'विवाह के लिए ३६ गुणों का अष्टकूट मिलान व मांगलिक दोष';

  @override
  String get bhajanSangrah => 'भक्ति संग्रह';

  @override
  String get bhajanSubtitle => 'भजन, मंत्र, स्तोत्र एवं नामस्मरण';

  @override
  String get bhajanSearchHint => 'खोजें भजन, मंत्र, स्तोत्र...';

  @override
  String get noBhajanFound =>
      'आपकी खोज से मेल खाता कोई भक्ति गीत/मंत्र नहीं मिला।';

  @override
  String get chooseStateAction => 'अपना राज्य चुनें';

  @override
  String get changeStateAction => 'बदलें';

  @override
  String get stateUnknownHint => 'पूरे भारत के प्रमुख देवता';

  @override
  String popularInStateHeading(String state) {
    return '$state में लोकप्रिय';
  }

  @override
  String get commonAcrossIndiaHeading => 'पूरे भारत में पूजनीय';

  @override
  String get nearbyStatesHeading => 'आस-पास के राज्यों से';

  @override
  String get browseAllDeitiesHeading => 'सभी राज्य, संत और ग्राम देवता';

  @override
  String get allStatesFilter => 'सभी राज्य';

  @override
  String get allCategoriesFilter => 'सभी';

  @override
  String get prayerComingSoonBadge => 'आरती शीघ्र उपलब्ध';

  @override
  String get speakDeityHint => 'देवता, गाँव या तीर्थ का नाम बोलें';
}
