import '../../../domain/entities/puja_book_entry.dart';

/// Original BhaktiDhara devotional Katha retellings and classical Vedic Mantras.
///
/// Kathas are written afresh in Hindi, Marathi, and English to emphasize ethical
/// insight alongside ritual tradition. Mantras carry canonical Sanskrit texts
/// with calm japa posture, timing, and clear meaning in all three languages.
const pujaBookReadings = <PujaBookEntry>[
  // ── DEVOTIONAL KATHAS ────────────────────────────────────────────────────
  PujaBookEntry(
    id: 'katha-satyanarayan',
    kind: PujaBookKind.katha,
    titleHi: 'सत्यनारायण व्रत कथा (पाँच अध्याय सार)',
    titleMr: 'श्री सत्यनारायण कथा (पाच अध्यायांचे सार)',
    titleEn: 'Satyanarayan Vrat Katha (Summary)',
    subtitleHi: 'पूर्णिमा व संक्रांति पूजा पठन • सत्य, वचन एवं समता का संदेश',
    subtitleMr: 'पौर्णिमा व मंगल प्रसंगी पठण • सत्य, वचनपालन व समता',
    subtitleEn: 'Purnima Household Reading • Truth & Shared Prasad',
    timingHi: 'सत्यनारायण महापूजा में आरती से पूर्व परिवार व अतिथियों के साथ श्रवण।',
    timingMr: 'सत्यनारायण पूजेमध्ये आरतीपूर्वी कुटुंब व अतिथींसमवेत वाचन व श्रवण.',
    timingEn: 'Read aloud before aarti with family and guests gathered around the altar.',
    sankalpMantra: 'ॐ नमो भगवते सत्यनारायणाय । सत्यं परमं धीमहि ॥',
    guidanceHi:
        'पंडितजी द्वारा विस्तृत पूजा के समय पारंपरिक पोथी का पाठ करें; यह संक्षिप्त पारिवारिक कथा सार घर में नियमित पूर्णिमा स्मरण हेतु है।',
    guidanceMr:
        'घरातील पौर्णिमेच्या साध्या पूजेत सर्वांना अर्थ कळावा म्हणून हे पाच अध्यायांचे सुबोध सार दिले आहे.',
    guidanceEn:
        'For formal priest-led ceremonies use the traditional text; this original summary helps the whole household follow each chapter’s moral meaning.',
    bodyHi: '''सत्यनारायण कथा का केंद्रीय भाव अत्यंत सरल है: ईश्वर को प्रसन्न करने के लिए आडंबर नहीं, बल्कि सत्य वाणी, निश्चल श्रद्धा और अतिथियों के प्रति समभाव पर्याप्त है।

• प्रथम एवं द्वितीय अध्याय (दरिद्र ब्राह्मण व लकड़हारे का प्रसंग): एक निर्धन व्यक्ति और एक साधारण लकड़हारे ने शुद्ध हृदय से छोटा-सा प्रसाद अर्पित किया। कथा दर्शाती है कि ईश्वर भेंट का मूल्य नहीं, अर्पण करने वाले की नीयत देखते हैं।

• तृतीय एवं चतुर्थ अध्याय (साधु वणिक और लीलावती का प्रसंग): एक व्यापारी ने संतान प्राप्ति पर व्रत का वचन दिया, पर स्वार्थवश टालता गया। संकट आने पर उसने अपनी भूल सुधारी। इसी अध्याय की कन्या कलावती अपने पति के आगमन के उत्साह में प्रसाद लिए बिना दौड़ गई, पर पुनः आदरपूर्वक प्रसाद ग्रहण करते ही सब मंगल हो गया।

• पंचम अध्याय (राजा तुंगध्वज का प्रसंग): अहंकारवश प्रसाद की उपेक्षा करने पर हानि हुई, परंतु क्षमा माँगकर जनसाधारण के साथ बैठकर प्रसाद स्वीकारते ही शांति लौट आई।

कथा का सार यही है कि दिए हुए वचन को न भूलें और भगवान के प्रसाद का कभी तिरस्कार या भेदभाव न करें।''',
    bodyMr: '''श्री सत्यनारायण कथेचा मुख्य गाभा अत्यंत साधा आहे: भगवंताची कृपा मिळण्यासाठी मोठा खर्च किंवा दिखावा नको, तर सत्य बोलणे, दिलेले वचन पाळणे आणि सर्वांना प्रेमाने प्रसाद वाटणे पुरेसे आहे.

• अध्याय १ व २ (शतानंद ब्राह्मण व लाकूडतोड्या): गरीब ब्राह्मणाने व एका कष्टकरी लाकूडतोड्याने अत्यंत साध्या साहित्यानिशी सत्यनारायणाची पूजा केली. वस्तूच्या किमतीपेक्षा मनाची शुद्धता अधिक मोलाची असते, हे यातून शिकायला मिळते.

• अध्याय ३ व ४ (साधू वाणी व लीलावती-कलावती): व्यापारी कन्या प्राप्तीनंतर नवस विसरला व लोभामुळे संकटात सापडला; सत्य स्मरताच त्याचे संकट टळले. पुढे कलावतीने प्रसादाकडे दुर्लक्ष केल्याने अरिष्ट ओढवले, पण पुन्हा आदराने प्रसाद घेतल्यावर घर सावरले.

• अध्याय ५ (राजा तुंगध्वज): सत्तेच्या अभिमानाने राजाने गोपाळांच्या प्रसादाकडे दुर्लक्ष केले; चूक कळताच तो स्वतः सर्वसामान्यांत बसून प्रसाद स्वीकारतो आणि त्याचे राज्य व कुटुंब सुरक्षित राहते.

संदेश: अहंकार सोडून समतेने सर्वांचा स्वीकार करणे व दिलेला शब्द पाळणे हीच खरी सत्यनारायण भक्ती आहे.''',
    bodyEn: '''The five chapters of the Satyanarayan Katha teach a clear domestic ethic: sincerity, keeping one’s word, and sharing hospitality without pride matter far more than wealth.

• Chapters 1 & 2 (The humble seeker and the woodcutter): Honest effort and a modest offering shared wholeheartedly outweigh expensive display.

• Chapters 3 & 4 (The merchant and Kalavati): Forgetting a promise made in gratitude brings confusion, while remembering humility and respecting the prasad restores peace.

• Chapter 5 (King Tungadhwaj): Pride rejects simple offerings from ordinary folk; only when the king bows and shares prasad equally with everyone is harmony restored.

Key takeaway: Speak truthfully, keep promises made to family and community, and never turn away a guest or look down on anyone’s offering.''',
  ),
  PujaBookEntry(
    id: 'katha-karva-chauth',
    kind: PujaBookKind.katha,
    titleHi: 'करवा चौथ — धैर्य और स्नेह की कथा',
    titleMr: 'करवा चौथ — वीरवती व करवामातेची कथा',
    titleEn: 'Karva Chauth — Story of Patience',
    subtitleHi: 'कार्तिक कृष्ण चतुर्थी • चंद्रदर्शन तक धैर्य का महत्व',
    subtitleMr: 'कार्तिक कृष्ण चतुर्थी • अखंड संयम व कौटुंबिक स्नेह',
    subtitleEn: 'Kartik Chaturthi Reading • Patience Over Haste',
    timingHi: 'संध्या पूजा के समय सभी के साथ बैठकर सुनने योग्य कथा।',
    timingMr: 'सायंकाळी पूजा झाल्यानंतर चंद्रोदयाच्या प्रतीक्षेत वाचण्याची कथा.',
    timingEn: 'Read together after afternoon/evening puja while awaiting moonrise.',
    sankalpMantra: 'ॐ पार्वतीपतये नमः । सपरिवारं कल्याणं कुरु ॥',
    guidanceHi:
        'यह पारंपरिक लोककथा धैर्य और सत्य का संदेश देती है; आज भी किसी के बहकावे या उतावलेपन की जगह धैर्य और स्वास्थ्य का संतुलन रखें।',
    guidanceMr:
        'ही लोककथा आपल्याला उतावीळपणा टाळून धैर्याने वागण्याची व नातेसंबंध जपण्याची शिकवण देते.',
    guidanceEn:
        'A folk vrat story reminding households to value patience, honesty, and attentive care for each other’s health.',
    bodyHi: '''प्राचीन लोकपरंपरा में वीरवती और उसके सात भाइयों की यह कथा करवा चौथ के सायंकाल कही जाती है।

वीरवती भाइयों की अत्यंत लाड़ली बहन थी। विवाह के बाद जब उसने पहला करवा चौथ व्रत रखा, तो दिनभर के परिश्रम व प्यास से वह निढाल हो गई। भाइयों को अपनी बहन का कष्ट देखा नहीं गया। उन्होंने दूर पीपल की आड़ में दीपक और छलनी रखकर चंद्रमा निकलने का भ्रम रच दिया।

भोली वीरवती ने उसे असली चाँद मानकर अर्घ्य दे दिया और जल पी लिया। उतावलेपन में किए गए अधूरे व्रत के कारण परिवार पर संकट आ गया। तब वीरवती ने अपनी भूल समझकर पूरी निष्ठा और धैर्य से ईश्वर की आराधना की तथा अगले वर्ष सही समय पर वास्तविक चंद्रोदय देखकर ही व्रत पूर्ण किया, जिससे सब कुछ कुशल-मंगल हो गया।

यह कथा सिखाती है कि प्रेम का अर्थ किसी को असत्य या जल्दबाज़ी के सहारे उलझाना नहीं, बल्कि धैर्यपूर्वक सही समय का साथ देना है।''',
    bodyMr: '''करवा चौथच्या सायंकाळी वीरवती व तिच्या सात भावांची ही पारंपरिक लोककथा सांगितली जाते.

वीरवतीला तिचे सात भाऊ खूप लाडाने वागवत. लग्नानंतरच्या पहिल्या करवा चौथला ती दिवसभर उपाशी असल्याने संध्याकाळपर्यंत खूप तहानेने व्याकुळ झाली. बहिणीचे दुःख न पाहवल्याने भावांनी पिंपळाच्या झाडामागे दिवा लावून चाळणीतून खोटा चंद्र दाखवला.

त्यालाच खरा चंद्र मानून वीरवतीने उपवास सोडला, ज्यामुळे अनपेक्षित संकट ओढवले. आपल्या घाईची जाणीव होताच वीरवतीने अत्यंत धैर्याने आणि निष्ठेने प्रार्थना केली व पुढच्या वर्षी खऱ्या चंद्रोदयापर्यंत शांतपणे व्रत पूर्ण केले, त्यामुळे सर्व काही मंगल झाले.

तात्पर्य: खऱ्या प्रेमात फसवणूक किंवा घाई नसते; कठीण वेळी धीर देऊन योग्य मार्गाने सोबत करणे हेच नात्याचे बल असते.''',
    bodyEn: '''Told on Karva Chauth evening, the traditional folk story of Veeravati and her seven brothers speaks against impatience and well-meant deception.

When Veeravati grew exhausted from thirst on her first fast, her brothers lit a fire behind a pipal tree to mimic moonrise so she would drink early. Only later did she realize her mistake, endure with calm strength, and fulfill the vow cleanly at the real moonrise the following cycle, restoring peace to her home.

Heart of the story: Love does not cut corners with truth—steadiness, care, and honesty sustain every relationship.''',
  ),
  PujaBookEntry(
    id: 'katha-ekadashi',
    kind: PujaBookKind.katha,
    titleHi: 'माता एकादशी प्राकट्य कथा (पद्म पुराण परंपरा)',
    titleMr: 'एकादशी मातेची कथा (पद्मपुराण परंपरा)',
    titleEn: 'Origin of Ekadashi Devi',
    subtitleHi: 'इन्द्रिय-संयम एवं अंतःशुद्धि की पौराणिक कथा',
    subtitleMr: 'मनःसंयम आणि सात्विकतेचे महत्त्व सांगणारी कथा',
    subtitleEn: 'Puranic Tradition • Why Restraint Frees the Mind',
    timingHi: 'किसी भी शुक्ल या कृष्ण एकादशी के दिन प्रातः या संध्या श्रवण हेतु।',
    timingMr: 'कोणत्याही एकादशीच्या दिवशी फलाहार किंवा हरिपाठासोबत वाचण्यासाठी.',
    timingEn: 'Read on any Ekadashi alongside evening bhajans or Haripath.',
    sankalpMantra: 'ॐ नमो भगवते वासुदेवाय । विठ्ठल विठ्ठल जय हरी ॥',
    guidanceHi:
        'पौराणिक रूपक के अनुसार "मुर" हमारे भीतर का तमस और आलस्य है, जिस पर अनुशासन (एकादशी) से विजय प्राप्त होती है।',
    guidanceMr:
        'मुर नावाचा असुर म्हणजेच आपल्या मनातील आळस व तामसी वृत्ती; एकादशीच्या संयमाने त्यावर विजय मिळवला जातो.',
    guidanceEn:
        'In Puranic symbolism, the demon Mura represents mental dullness and excess, overcome by periodic simplicity.',
    bodyHi: '''पद्म पुराण के प्रसंग में वर्णन आता है कि प्राचीन काल में मुर नामक एक अत्यंत बलशाली राक्षस ने देवताओं की शांति भंग कर दी थी। भगवान विष्णु स्वयं युद्ध करते हुए थककर बद्रिकाश्रम की एक गुफा में विश्राम करने लगे।

जब मुर ने विश्रामरत श्री हरि पर प्रहार करना चाहा, तब भगवान की दिव्य योगमाया से एकादशी नामक तेजस्वी शक्ति प्रकट हुईं और उन्होंने उस आसुरी शक्ति का अंत कर दिया।

प्रसन्न होकर भगवान विष्णु ने कहा कि जो भक्त ग्यारहवीं तिथि (पाँच ज्ञानेंद्रियाँ, पाँच कर्मेंद्रियाँ और एकादश मन का संतुलन) को सात्विक संयम व भक्ति के साथ निभाएगा, उसके जीवन से तमस, चिंता और आलस्य दूर हो जाएँगे।''',
    bodyMr: '''पद्मपुराणातील कथेनुसार, मुर नावाच्या दैत्याने सर्वत्र अस्थिरता माजवली होती. भगवान महाविष्णू त्याच्याशी युद्ध करून विश्रांतीसाठी एका गुहेत निजले असताना मुर त्यांच्यावर चाल करून आला.

त्याच क्षणी श्री विष्णूंच्या तेजातून "एकादशी" देवी प्रकट झाली आणि तिने मुर दैत्याचा नाश केला.

भगवंतांनी वर दिला की जो कोणी पाच ज्ञानेंद्रिये, पाच कर्मेंद्रिये आणि अकरावे मन यांचा संयम राखून एकादशीच्या दिवशी सात्विक नामस्मरण करेल, त्याच्या मनातील सर्व विकार आणि आळस दूर होतील.''',
    bodyEn: '''In the Padma Purana, when the fierce demon Mura threatened the calm of cosmos while Lord Vishnu rested in a cave at Badrikashram, a radiant Shakti emerged from Vishnu’s inner energy on the eleventh lunar day (Ekadashi) and subdued Mura.

Honoring her, Lord Vishnu blessed the eleventh tithi as a day to harmonize the eleven instruments of human experience—five senses of perception, five organs of action, and the restless mind—through lightness, honesty, and devotion.''',
  ),
  PujaBookEntry(
    id: 'katha-savitrivat',
    kind: PujaBookKind.katha,
    titleHi: 'सावित्री और सत्यवान की कथा (वट पूर्णिमा)',
    titleMr: 'सावित्री-सत्यवान कथा (वटपौर्णिमा)',
    titleEn: 'Savitri & Satyavan — Dharma Tale',
    subtitleHi: 'महाभारत वनपर्व परंपरा • निर्भय विवेक व संकल्प शक्ति',
    subtitleMr: 'महाभारत वनपर्व परंपरा • बुद्धी, धैर्य आणि सत्यवचन',
    subtitleEn: 'Mahabharata Vana Parva • Fearless Wisdom',
    timingHi: 'वट सावित्री / वट पूर्णिमा पूजा के दिन कथा श्रवण।',
    timingMr: 'वटपौर्णिमेच्या दिवशी वटपूजनानंतर वाचण्याची पवित्र कथा.',
    timingEn: 'Read on Vat Savitri / Vat Purnima after courtyard or tree puja.',
    sankalpMantra: 'सत्यमेवेश्वरो लोके सत्ये धर्मः सदाश्रितः ।',
    guidanceHi:
        'इस कथा में सावित्री किसी अंधविश्वास की नहीं, बल्कि ज्ञान, वाक्पटुता और संकट में भी न घबराने वाले शांत साहस की प्रतीक हैं।',
    guidanceMr:
        'सावित्रीची कथा आपल्याला शिकवते की ज्ञान, समयसूचकता आणि शांत धैर्यासमोर मोठ्यात मोठे संकटही नतमस्तक होते.',
    guidanceEn:
        'Savitri wins not by superstition, but through clarity of mind, articulate dharma, and unwavering fearlessness.',
    bodyHi: '''महाभारत के वनपर्व में राजकुमारी सावित्री की कथा धैर्य और विवेक की अनुपम मिसाल है।

सावित्री ने सब जानते हुए भी वनवासी व सत्यनिष्ठ राजकुमार सत्यवान को अपना जीवनसाथी चुना, यद्यपि भविष्यवाणी के अनुसार उनका आयुष्य एक वर्ष ही शेष था। वह वन में सास-ससुर की सेवा और कठिन जीवन में भी शांत व कर्तव्यनिष्ठ रहीं।

जिस दिन सत्यवान जंगल में लकड़ी काटते समय मूर्छित होकर वटवृक्ष के नीचे गिरे, तब मृत्यु के देवता यमराज स्वयं आए। सावित्री भयभीत होकर रोने के स्थान पर यमराज के साथ चलते हुए धर्म, न्याय और सत्य पर संवाद करती रहीं। उनकी बुद्धि, करुणा और निर्भयता से प्रसन्न होकर यमराज ने वरदान में पिता का राज्य, ससुर की नेत्रज्योति और अंततः सत्यवान का जीवन लौटा दिया।''',
    bodyMr: '''महाभारताच्या वनपर्वातील सावित्री-सत्यवानाची कथा म्हणजे स्त्रीच्या बुद्धीचा, संयमाचा आणि निर्भय धैर्याचा अद्वितीय आदर्श आहे.

सत्यवानाचे आयुष्य केवळ एक वर्ष उरले आहे हे माहीत असूनही, त्याच्या सत्यनिष्ठ स्वभावामुळे सावित्रीने त्याची निवड केली आणि वनवासात सर्वांची सेवा केली.

वनामध्ये वटवृक्षाखाली सत्यवान बेशुद्ध पडल्यावर यमराज स्वतः प्राण नेण्यास आले. तेव्हा न डगमगता सावित्रीने यमराजांशी धर्म, नीती आणि न्यायावर शांतपणे संवाद साधला. तिच्या सद्बुद्धीवर व संभाषणचातुर्यावर प्रसन्न होऊन यमराजांनी केवळ सत्यवानाचे प्राणच नव्हे, तर सासऱ्यांची दृष्टी आणि राज्यही परत दिले.''',
    bodyEn: '''From the Vana Parva of the Mahabharata, Princess Savitri knowingly chose the upright, exiled prince Satyavan despite knowing his life was foretold to end in a year.

When Satyavan collapsed beneath a banyan tree and Lord Yama arrived, Savitri neither panicked nor gave up. Instead, she walked beside Yama articulating timeless truths on dharma, mercy, and friendship. Moved by her clarity and fearless devotion, Yama restored her father-in-law’s sight, her kingdom, and Satyavan’s life.''',
  ),

  // ── VERIFIED VEDIC & PURANIC MANTRAS ─────────────────────────────────────
  PujaBookEntry(
    id: 'mantra-gayatri',
    kind: PujaBookKind.mantra,
    titleHi: 'गायत्री महामंत्र (ऋग्वेद ३.६२.१०)',
    titleMr: 'गायत्री महामंत्र (ऋग्वेद ३.६२.१०)',
    titleEn: 'Gayatri Mantra (Rigveda)',
    subtitleHi: 'सवितृ देवता वंदन • सद्बुद्धि एवं प्रकाश की प्रार्थना',
    subtitleMr: 'सविता देवता वंदन • शुद्ध बुद्धी आणि ज्ञानाची प्रार्थना',
    subtitleEn: 'Rigveda 3.62.10 • Prayer for Illumination',
    timingHi: 'प्रातः सूर्योदय, मध्याह्न या संध्या काल में शांत बैठकर ११, २१ या १०८ बार।',
    timingMr: 'सकाळी सूर्योदयाच्या वेळी शांत बसून ११, २१ किंवा १०८ वेळा जप.',
    timingEn: 'Chant gently 11, 21, or 108 times around sunrise or twilight.',
    sankalpMantra: 'ॐ भूर्भुवः स्वः । तत्सवितुर्वरेण्यं भर्गो देवस्य धीमहि । धियो यो नः प्रचोदयात् ॥',
    guidanceHi:
        'गायत्री मंत्र किसी भौतिक कामना का नहीं, बल्कि हमारी बुद्धि को सत्य और शुभ मार्ग की ओर प्रेरित करने की सार्वभौम प्रार्थना है।',
    guidanceMr:
        'हा मंत्र आपल्या बुद्धीला सदैव सत्याच्या आणि कल्याणकारी विचारांच्या मार्गावर ठेवण्याची प्रार्थना करतो.',
    guidanceEn:
        'Focuses on awakening clarity and righteous discernment in every action.',
    bodyHi: '''ॐ भूर्भुवः स्वः ।
तत्सवितुर्वरेण्यं भर्गो देवस्य धीमहि ।
धियो यो नः प्रचोदयात् ॥

उच्चारण संकेत: ॐ भूर्-भुवः स्वः। तत्-सवितुर्-वरेण्यम्, भर्गो देवस्य धीमहि। धियो यो नः प्रचोदयात्॥

अर्थ: उस प्राणस्वरूप, दुःखनाशक, सुखस्वरूप, श्रेष्ठ व तेजस्वी सविता देव (परमात्मा) का हम ध्यान करते हैं; वह ईश्वर हमारी बुद्धि को सन्मार्ग पर प्रेरित करें।''',
    bodyMr: '''ॐ भूर्भुवः स्वः ।
तत्सवितुर्वरेण्यं भर्गो देवस्य धीमहि ।
धियो यो नः प्रचोदयात् ॥

अर्थ: ज्या सविता देवाने (परमेश्वराने) भूः, भुवः आणि स्वः हे त्रैलोक्य निर्माण केले, त्या तेजस्वी आणि कल्याणकारी प्रभूचे आम्ही ध्यान करतो. ते आमच्या बुद्धीला सदैव सन्मार्गावर प्रेरित करोत.''',
    bodyEn: '''Om Bhur Bhuvah Svah,
Tat Savitur Varenyam Bhargo Devasya Dhimahi,
Dhiyo Yo Nah Prachodayat.

Meaning: We meditate upon the radiant glory of the Creator who sustains earth, sky, and heavens; may that divine light illuminate and guide our intellect toward truth.''',
  ),
  PujaBookEntry(
    id: 'mantra-mahamrityunjaya',
    kind: PujaBookKind.mantra,
    titleHi: 'महामृत्युंजय मंत्र (ऋग्वेद ७.५९.१२)',
    titleMr: 'महामृत्युंजय मंत्र (ऋग्वेद ७.५९.१२)',
    titleEn: 'Mahamrityunjaya Mantra',
    subtitleHi: 'त्र्यम्बक शिव प्रार्थना • आरोग्य एवं भय-निवारण',
    subtitleMr: 'त्र्यंबक शिव प्रार्थना • उत्तम आरोग्य व अभय',
    subtitleEn: 'Rigveda 7.59.12 • Healing & Fearlessness',
    timingHi: 'प्रातःकाल, सोमवार या अस्वस्थता के समय शांत स्वर में ११ बार जप।',
    timingMr: 'सकाळी किंवा सोमवारी शांत चित्ताने ११ वेळा अथवा १ माळ जप.',
    timingEn: 'Chant calmly 11 times or one mala at dawn or on Mondays.',
    sankalpMantra: 'ॐ त्र्यम्बकं यजामहे सुगन्धिं पुष्टिवर्धनम् । उर्वारुकमिव बन्धनान् मृत्योर्मुक्षीय माऽमृतात् ॥',
    guidanceHi:
        'यह मंत्र मानसिक धैर्य और आध्यात्मिक शांति देता है; अस्वस्थ होने पर योग्य चिकित्सक एवं औषधि का नियमित उपचार अवश्य जारी रखें।',
    guidanceMr:
        'हा मंत्र मनाला धैर्य व सकारात्मक शक्ती देतो; आजारपणात जपासोबत वैद्यकीय उपचार नियमित सुरू ठेवावेत.',
    guidanceEn:
        'Brings deep calm during illness; always continue appropriate medical treatment alongside prayer.',
    bodyHi: '''ॐ त्र्यम्बकं यजामहे सुगन्धिं पुष्टिवर्धनम् ।
उर्वारुकमिव बन्धनान् मृत्योर्मुक्षीय माऽमृतात् ॥

अर्थ: हम तीन नेत्रों वाले, सुगंधित और समस्त जगत का पोषण करने वाले भगवान शिव की वंदना करते हैं। जैसे पका हुआ ककड़ी का फल बिना कष्ट डंठल से मुक्त हो जाता है, वैसे ही हमें भय व नश्वर बंधन से मुक्त कर अमृत तत्व की ओर ले चलें।''',
    bodyMr: '''ॐ त्र्यम्बकं यजामहे सुगन्धिं पुष्टिवर्धनम् ।
उर्वारुकमिव बन्धनान् मृत्योर्मुक्षीय माऽमृतात् ॥

अर्थ: तीन डोळ्यांचे, सर्व सृष्टीचे पोषण करणाऱ्या भगवान त्र्यंबकेश्वराची आम्ही उपासना करतो. पिकलेले फळ ज्याप्रमाणे सहजपणे वेलीपासून मुक्त होते, त्याप्रमाणे आम्हाला भीती व रोगांच्या बंधनातून मुक्त करून अमृताचा मार्ग दाखवावा.''',
    bodyEn: '''Om Tryambakam Yajamahe Sugandhim Pushtivardhanam,
Urvarukamiva Bandhanan Mrityor Mukshiya Maamritat.

Meaning: We revere the three-eyed Lord Shiva, fragrant nourisher of all beings; gently free us from fear and suffering, just as a ripe fruit loosens effortlessly from its vine, and keep us rooted in immortality.''',
  ),
  PujaBookEntry(
    id: 'mantra-ganesh',
    kind: PujaBookKind.mantra,
    titleHi: 'श्री गणेश मंगल मंत्र (वक्रतुंड महाकाय)',
    titleMr: 'श्री गणेश प्रारंभ श्लोक व बीजमंत्र',
    titleEn: 'Ganesh Opening Mantra',
    subtitleHi: 'कार्यारंभ व अध्ययन वंदना • विघ्न शांति',
    subtitleMr: 'कार्यारंभ व अभ्यास वंदना • निर्विघ्न सिद्धी',
    subtitleEn: 'Universal Invocation Before Work & Study',
    timingHi: 'किसी भी पूजा, परीक्षा, यात्रा या नए कार्य से ठीक पहले ३ बार।',
    timingMr: 'प्रत्येक पूजा, अभ्यास, प्रवास किंवा नव्या कामाच्या सुरुवातीस.',
    timingEn: 'Recite before starting study, travel, work, or any puja.',
    sankalpMantra: 'ॐ गं गणपतये नमः । वक्रतुण्ड महाकाय सूर्यकोटि समप्रभ ॥',
    guidanceHi:
        'विद्यार्थी प्रतिदिन पढ़ाई शुरू करने से पहले इस श्लोक का एक बार उच्चारण कर एकाग्रता बढ़ा सकते हैं।',
    guidanceMr:
        'विद्यार्थ्यांनी दररोज अभ्यास सुरू करण्यापूर्वी हा श्लोक शांतपणे म्हणावा.',
    guidanceEn:
        'Students can pause briefly with this verse before opening books or starting an exam.',
    bodyHi: '''ॐ गं गणपतये नमः ॥

वक्रतुण्ड महाकाय सूर्यकोटि समप्रभ ।
निर्विघ्नं कुरु मे देव सर्वकार्येषु सर्वदा ॥

अर्थ: घुमावदार सूँड, विशाल स्वरूप और करोड़ों सूर्यों के समान तेज वाले हे गणपति देव, मेरे सभी शुभ कार्यों को सदा निर्विघ्न और सफल बनाएं।''',
    bodyMr: '''ॐ गं गणपतये नमः ॥

वक्रतुण्ड महाकाय सूर्यकोटि समप्रभ ।
निर्विघ्नं कुरु मे देव सर्वकार्येषु सर्वदा ॥

अर्थ: हे वक्रतुंड, विशालकाय आणि कोट्यवधी सूर्यांप्रमाणे तेजस्वी गणराया, आमच्या सर्व चांगल्या कार्यांमधील अडथळे सदैव दूर करून आम्हाला यश दे.''',
    bodyEn: '''Om Gam Ganapataye Namah.

Vakratunda Mahakaya Suryakoti Samaprabha,
Nirvighnam Kuru Me Deva Sarva-Karyeshu Sarvada.

Meaning: O Lord Ganesha of curved trunk and radiant form shining like millions of suns, remove all obstacles from every noble effort we undertake.''',
  ),
  PujaBookEntry(
    id: 'mantra-asato-ma',
    kind: PujaBookKind.mantra,
    titleHi: 'पवमान शांति मंत्र (असतो मा सद्गमय)',
    titleMr: 'पवमान शांती मंत्र (असतो मा सद्गमय)',
    titleEn: 'Asato Ma Sadgamaya (Upanishad)',
    subtitleHi: 'बृहदारण्यक उपनिषद् १.३.२८ • सत्य व प्रकाश प्रार्थना',
    subtitleMr: 'बृहदारण्यक उपनिषद् • सत्याकडून प्रकाशाकडे',
    subtitleEn: 'Brihadaranyaka Upanishad • Truth & Inner Light',
    timingHi: 'प्रातः ध्यान, पारिवारिक प्रार्थना या बच्चों के अध्ययन के साथ।',
    timingMr: 'सकाळची प्रार्थना, ध्यान तसेच शालेय व कौटुंबिक उपक्रमांत.',
    timingEn: 'Ideal for morning reflection, study, and evening family prayer.',
    sankalpMantra: 'असतो मा सद्गमय । तमसो मा ज्योतिर्गमय । मृत्योर्माऽमृतं गमय ॥',
    guidanceHi:
        'यह उपनिषद प्रार्थना किसी संप्रदाय की सीमा से परे सत्य, ज्ञान और निर्भयता की सार्वभौम कामना है।',
    guidanceMr:
        'ही उपनिषद प्रार्थना सत्य, ज्ञान आणि मानसिक शांतीसाठी केलेली वैश्विक प्रार्थना आहे.',
    guidanceEn:
        'A timeless Upanishadic prayer welcoming clarity over illusion and fearlessness over anxiety.',
    bodyHi: '''ॐ असतो मा सद्गमय ।
तमसो मा ज्योतिर्गमय ।
मृत्योर्मा अमृतं गमय ।
ॐ शान्तिः शान्तिः शान्तिः ॥

अर्थ: हे प्रभु, हमें असत्य से सत्य की ओर ले चलो, अंधकार (अज्ञान) से प्रकाश (ज्ञान) की ओर ले चलो, और नश्वर भय से अमरता व शांति की ओर ले चलो।''',
    bodyMr: '''ॐ असतो मा सद्गमय ।
तमसो मा ज्योतिर्गमय ।
मृत्योर्मा अमृतं गमय ।
ॐ शान्तिः शान्तिः शान्तिः ॥

अर्थ: हे ईश्वरा, आम्हाला असत्याकडून सत्याकडे ने, अज्ञानाच्या अंधारातून ज्ञानाच्या प्रकाशाकडे ने आणि भीतीपासून शाश्वत शांतीकडे ने.''',
    bodyEn: '''Om Asato Ma Sadgamaya,
Tamaso Ma Jyotirgamaya,
Mrityorma Amritam Gamaya.
Om Shantih Shantih Shantih.

Meaning: Lead us from the unreal to the real; lead us from darkness to light; lead us from fear of death to eternal peace.''',
  ),
  PujaBookEntry(
    id: 'mantra-shiva',
    kind: PujaBookKind.mantra,
    titleHi: 'शिव पंचाक्षर व ध्यान मंत्र',
    titleMr: 'शिव पंचाक्षर मंत्र व कर्पूरगौरं श्लोक',
    titleEn: 'Shiva Panchakshara & Karpura Gauram',
    subtitleHi: 'कृष्ण यजुर्वेद श्री रुद्रम् • शांत पंचाक्षर जप',
    subtitleMr: 'यजुर्वेद पंचाक्षर मंत्र व आरती स्तुती',
    subtitleEn: 'Yajurveda Tradition • Calm Five-Syllable Mantra',
    timingHi: 'नित्य संध्या, सोमवार व प्रदोष में मन ही मन या शांत स्वर में जप।',
    timingMr: 'नित्य सायंकाळी, सोमवारी व प्रदोष काळी शांत मनाने जप.',
    timingEn: 'Repeated softly during meditation, Mondays, and twilight aarti.',
    sankalpMantra: 'ॐ नमः शिवाय । कर्पूरगौरं करुणावतारम् ॥',
    guidanceHi:
        'आरती समाप्त होते समय दोनों हाथों में पुष्प लेकर "कर्पूरगौरं करुणावतारम्" बोलना पारंपरिक शिष्टाचार है।',
    guidanceMr:
        'आरती झाल्यावर कर्पूरगौरं करुणावतारम् म्हणत भगवान शंकरास शांतपणे नमन करावे.',
    guidanceEn:
        'Karpura Gauram is traditionally chanted gently as flowers and light are offered at the end of aarti.',
    bodyHi: '''ॐ नमः शिवाय ॥

कर्पूरगौरं करुणावतारं
संसारसारं भुजगेन्द्रहारम् ।
सदा वसन्तं हृदयारविन्दे
भवं भवानीसहितं नमामि ॥

अर्थ: कपूर के समान उज्ज्वल, करुणा के अवतार, संसार के सार और सर्पों की माला धारण करने वाले भगवान शिव—जो माता भवानी सहित सदा भक्तों के हृदय-कमल में विराजते हैं—उन्हें मेरा प्रणाम है।''',
    bodyMr: '''ॐ नमः शिवाय ॥

कर्पूरगौरं करुणावतारं
संसारसारं भुजगेन्द्रहारम् ।
सदा वसन्तं हृदयारविन्दे
भवं भवानीसहितं नमामि ॥

अर्थ: कापरासारखे शुभ्र, करुणेचे मूर्तिमंत अवतार व पार्वती मातेसह भक्तांच्या हृदयात सदा वास करणाऱ्या भगवान शंकराला माझा नमस्कार असो.''',
    bodyEn: '''Om Namah Shivaya.

Karpura Gauram Karunavataram,
Sansara Saram Bhujagendra Haram.
Sada Vasantam Hridayaravinde,
Bhavam Bhavani Sahitam Namami.

Meaning: I bow to Lord Shiva, pure white as camphor, embodiment of compassion and essence of existence, dwelling always in the heart alongside Goddess Parvati.''',
  ),
  PujaBookEntry(
    id: 'mantra-vishnu',
    kind: PujaBookKind.mantra,
    titleHi: 'विष्णु द्वादशाक्षर व शांताकारम् श्लोक',
    titleMr: 'विष्णू द्वादशाक्षर मंत्र व शांताकारं स्तुती',
    titleEn: 'Vishnu Mantra & Shantakaram',
    subtitleHi: 'ॐ नमो भगवते वासुदेवाय • मानसिक शांति व स्थिरता',
    subtitleMr: 'ॐ नमो भगवते वासुदेवाय • मनःशांती व एकादशी जप',
    subtitleEn: 'Twelve-Syllable Mantra • Calm Sustenance',
    timingHi: 'गुरुवार, एकादशी अथवा रात्रि विश्राम से पूर्व शांत मन से।',
    timingMr: 'गुरुवारी, एकादशीस तसेच रात्री झोपण्यापूर्वी शांत स्मरणासाठी.',
    timingEn: 'On Thursdays, Ekadashi, or silently before restful sleep.',
    sankalpMantra: 'ॐ नमो भगवते वासुदेवाय ।',
    guidanceHi:
        'अधिक चिंता या अनिद्रा के समय "शान्ताकारम्" श्लोक के धीमे स्मरण से श्वास और मन दोनों स्थिर होते हैं।',
    guidanceMr:
        'मनात अस्वस्थता वाटल्यास शांताकारं श्लोकाचे संथ स्मरण केल्याने मन शांत होते.',
    guidanceEn:
        'Visualizing Shiva/Vishnu stillness in Shantakaram steadies breathing and calms an anxious evening.',
    bodyHi: '''ॐ नमो भगवते वासुदेवाय ॥

शान्ताकारं भुजगशयनं पद्मनाभं सुरेशं
विश्वाधारं गगनसदृशं मेघवर्णं शुभाङ्गम् ।
लक्ष्मीकान्तं कमलनयनं योगिभिर्ध्यानगम्यं
वन्दे विष्णुं भवभयहरं सर्वलोकैकनाथम् ॥

अर्थ: शांत स्वरूप, शेषशायी, आकाश के समान सर्वव्यापी, लक्ष्मीपति और समस्त लोकों के स्वामी भगवान श्री विष्णु को—जो संसार के भय को हरने वाले हैं—मेरा वंदन है।''',
    bodyMr: '''ॐ नमो भगवते वासुदेवाय ॥

शान्ताकारं भुजगशयनं पद्मनाभं सुरेशं
विश्वाधारं गगनसदृशं मेघवर्णं शुभाङ्गम् ।
लक्ष्मीकान्तं कमलनयनं योगिभिर्ध्यानगम्यं
वन्दे विष्णुं भवभयहरं सर्वलोकैकनाथम् ॥

अर्थ: अत्यंत शांत स्वरूप, शेषनागावर शयन करणारे, संपूर्ण विश्वाचा आधार असलेल्या, लक्ष्मीपती आणि भक्तांचे सर्व भय दूर करणाऱ्या भगवान श्री विष्णूला माझा प्रणाम.''',
    bodyEn: '''Om Namo Bhagavate Vasudevaya.

Shantakaram Bhujagashayanam Padmanabham Suresham,
Vishvadharam Gaganasadrisham Meghavarnam Shubhangam,
Lakshmikantam Kamalanayanam Yogibhir Dhyanagamyam,
Vande Vishnum Bhavabhayaharam Sarvalokaikanatham.

Meaning: I bow to Lord Vishnu, embodiment of deep peace, support of the vast universe like the boundless sky, reachable through quiet contemplation and remover of all fear.''',
  ),
  PujaBookEntry(
    id: 'mantra-durga',
    kind: PujaBookKind.mantra,
    titleHi: 'देवी सर्वमंगल मांगल्ये मंत्र',
    titleMr: 'देवी स्तुती — सर्वमंगल मांगल्ये',
    titleEn: 'Devi Mangala Mantra',
    subtitleHi: 'दुर्गा सप्तशती परंपरा • सर्व कल्याण व अभय',
    subtitleMr: 'देवी माहात्म्य परंपरा • शक्ती व मंगल कामना',
    subtitleEn: 'Devi Mahatmya Tradition • Protection & Grace',
    timingHi: 'नवरात्रि, शुक्रवार अथवा घर से शुभ कार्य हेतु प्रस्थान करते समय।',
    timingMr: 'नवरात्रीत, शुक्रवारी व घरातून शुभ कामासाठी बाहेर पडताना.',
    timingEn: 'During Navratri, Fridays, or stepping out for important duties.',
    sankalpMantra: 'सर्वमङ्गलमाङ्गल्ये शिवे सर्वार्थसाधिके । शरण्ये त्र्यम्बके गौरि नारायणि नमोऽस्तु ते ॥',
    guidanceHi:
        'माँ शक्ति की उपासना अपने परिवार व समाज में प्रत्येक स्त्री के प्रति आदर और सुरक्षित वातावरण से ही सार्थक होती है।',
    guidanceMr:
        'शक्तीच्या पूजेसोबतच घरातील व समाजातील प्रत्येक स्त्रीचा आदर राखणे हीच खरी देवी भक्ती आहे.',
    guidanceEn:
        'Worship of the Divine Mother comes alive through everyday dignity and care for women in family and society.',
    bodyHi: '''सर्वमङ्गलमाङ्गल्ये शिवे सर्वार्थसाधिके ।
शरण्ये त्र्यम्बके गौरि नारायणि नमोऽस्तु ते ॥

या देवी सर्वभूतेषु शक्तिरूपेण संस्थिता ।
नमस्तस्यै नमस्तस्यै नमस्तस्यै नमो नमः ॥

अर्थ: समस्त मंगल कार्यों को शुभ करने वाली, सभी अर्थों को सिद्ध करने वाली, शरणागत की रक्षक और समस्त प्राणियों में शक्ति रूप से विराजमान माँ नारायणी को बारम्बार नमन।''',
    bodyMr: '''सर्वमङ्गलमाङ्गल्ये शिवे सर्वार्थसाधिके ।
शरण्ये त्र्यम्बके गौरि नारायणि नमोऽस्तु ते ॥

या देवी सर्वभूतेषु शक्तिरूपेण संस्थिता ।
नमस्तस्यै नमस्तस्यै नमस्तस्यै नमो नमः ॥

अर्थ: सर्व मंगल गोष्टींमध्ये मंगलमय असणाऱ्या, भक्तांचे कल्याण व रक्षण करणाऱ्या आणि सर्व जीवांमध्ये शक्तीरूपाने वसणाऱ्या आई जगदंबेस माझा नमस्कार असो.''',
    bodyEn: '''Sarva Mangala Mangalye Shive Sarvartha Sadhike,
Sharanye Tryambake Gauri Narayani Namostu Te.

Ya Devi Sarvabhuteshu Shakti Rupena Samsthita,
Namastasyai Namastasyai Namastasyai Namo Namah.

Meaning: Salutations to the auspicious Goddess Narayani, refuge of all, who abides within every living being as strength, wisdom, and grace.''',
  ),
  PujaBookEntry(
    id: 'mantra-guru',
    kind: PujaBookKind.mantra,
    titleHi: 'गुरु वंदना एवं सहनाववतु शांति पाठ',
    titleMr: 'गुरुपौर्णिमा वंदना व सहनाववतु शांती पाठ',
    titleEn: 'Guru Vandana & Learning Peace Mantra',
    subtitleHi: 'तैत्तिरीय उपनिषद् व गुरु परंपरा • अध्ययन व विनय',
    subtitleMr: 'तैत्तिरीय उपनिषद् • गुरु-शिष्य स्नेह व ज्ञान शांती',
    subtitleEn: 'Taittiriya Upanishad • Learning Together in Harmony',
    timingHi: 'गुरुपूर्णिमा, शिक्षक दिवस या नित्य अध्ययन प्रारंभ से पूर्व।',
    timingMr: 'गुरुपौर्णिमा तसेच दररोज अभ्यास व शिक्षण सुरू करण्यापूर्वी.',
    timingEn: 'On Guru Purnima or before classes, study, and team study.',
    sankalpMantra: 'ॐ सह नाववतु । सह नौ भुनक्तु । सह वीर्यं करवावहै ॥',
    guidanceHi:
        'माता, पिता और जीवन में सही राह दिखाने वाले सभी गुरुजनों के प्रति कृतज्ञता के साथ यह पाठ बोलें।',
    guidanceMr:
        'आई-वडील आणि जीवनात योग्य मार्गदर्शन करणाऱ्या सर्व गुरूंच्या स्मरणार्थ हा पाठ म्हणावा.',
    guidanceEn:
        'Recited as gratitude toward parents, teachers, and mentors who share knowledge without ego.',
    bodyHi: '''गुरुर्ब्रह्मा गुरुर्विष्णुः गुरुर्देवो महेश्वरः ।
गुरुः साक्षात् परं ब्रह्म तस्मै श्रीगुरवे नमः ॥

ॐ सह नाववतु । सह नौ भुनक्तु ।
सह वीर्यं करवावहै ।
तेजस्वि नावधीतमस्तु मा विद्विषावहै ॥
ॐ शान्तिः शान्तिः शान्तिः ॥

अर्थ: हम गुरु और शिष्य दोनों का साथ-साथ रक्षण हो, साथ-साथ पोषण हो, हम मिलकर उत्साह से कर्म करें, हमारा पढ़ा हुआ तेजस्वी हो और हम परस्पर कभी द्वेष न करें।''',
    bodyMr: '''गुरुर्ब्रह्मा गुरुर्विष्णुः गुरुर्देवो महेश्वरः ।
गुरुः साक्षात् परं ब्रह्म तस्मै श्रीगुरवे नमः ॥

ॐ सह नाववतु । सह नौ भुनक्तु ।
सह वीर्यं करवावहै ।
तेजस्वि नावधीतमस्तु मा विद्विषावहै ॥
ॐ शान्तिः शान्तिः शान्तिः ॥

अर्थ: आम्ही गुरु-शिष्य मिळून एकमेकांचे रक्षण करूया, आनंदाने ज्ञान ग्रहण करूया, एकत्रितपणे उत्तम कार्य करूया आणि आमच्यात कधीही द्वेष निर्माण होऊ नये.''',
    bodyEn: '''Gurur Brahma Gurur Vishnuh Gurur Devo Maheshvarah,
Guruh Sakshat Param Brahma Tasmai Shri Gurave Namah.

Om Saha Navavatu, Saha Nau Bhunaktu,
Saha Viryam Karavavahai,
Tejasvi Navadhitamastu Ma Vidvishavahai.
Om Shantih Shantih Shantih.

Meaning: May teacher and student alike be protected and nourished; may we work together with energy, may our learning shine bright, and may there never be ill-will between us.''',
  ),
  PujaBookEntry(
    id: 'mantra-sarve-bhavantu',
    kind: PujaBookKind.mantra,
    titleHi: 'विश्व कल्याण शांति प्रार्थना (सर्वे भवन्तु सुखिनः)',
    titleMr: 'विश्वकल्याण प्रार्थना (सर्वे भवन्तु सुखिनः)',
    titleEn: 'Universal Peace Prayer (Sarve Bhavantu)',
    subtitleHi: 'सार्वभौमिक कल्याण मंत्र • प्रतिदिन शयन व पूजा समापन',
    subtitleMr: 'सर्वांच्या सुख-आरोग्याची वैदिक प्रार्थना',
    subtitleEn: 'Universal Wellbeing • Closing Every Day With Goodwill',
    timingHi: 'नित्य संध्या आरती के बाद अथवा रात्रि सोने से पूर्व परिवार के साथ।',
    timingMr: 'दररोज सायंकाळच्या प्रार्थनेनंतर किंवा रात्री झोपण्यापूर्वी.',
    timingEn: 'Every evening after prayer or before going to sleep.',
    sankalpMantra: 'सर्वे भवन्तु सुखिनः सर्वे सन्तु निरामयाः ।',
    guidanceHi:
        'अपनी प्रार्थना में परिवार ही नहीं, अपितु समस्त संसार के प्राणी, वृक्ष, जल और पड़ोसियों के सुख को भी सम्मिलित करें।',
    guidanceMr:
        'प्रार्थनेत केवळ स्वतःपुरता विचार न करता संपूर्ण सृष्टीच्या सुखाची व आरोग्याची कामना करावी.',
    guidanceEn:
        'Expands prayer beyond personal wishes to wish health and peace for every living being.',
    bodyHi: '''सर्वे भवन्तु सुखिनः सर्वे सन्तु निरामयाः ।
सर्वे भद्राणि पश्यन्तु मा कश्चिद् दुःखभाग्भवेत् ॥
ॐ शान्तिः शान्तिः शान्तिः ॥

अर्थ: संसार में सभी सुखी हों, सभी निरोगी व स्वस्थ रहें, सभी को शुभ और कल्याण के दर्शन हों तथा कोई भी दुःखी न रहे। तीनों लोकों में शांति हो।''',
    bodyMr: '''सर्वे भवन्तु सुखिनः सर्वे सन्तु निरामयाः ।
सर्वे भद्राणि पश्यन्तु मा कश्चिद् दुःखभाग्भवेत् ॥
ॐ शान्तिः शान्तिः शान्तिः ॥

अर्थ: जगातील सर्व प्राणिमात्र सुखी होऊ देत, सर्वजण निरोगी राहू देत, सर्वांचे कल्याण होवो आणि कोणाच्याही वाट्याला दुःख येऊ नये. सर्वत्र शांती नांदो.''',
    bodyEn: '''Sarve Bhavantu Sukhinah, Sarve Santu Niramayah,
Sarve Bhadrani Pashyantu, Ma Kashchid Dukh Bhagbhavet.
Om Shantih Shantih Shantih.

Meaning: May all beings everywhere be happy and free from illness; may everyone witness goodness and auspiciousness, and may none suffer sorrow.''',
  ),
];
