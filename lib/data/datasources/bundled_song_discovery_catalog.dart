import '../../domain/entities/aarti_item.dart';
import '../../domain/entities/devotional_song_item.dart';
import 'durga_songs_catalog.dart';
import 'ganesha_songs_catalog.dart';
import 'hanuman_songs_catalog.dart';
import 'khatushyam_songs_catalog.dart';
import 'krishna_songs_catalog.dart';
import 'lakshmi_songs_catalog.dart';
import 'rama_songs_catalog.dart';
import 'shiva_songs_catalog.dart';
import 'vitthal_songs_catalog.dart';

class _SongDiscoveryEntry {
  const _SongDiscoveryEntry({
    required this.songId,
    required this.sourceCatalog,
    required this.deity,
    required this.deityHi,
    required this.deityMr,
    required this.titleHi,
    this.titleEn,
    required this.tags,
    required this.accentColorHex,
    required this.deityEmoji,
    /// Verified recording language (`hi`, `mr`, …). Leave unset unless the
    /// recording itself or reliable source metadata supports the label —
    /// a Hindi/Devanagari title alone is not enough.
    this.recordingLanguage,
  });

  final String songId;
  final List<DevotionalSongItem> sourceCatalog;
  final String deity;
  final String deityHi;
  final String deityMr;
  final String titleHi;
  final String? titleEn;
  final List<String> tags;
  final String accentColorHex;
  final String deityEmoji;
  final String? recordingLanguage;
}

const _ganeshEntries = <_SongDiscoveryEntry>[
  // Language verified: Saregama Marathi recording sbt3XybBr0M
  // ("अष्टविनायका तुझा महिमा कसा" by Anuradha Paudwal & Jaywant Kulkarni).
  _SongDiscoveryEntry(
    songId: 'ganesha_yt_13',
    sourceCatalog: kGaneshaSongsCatalog,
    deity: 'Lord Ganesha',
    deityHi: 'श्री गणेश',
    deityMr: 'श्री गणेश',
    titleHi: 'अष्टविनायका तुझा महिमा कसा',
    titleEn: 'Ashtavinayaka Tujha Mahima Kasa',
    tags: ['Aarti', 'BhaktiGeet', 'Ganesha', 'Ashtavinayak'],
    accentColorHex: '#F57C00',
    deityEmoji: '🐘',
    recordingLanguage: 'mr',
  ),
  // Language verified: JioSaavn labels the Shraddha / T-Series track as Hindi
  // (Super Cassettes Industries, 1995); YouTube recording ocU6DlhHuuw matches.
  _SongDiscoveryEntry(
    songId: 'ganesha_yt_20',
    sourceCatalog: kGaneshaSongsCatalog,
    deity: 'Lord Ganesha',
    deityHi: 'श्री गणेश',
    deityMr: 'श्री गणेश',
    titleHi: 'गाईये गणपति जगवंदन',
    tags: ['Bhajan', 'Ganesha'],
    accentColorHex: '#F57C00',
    deityEmoji: '🐘',
    recordingLanguage: 'hi',
  ),
  _SongDiscoveryEntry(
    songId: 'ganesha_yt_16',
    sourceCatalog: kGaneshaSongsCatalog,
    deity: 'Lord Ganesha',
    deityHi: 'श्री गणेश',
    deityMr: 'श्री गणेश',
    titleHi: 'गणपति बप्पा मोरया',
    tags: ['Bhajan', 'Ganesha'],
    accentColorHex: '#F57C00',
    deityEmoji: '🐘',
  ),
  _SongDiscoveryEntry(
    songId: 'ganesha_yt_21',
    sourceCatalog: kGaneshaSongsCatalog,
    deity: 'Lord Ganesha',
    deityHi: 'श्री गणेश',
    deityMr: 'श्री गणेश',
    titleHi: 'बप्पा घर आए',
    tags: ['Bhajan', 'Ganesha'],
    accentColorHex: '#F57C00',
    deityEmoji: '🐘',
  ),
];

const _ramaEntries = <_SongDiscoveryEntry>[
  // Language verified from the Saawariya recording itself (YouTube 3_QR2HxO3N4):
  // audible Hindi aarti text ("आरती कीजै श्री राम लला की…").
  _SongDiscoveryEntry(
    songId: 'rama_yt_119',
    sourceCatalog: kRamaSongsCatalog,
    deity: 'Lord Rama',
    deityHi: 'प्रभु श्रीराम',
    deityMr: 'प्रभू श्रीराम',
    titleHi: 'आरती कीजे राम की',
    tags: ['Aarti', 'Ram'],
    accentColorHex: '#FF6F00',
    deityEmoji: '🏹',
    recordingLanguage: 'hi',
  ),
  _SongDiscoveryEntry(
    songId: 'rama_yt_114',
    sourceCatalog: kRamaSongsCatalog,
    deity: 'Lord Rama',
    deityHi: 'प्रभु श्रीराम',
    deityMr: 'प्रभू श्रीराम',
    titleHi: 'आरती श्री रामायण जी की',
    tags: ['Aarti', 'Ram'],
    accentColorHex: '#FF6F00',
    deityEmoji: '🏹',
  ),
  _SongDiscoveryEntry(
    songId: 'rama_yt_30',
    sourceCatalog: kRamaSongsCatalog,
    deity: 'Lord Rama',
    deityHi: 'प्रभु श्रीराम',
    deityMr: 'प्रभू श्रीराम',
    titleHi: 'सीताराम जी की आरती',
    tags: ['Aarti', 'Ram'],
    accentColorHex: '#FF6F00',
    deityEmoji: '🏹',
  ),
  _SongDiscoveryEntry(
    songId: 'rama_yt_68',
    sourceCatalog: kRamaSongsCatalog,
    deity: 'Lord Rama',
    deityHi: 'प्रभु श्रीराम',
    deityMr: 'प्रभू श्रीराम',
    titleHi: 'हे राजा राम तेरी आरती उतारू',
    tags: ['Aarti', 'Ram'],
    accentColorHex: '#FF6F00',
    deityEmoji: '🏹',
  ),
  _SongDiscoveryEntry(
    songId: 'rama_yt_111',
    sourceCatalog: kRamaSongsCatalog,
    deity: 'Lord Rama',
    deityHi: 'प्रभु श्रीराम',
    deityMr: 'प्रभू श्रीराम',
    titleHi: 'सिया रघुवर जी की आरती',
    tags: ['Aarti', 'Ram'],
    accentColorHex: '#FF6F00',
    deityEmoji: '🏹',
  ),
  _SongDiscoveryEntry(
    songId: 'rama_yt_149',
    sourceCatalog: kRamaSongsCatalog,
    deity: 'Lord Rama',
    deityHi: 'प्रभु श्रीराम',
    deityMr: 'प्रभू श्रीराम',
    titleHi: 'आरती श्री रघुवर जी की',
    tags: ['Aarti', 'Ram'],
    accentColorHex: '#FF6F00',
    deityEmoji: '🏹',
  ),
  _SongDiscoveryEntry(
    songId: 'rama_yt_170',
    sourceCatalog: kRamaSongsCatalog,
    deity: 'Lord Rama',
    deityHi: 'प्रभु श्रीराम',
    deityMr: 'प्रभू श्रीराम',
    titleHi: 'राम आरती होन लगी है',
    tags: ['Aarti', 'Ram'],
    accentColorHex: '#FF6F00',
    deityEmoji: '🏹',
  ),
];

const _hanumanEntries = <_SongDiscoveryEntry>[
  _SongDiscoveryEntry(
    songId: 'hanuman_yt_32',
    sourceCatalog: kHanumanSongsCatalog,
    deity: 'Lord Hanuman',
    deityHi: 'श्री हनुमान',
    deityMr: 'श्री हनुमान',
    titleHi: 'बाला जी की आरती',
    tags: ['Aarti', 'Hanuman'],
    accentColorHex: '#D84315',
    deityEmoji: '🙏',
  ),
  _SongDiscoveryEntry(
    songId: 'hanuman_yt_06',
    sourceCatalog: kHanumanSongsCatalog,
    deity: 'Lord Hanuman',
    deityHi: 'श्री हनुमान',
    deityMr: 'श्री हनुमान',
    titleHi: 'हे दुःख भंजन मारुति नंदन',
    tags: ['Bhajan', 'Hanuman'],
    accentColorHex: '#D84315',
    deityEmoji: '🙏',
  ),
  _SongDiscoveryEntry(
    songId: 'hanuman_yt_12',
    sourceCatalog: kHanumanSongsCatalog,
    deity: 'Lord Hanuman',
    deityHi: 'श्री हनुमान',
    deityMr: 'श्री हनुमान',
    titleHi: 'हे महावीर करो कल्याण',
    tags: ['Bhajan', 'Hanuman'],
    accentColorHex: '#D84315',
    deityEmoji: '🙏',
  ),
  // Language verified: JioSaavn labels Hariharan / SCI 1992
  // "Mangalmurti Maruti Nandan" from Shree Hanuman Chalisa (Hanuman Ashtak)
  // as Hindi; YouTube 7NW9j0TgCx8 is the same T-Series track and is a
  // Hanuman bhajan (not the Chalisa, aarti, stotra, or mantra).
  _SongDiscoveryEntry(
    songId: 'hanuman_yt_13',
    sourceCatalog: kHanumanSongsCatalog,
    deity: 'Lord Hanuman',
    deityHi: 'श्री हनुमान',
    deityMr: 'श्री हनुमान',
    titleHi: 'मंगलमूर्ति मारुति नंदन',
    tags: ['Bhajan', 'Hanuman'],
    accentColorHex: '#D84315',
    deityEmoji: '🙏',
    recordingLanguage: 'hi',
  ),
  _SongDiscoveryEntry(
    songId: 'hanuman_yt_17',
    sourceCatalog: kHanumanSongsCatalog,
    deity: 'Lord Hanuman',
    deityHi: 'श्री हनुमान',
    deityMr: 'श्री हनुमान',
    titleHi: 'छम छम नाचे देखो वीर हनुमाना',
    tags: ['Bhajan', 'Hanuman'],
    accentColorHex: '#D84315',
    deityEmoji: '🙏',
  ),
  _SongDiscoveryEntry(
    songId: 'hanuman_yt_18',
    sourceCatalog: kHanumanSongsCatalog,
    deity: 'Lord Hanuman',
    deityHi: 'श्री हनुमान',
    deityMr: 'श्री हनुमान',
    titleHi: 'राम का दीवाना ये राम का पुजारी हनुमान',
    tags: ['Bhajan', 'Hanuman'],
    accentColorHex: '#D84315',
    deityEmoji: '🙏',
  ),
  _SongDiscoveryEntry(
    songId: 'hanuman_yt_26',
    sourceCatalog: kHanumanSongsCatalog,
    deity: 'Lord Hanuman',
    deityHi: 'श्री हनुमान',
    deityMr: 'श्री हनुमान',
    titleHi: 'जय जय बजरंग बली',
    tags: ['Bhajan', 'Hanuman'],
    accentColorHex: '#D84315',
    deityEmoji: '🙏',
  ),
  _SongDiscoveryEntry(
    songId: 'hanuman_yt_35',
    sourceCatalog: kHanumanSongsCatalog,
    deity: 'Lord Hanuman',
    deityHi: 'श्री हनुमान',
    deityMr: 'श्री हनुमान',
    titleHi: 'मोरे संकट के कटैया हनुमान',
    tags: ['Bhajan', 'Hanuman'],
    accentColorHex: '#D84315',
    deityEmoji: '🙏',
  ),
  _SongDiscoveryEntry(
    songId: 'hanuman_yt_36',
    sourceCatalog: kHanumanSongsCatalog,
    deity: 'Lord Hanuman',
    deityHi: 'श्री हनुमान',
    deityMr: 'श्री हनुमान',
    titleHi: 'आ लौट के आजा हनुमान',
    tags: ['Bhajan', 'Hanuman'],
    accentColorHex: '#D84315',
    deityEmoji: '🙏',
  ),
];

const _shivaEntries = <_SongDiscoveryEntry>[
  _SongDiscoveryEntry(
    songId: 'shiva_yt_135',
    sourceCatalog: kShivaSongsCatalog,
    deity: 'Lord Shiva',
    deityHi: 'महादेव',
    deityMr: 'महादेव',
    titleHi: 'ॐ हर हर हर महादेव (शिव आरती)',
    tags: ['Aarti', 'Shiva'],
    accentColorHex: '#3949AB',
    deityEmoji: '🔱',
  ),
  _SongDiscoveryEntry(
    songId: 'shiva_yt_181',
    sourceCatalog: kShivaSongsCatalog,
    deity: 'Lord Shiva',
    deityHi: 'महादेव',
    deityMr: 'महादेव',
    titleHi: 'ॐ जय गंगाधर (शिव आरती)',
    tags: ['Aarti', 'Shiva'],
    accentColorHex: '#3949AB',
    deityEmoji: '🔱',
  ),
  // Language verified: JioSaavn labels Anuradha Paudwal / T-Series
  // "Shiv Shankar Ko Jisne Pooja" (Shiv Aaradhana, SCI 1991) as Hindi;
  // YouTube w7HbgKcQS_w matches the same artist + album family and is a
  // Shiv Bhajan (not aarti/chalisa/stotra).
  _SongDiscoveryEntry(
    songId: 'shiva_yt_17',
    sourceCatalog: kShivaSongsCatalog,
    deity: 'Lord Shiva',
    deityHi: 'महादेव',
    deityMr: 'महादेव',
    titleHi: 'शिव शंकर को जिसने पूजा',
    tags: ['Bhajan', 'Shiva'],
    accentColorHex: '#3949AB',
    deityEmoji: '🔱',
    recordingLanguage: 'hi',
  ),
  _SongDiscoveryEntry(
    songId: 'shiva_yt_23',
    sourceCatalog: kShivaSongsCatalog,
    deity: 'Lord Shiva',
    deityHi: 'महादेव',
    deityMr: 'महादेव',
    titleHi: 'हे शंभू बाबा मेरे भोले नाथ',
    tags: ['Bhajan', 'Shiva'],
    accentColorHex: '#3949AB',
    deityEmoji: '🔱',
  ),
  _SongDiscoveryEntry(
    songId: 'shiva_yt_24',
    sourceCatalog: kShivaSongsCatalog,
    deity: 'Lord Shiva',
    deityHi: 'महादेव',
    deityMr: 'महादेव',
    titleHi: 'शिव शंकर डमरू वाले',
    tags: ['Bhajan', 'Shiva'],
    accentColorHex: '#3949AB',
    deityEmoji: '🔱',
  ),
  _SongDiscoveryEntry(
    songId: 'shiva_yt_22',
    sourceCatalog: kShivaSongsCatalog,
    deity: 'Lord Shiva',
    deityHi: 'महादेव',
    deityMr: 'महादेव',
    titleHi: 'मेरे बाबा',
    tags: ['Bhajan', 'Shiva'],
    accentColorHex: '#3949AB',
    deityEmoji: '🔱',
  ),
  _SongDiscoveryEntry(
    songId: 'shiva_yt_25',
    sourceCatalog: kShivaSongsCatalog,
    deity: 'Lord Shiva',
    deityHi: 'महादेव',
    deityMr: 'महादेव',
    titleHi: 'नमो नमो (शिव भजन)',
    tags: ['Bhajan', 'Shiva'],
    accentColorHex: '#3949AB',
    deityEmoji: '🔱',
  ),
];

const _khatuShyamEntries = <_SongDiscoveryEntry>[
  // Language verified: JioSaavn labels Chotu Singh Rawna "Teen Baan Ke Dhari"
  // as Hindi; YouTube olu0ayE7-h8 is the same Swar Swaroopa / Chotu Singh
  // Rawna recording (description: "New Hindi bhajan") and is a Khatu Shyam
  // bhajan (not aarti/chalisa/stotra/mantra).
  _SongDiscoveryEntry(
    songId: 'khatushyam_yt_01',
    sourceCatalog: kKhatuShyamSongsCatalog,
    deity: 'Khatu Shyam',
    deityHi: 'खाटू श्याम',
    deityMr: 'खाटू श्याम',
    titleHi: 'तीन बाण के धारी',
    tags: ['Bhajan', 'Khatu Shyam'],
    accentColorHex: '#1565C0',
    deityEmoji: '🙏',
    recordingLanguage: 'hi',
  ),
  _SongDiscoveryEntry(
    songId: 'khatushyam_yt_02',
    sourceCatalog: kKhatuShyamSongsCatalog,
    deity: 'Khatu Shyam',
    deityHi: 'खाटू श्याम',
    deityMr: 'खाटू श्याम',
    titleHi: 'ओ साँवरे मुझे तेरी ज़रूरत है',
    tags: ['Bhajan', 'Khatu Shyam'],
    accentColorHex: '#1565C0',
    deityEmoji: '🙏',
  ),
  _SongDiscoveryEntry(
    songId: 'khatushyam_yt_03',
    sourceCatalog: kKhatuShyamSongsCatalog,
    deity: 'Khatu Shyam',
    deityHi: 'खाटू श्याम',
    deityMr: 'खाटू श्याम',
    titleHi: 'देना है तो दे दे साँवरे',
    tags: ['Bhajan', 'Khatu Shyam'],
    accentColorHex: '#1565C0',
    deityEmoji: '🙏',
  ),
  _SongDiscoveryEntry(
    songId: 'khatushyam_yt_05',
    sourceCatalog: kKhatuShyamSongsCatalog,
    deity: 'Khatu Shyam',
    deityHi: 'खाटू श्याम',
    deityMr: 'खाटू श्याम',
    titleHi: 'मेरे सिर पर रख दो बाबा',
    tags: ['Bhajan', 'Khatu Shyam'],
    accentColorHex: '#1565C0',
    deityEmoji: '🙏',
  ),
  _SongDiscoveryEntry(
    songId: 'khatushyam_yt_19',
    sourceCatalog: kKhatuShyamSongsCatalog,
    deity: 'Khatu Shyam',
    deityHi: 'खाटू श्याम',
    deityMr: 'खाटू श्याम',
    titleHi: 'हारे का तू है सहारा साँवरे',
    tags: ['Bhajan', 'Khatu Shyam'],
    accentColorHex: '#1565C0',
    deityEmoji: '🙏',
  ),
];

const _durgaEntries = <_SongDiscoveryEntry>[
  _SongDiscoveryEntry(
    songId: 'durga_yt_77',
    sourceCatalog: kDurgaSongsCatalog,
    deity: 'Goddess Durga',
    deityHi: 'माँ दुर्गा',
    deityMr: 'दुर्गा माता',
    titleHi: 'आते हैं हर साल नौराते माता के',
    tags: ['Bhajan', 'Durga'],
    accentColorHex: '#AD1457',
    deityEmoji: '🌸',
  ),
  _SongDiscoveryEntry(
    songId: 'durga_yt_78',
    sourceCatalog: kDurgaSongsCatalog,
    deity: 'Goddess Durga',
    deityHi: 'माँ दुर्गा',
    deityMr: 'दुर्गा माता',
    titleHi: 'ज़रा फूल बिछा दो आँगन में',
    tags: ['Bhajan', 'Durga'],
    accentColorHex: '#AD1457',
    deityEmoji: '🌸',
  ),
  _SongDiscoveryEntry(
    songId: 'durga_yt_89',
    sourceCatalog: kDurgaSongsCatalog,
    deity: 'Goddess Durga',
    deityHi: 'माँ दुर्गा',
    deityMr: 'दुर्गा माता',
    titleHi: 'लाल फूलों की आई है बहार मैया तेरे मंदिर में',
    tags: ['Bhajan', 'Durga'],
    accentColorHex: '#AD1457',
    deityEmoji: '🌸',
  ),
  _SongDiscoveryEntry(
    songId: 'durga_yt_108',
    sourceCatalog: kDurgaSongsCatalog,
    deity: 'Goddess Durga',
    deityHi: 'माँ दुर्गा',
    deityMr: 'दुर्गा माता',
    titleHi: 'मैं जब भी पुकारू माँ तुम दौड़ी चली आना',
    tags: ['Bhajan', 'Durga'],
    accentColorHex: '#AD1457',
    deityEmoji: '🌸',
  ),
  _SongDiscoveryEntry(
    songId: 'durga_yt_120',
    sourceCatalog: kDurgaSongsCatalog,
    deity: 'Goddess Durga',
    deityHi: 'माँ दुर्गा',
    deityMr: 'दुर्गा माता',
    titleHi: 'नौ दिन मेरे घर आना जगदंबे मैया',
    tags: ['Bhajan', 'Durga'],
    accentColorHex: '#AD1457',
    deityEmoji: '🌸',
  ),
];

const _krishnaEntries = <_SongDiscoveryEntry>[
  _SongDiscoveryEntry(
    songId: 'krishna_yt_45',
    sourceCatalog: kKrishnaSongsCatalog,
    deity: 'Lord Krishna',
    deityHi: 'श्री कृष्ण',
    deityMr: 'श्री कृष्ण',
    titleHi: 'हे गोपाल कृष्ण करूँ आरती तेरी',
    tags: ['Aarti', 'Krishna'],
    accentColorHex: '#0288D1',
    deityEmoji: '🦚',
  ),
  _SongDiscoveryEntry(
    songId: 'krishna_yt_02',
    sourceCatalog: kKrishnaSongsCatalog,
    deity: 'Lord Krishna',
    deityHi: 'श्री कृष्ण',
    deityMr: 'श्री कृष्ण',
    titleHi: 'कौन कहते हैं भगवान आते नहीं',
    tags: ['Bhajan', 'Krishna'],
    accentColorHex: '#0288D1',
    deityEmoji: '🦚',
  ),
  _SongDiscoveryEntry(
    songId: 'krishna_yt_05',
    sourceCatalog: kKrishnaSongsCatalog,
    deity: 'Lord Krishna',
    deityHi: 'श्री कृष्ण',
    deityMr: 'श्री कृष्ण',
    titleHi: 'छोटी छोटी गैया छोटे छोटे ग्वाल',
    tags: ['Bhajan', 'Krishna'],
    accentColorHex: '#0288D1',
    deityEmoji: '🦚',
  ),
  _SongDiscoveryEntry(
    songId: 'krishna_yt_09',
    sourceCatalog: kKrishnaSongsCatalog,
    deity: 'Lord Krishna',
    deityHi: 'श्री कृष्ण',
    deityMr: 'श्री कृष्ण',
    titleHi: 'मेरा आपकी कृपा से सब काम हो रहा है',
    tags: ['Bhajan', 'Krishna'],
    accentColorHex: '#0288D1',
    deityEmoji: '🦚',
  ),
  _SongDiscoveryEntry(
    songId: 'krishna_yt_13',
    sourceCatalog: kKrishnaSongsCatalog,
    deity: 'Lord Krishna',
    deityHi: 'श्री कृष्ण',
    deityMr: 'श्री कृष्ण',
    titleHi: 'ऐसी लागी लगन मीरा हो गयी मगन',
    tags: ['Bhajan', 'Krishna'],
    accentColorHex: '#0288D1',
    deityEmoji: '🦚',
  ),
];

const _vitthalEntries = <_SongDiscoveryEntry>[
  _SongDiscoveryEntry(
    songId: 'vitthal_yt_50',
    sourceCatalog: kVitthalSongsCatalog,
    deity: 'Lord Vitthal',
    deityHi: 'श्री विट्ठल',
    deityMr: 'श्री विठ्ठल',
    titleHi: 'विट्ठल विट्ठल विट्ठला पांडुरंग विट्ठला',
    tags: ['Bhajan', 'Vitthal'],
    accentColorHex: '#8E24AA',
    deityEmoji: '🙏',
  ),
  _SongDiscoveryEntry(
    songId: 'vitthal_yt_106',
    sourceCatalog: kVitthalSongsCatalog,
    deity: 'Lord Vitthal',
    deityHi: 'श्री विट्ठल',
    deityMr: 'श्री विठ्ठल',
    titleHi: 'जनाबाई आणि भगवान विठ्ठल यांची हृदयस्पर्शी कथा',
    tags: ['Bhajan', 'Vitthal'],
    accentColorHex: '#8E24AA',
    deityEmoji: '🙏',
    recordingLanguage: 'mr',
  ),
];

const _lakshmiEntries = <_SongDiscoveryEntry>[
  _SongDiscoveryEntry(
    songId: 'lakshmi_yt_56',
    sourceCatalog: kLakshmiSongsCatalog,
    deity: 'Goddess Lakshmi',
    deityHi: 'महालक्ष्मी',
    deityMr: 'महालक्ष्मी',
    titleHi: 'वैभव लक्ष्मी आरती',
    tags: ['Aarti', 'Lakshmi'],
    accentColorHex: '#E65100',
    deityEmoji: '🪷',
  ),
  _SongDiscoveryEntry(
    songId: 'lakshmi_yt_24',
    sourceCatalog: kLakshmiSongsCatalog,
    deity: 'Goddess Lakshmi',
    deityHi: 'महालक्ष्मी',
    deityMr: 'महालक्ष्मी',
    titleHi: 'मेरे घर आओ लक्ष्मी माँ',
    tags: ['Bhajan', 'Lakshmi'],
    accentColorHex: '#E65100',
    deityEmoji: '🪷',
  ),
  _SongDiscoveryEntry(
    songId: 'lakshmi_yt_32',
    sourceCatalog: kLakshmiSongsCatalog,
    deity: 'Goddess Lakshmi',
    deityHi: 'महालक्ष्मी',
    deityMr: 'महालक्ष्मी',
    titleHi: 'लक्ष्मी का वास हो जिस घर में',
    tags: ['Bhajan', 'Lakshmi'],
    accentColorHex: '#E65100',
    deityEmoji: '🪷',
  ),
  _SongDiscoveryEntry(
    songId: 'lakshmi_yt_78',
    sourceCatalog: kLakshmiSongsCatalog,
    deity: 'Goddess Lakshmi',
    deityHi: 'महालक्ष्मी',
    deityMr: 'महालक्ष्मी',
    titleHi: 'लक्ष्मी माँ मेरे घर आइए',
    tags: ['Bhajan', 'Lakshmi'],
    accentColorHex: '#E65100',
    deityEmoji: '🪷',
  ),
  _SongDiscoveryEntry(
    songId: 'lakshmi_yt_83',
    sourceCatalog: kLakshmiSongsCatalog,
    deity: 'Goddess Lakshmi',
    deityHi: 'महालक्ष्मी',
    deityMr: 'महालक्ष्मी',
    titleHi: 'जय जय महालक्ष्मी माता',
    tags: ['Bhajan', 'Lakshmi'],
    accentColorHex: '#E65100',
    deityEmoji: '🪷',
  ),
  _SongDiscoveryEntry(
    songId: 'lakshmi_yt_95',
    sourceCatalog: kLakshmiSongsCatalog,
    deity: 'Goddess Lakshmi',
    deityHi: 'महालक्ष्मी',
    deityMr: 'महालक्ष्मी',
    titleHi: 'मेरे अंगना में आयी लक्ष्मी माँ',
    tags: ['Bhajan', 'Lakshmi'],
    accentColorHex: '#E65100',
    deityEmoji: '🪷',
  ),
];

/// Reuses curated existing [DevotionalSongItem] recordings from dedicated
/// song catalogues in shared deity discovery without duplicating lyrics or
/// inventing unverified language labels.
List<AartiItem> buildBundledSongDiscoveryCatalog(
  List<AartiItem> existingItems,
) {
  final existingIds = <String>{for (final item in existingItems) item.id};
  final existingVideoIds = <String>{
    for (final item in existingItems)
      if (item.youtubeVideoId.trim().isNotEmpty) item.youtubeVideoId.trim(),
  };

  const entries = <_SongDiscoveryEntry>[
    ..._ganeshEntries,
    ..._ramaEntries,
    ..._hanumanEntries,
    ..._shivaEntries,
    ..._khatuShyamEntries,
    ..._durgaEntries,
    ..._krishnaEntries,
    ..._vitthalEntries,
    ..._lakshmiEntries,
  ];

  final bridged = <AartiItem>[];
  for (final entry in entries) {
    DevotionalSongItem? song;
    for (final candidate in entry.sourceCatalog) {
      if (candidate.id == entry.songId) {
        song = candidate;
        break;
      }
    }
    if (song == null) continue;
    final vid = song.videoId.trim();
    if (!existingIds.add(song.id)) continue;
    if (vid.isNotEmpty && !existingVideoIds.add(vid)) continue;

    final verifiedLanguage = entry.recordingLanguage?.trim().toLowerCase() ?? '';

    bridged.add(
      AartiItem(
        id: song.id,
        language: verifiedLanguage,
        title: entry.titleEn ?? song.song,
        titleHi: entry.titleHi,
        titleMr: entry.titleHi,
        deity: entry.deity,
        deityHi: entry.deityHi,
        deityMr: entry.deityMr,
        singer: song.artist,
        tags: entry.tags,
        youtubeVideoId: vid,
        durationText: song.durationText,
        lyrics: const [],
        accentColorHex: entry.accentColorHex,
        deityEmoji: entry.deityEmoji,
        about: song.videoTitle,
        aboutHi: song.videoTitle,
        aboutMr: song.videoTitle,
      ),
    );
  }
  return List.unmodifiable(bridged);
}
