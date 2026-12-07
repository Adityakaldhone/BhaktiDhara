import '../../../domain/entities/puja_book_entry.dart';

/// Original BhaktiDhara household worship guides for major vrats and festivals.
///
/// Structured around Tithi & Muhurat timing, interactive Samagri checklists,
/// clear step-by-step Vidhi, key Sankalp mantra, and mindful householder notes
/// in Hindi, Marathi, and English.
const pujaBookObservances = <PujaBookEntry>[
  // ── NITYA PUJA & VRATS ───────────────────────────────────────────────────
  PujaBookEntry(
    id: 'vrat-nitya-puja',
    kind: PujaBookKind.vrat,
    titleHi: 'नित्य पंचोपचार पूजा पद्धति',
    titleMr: 'नित्य पंचोपचार देवपूजा विधी',
    titleEn: 'Daily Panchopachar Puja Guide',
    subtitleHi: 'दैनिक गृह देवपूजा • ५ से १० मिनट का शांत क्रम',
    subtitleMr: 'दररोजची घरगुती देवपूजा • शांत ५ पायऱ्यांचा क्रम',
    subtitleEn: 'Daily Home Altar Practice • 5 Essential Steps',
    timingHi: 'प्रातःकाल स्नान के उपरांत सूर्योदय के आस-पास अथवा संध्याकाल।',
    timingMr: 'दररोज सकाळी स्नानानंतर सूर्योदयाच्या सुमारास किंवा सायंकाळी.',
    timingEn: 'Every morning near sunrise after bathing, or at evening sandhya.',
    samagriHi: [
      'शुद्ध जल (ताँबे या पीतल के कलश में)',
      'चंदन, हल्दी-कुमकुम या रोली व अक्षत',
      'ताजे पुष्प एवं तुलसी/दूर्वा (देवतानुसार)',
      'घी या तिल के तेल का दीपक व धूप-बत्ती',
      'सात्विक नैवेद्य (फल, मिश्री या दूध)',
    ],
    samagriMr: [
      'स्वच्छ पाणी (तांब्याच्या किंवा पितळेच्या पळी-भांड्यात)',
      'गंध, हळद-कुंकू व अक्षता',
      'ताजी फुले तसेच देवतेनुसार तुळस किंवा दूर्वा',
      'शुद्ध तुपाचा किंवा तेलाचा दिवा व धूप/उदबत्ती',
      'सात्विक नैवेद्य (फळ, साखर-खोबरे किंवा दूध)',
    ],
    samagriEn: [
      'Pure water in a copper or brass vessel',
      'Sandalwood paste (gandha), haldi-kumkum, and akshata rice',
      'Fresh flowers, with tulsi or durva according to the deity',
      'Ghee or sesame-oil diya and mild dhoop',
      'Simple satvik naivedya (seasonal fruit, jaggery, or milk)',
    ],
    stepsHi: [
      'पवित्रीकरण व आसन: मंदिर का स्थान स्वच्छ कर पूर्व या उत्तर दिशा की ओर मुख कर बैठें।',
      'दीप प्रज्वलन: सर्वप्रथम दीप जलाकर दीपक को प्रणाम करें और प्रथम पूज्य श्री गणेश का स्मरण करें।',
      'गंध व पुष्प (पंचोपचार): अपने इष्टदेव की प्रतिमा को स्वच्छ जल से मार्जन कर चंदन-कुमकुम तिलक व पुष्प अर्पित करें।',
      'धूप, दीप एवं नैवेद्य: धूप व दीप दिखाकर सात्विक भोग अर्पित करें और जल से आचमन घुमाएँ।',
      'आरती व क्षमा-प्रार्थना: भावपूर्ण आरती और ११ बार इष्टमंत्र जप कर अंत में क्षमा व कल्याण की प्रार्थना करें।',
    ],
    stepsMr: [
      'पवित्रीकरण व आसन: देवघर स्वच्छ करून पूर्वेकडे किंवा उत्तरेकडे तोंड करून शांत बसावे.',
      'दीपप्रज्वलन: सर्वप्रथम दिवा लावून दिव्यास नमस्कार करावा आणि श्री गणेशाचे स्मरण करावे.',
      'पंचोपचार पूजन: इष्टदेवतेस स्वच्छ पाण्याने मार्जन करून गंध, हळद-कुंकू व ताजी फुले अर्पण करावीत.',
      'धूप, दीप व नैवेद्य: धूप-दीप ओवाळून सात्विक नैवेद्य दाखवावा व तीन वेळा उदक सोडावे.',
      'आरती व क्षमाप्रार्थना: कुटुंबासह शांतपणे आरती व ११ वेळा नामस्मरण करून प्रार्थनेने पूजा पूर्ण करावी.',
    ],
    stepsEn: [
      'Cleanse & settle: Wipe the home altar, sit facing East or North, and take three slow breaths.',
      'Light the diya: Light the lamp first, bow to the light, and invoke Lord Ganesha.',
      'Offer Gandha & Pushpa: Sprinkle pure water gently, apply tilak, and offer fresh flowers.',
      'Dhoop, Deep & Naivedya: Wave dhoop and diya gently, then offer simple fruit or milk prasad.',
      'Aarti & Gratitude: Sing a short aarti, chant your mantra eleven times, and close with a quiet bow.',
    ],
    sankalpMantra: 'ॐ गणानां त्वा गणपतिं हवामहे । श्री इष्टदेवताभ्यो नमः ॥',
    guidanceHi:
        'नित्य पूजा में समय की अवधि से अधिक मन की नियमितता महत्वपूर्ण है। घर से बाहर जाते समय जलता दीपक अकेला न छोड़ें।',
    guidanceMr:
        'दररोजच्या पूजेत वेळेपेक्षा मनाची एकाग्रता महत्त्वाची आहे. घराबाहेर पडताना पेटता दिवा एकटा सोडू नये.',
    guidanceEn:
        'Steadiness matters more than length: five unhurried minutes daily hold the home together. Extinguish unattended lamps before stepping out.',
    bodyHi:
        'गृहस्थ जीवन में पंचोपचार पूजा ईश्वर से जुड़ने का सबसे सरल और व्यावहारिक मार्ग है। इसमें गंध, पुष्प, धूप, दीप और नैवेद्य—इन पाँच सरल अर्पणों के माध्यम से दिन की शुभ शुरुआत की जाती है।',
    bodyMr:
        'गृहस्थ जीवनात पंचोपचार देवपूजा ही दररोज भगवंताशी जोडण्याची सर्वात सुंदर व सोपी पद्धत आहे. गंध, पुष्प, धूप, दीप आणि नैवेद्य या पाच उपचारांतून दिवसाची सकारात्मक सुरुवात होते.',
    bodyEn:
        'Panchopachar is the five-step daily home worship—sandalwood paste, flowers, incense, lamp, and simple food offering—designed to anchor a busy household in stillness.',
  ),
  PujaBookEntry(
    id: 'vrat-sankashti',
    kind: PujaBookKind.vrat,
    titleHi: 'संकष्टी चतुर्थी व्रत विधि',
    titleMr: 'संकष्टी चतुर्थी व्रत व चंद्रोदय विधी',
    titleEn: 'Sankashti Chaturthi Vrat Guide',
    subtitleHi: 'कृष्ण पक्ष चतुर्थी • श्री गणेश व चंद्रोदय दर्शन',
    subtitleMr: 'वद्य चतुर्थी • गणपती पूजन व चंद्रोदय अर्घ्य',
    subtitleEn: 'Krishna Chaturthi • Ganesha Worship & Moonrise',
    timingHi: 'प्रत्येक मास की कृष्ण पक्ष चतुर्थी; पारणा रात्रि चंद्रोदय के बाद होती है।',
    timingMr: 'प्रत्येक महिन्यातील कृष्ण (वद्य) चतुर्थी; रात्री चंद्रोदयानंतर उपवास सोडतात.',
    timingEn: 'Every lunar month on Krishna Chaturthi; fast breaks after moonrise.',
    samagriHi: [
      '२१ ताजी दूर्वा (दूर्वा की कोंपलें) व लाल फूल',
      'मोदक या गुड़-नारियल के लड्डू का भोग',
      'चंदन, सिंदूर/कुमकुम, अक्षत व धूप-दीप',
      'चंद्रोदय अर्घ्य के लिए जल भरा ताम्र पात्र',
    ],
    samagriMr: [
      '२१ ताज्या दूर्वा व लाल जास्वंदाचे फूल',
      'उकडीचे मोदक किंवा गूळ-खोबऱ्याचा नैवेद्य',
      'अष्टगंध, शेंदूर, अक्षता व निरांजन',
      'रात्री चंद्राला अर्घ्य देण्यासाठी पळी-भांडे व दूध-पाणी',
    ],
    samagriEn: [
      '21 fresh durva blades and red hibiscus flowers',
      'Steamed modak or simple jaggery-coconut laddus',
      'Sandalwood paste, kumkum, rice, and diya',
      'Water vessel for evening moonrise arghya',
    ],
    stepsHi: [
      'प्रातः संकल्प: स्नान के बाद हाथ में जल लेकर संकष्टी चतुर्थी व्रत का संकल्प करें।',
      'दिन भर उपवास: स्वास्थ्य के अनुसार फल, दूध या सात्विक फलाहार लें; व्यर्थ विवाद से बचें।',
      'संध्या गणेश पूजा: सायंकाल पुनः गणेश जी को दूर्वा व अथर्वशीर्ष पाठ अर्पित करें।',
      'चंद्रोदय अर्घ्य: अपने नगर के पंचांग समय पर चंद्र दर्शन कर जल-पुष्प का अर्घ्य दें।',
      'प्रसाद व पारणा: मोदक का भोग लगाकर भगवान को प्रणाम करें व सात्विक भोजन ग्रहण करें।',
    ],
    stepsMr: [
      'सकाळचा संकल्प: स्नान करून श्री गणेशासमोर संकष्टी चतुर्थी व्रताचा संकल्प करावा.',
      'सात्विक उपवास: प्रकृतीनुसार फळे, दूध किंवा हलका फलाहार घ्यावा; मनात नामस्मरण ठेवावे.',
      'सायंकाळची गणेश पूजा: गणपतीला २१ दूर्वा वाहून गणपती अथर्वशीर्ष व संकटनाशन स्तोत्र म्हणावे.',
      'चंद्रोदय दर्शन व अर्घ्य: पंचांगातील चंद्रोदयाच्या वेळी चंद्राचे दर्शन घेऊन अर्घ्य द्यावे.',
      'महाप्रसाद व पारणा: उकडीचे मोदक किंवा सात्विक नैवेद्य दाखवून उपवास सोडावा.',
    ],
    stepsEn: [
      'Morning resolve: Bathe and take a quiet sankalpa before Ganesha.',
      'Gentle fasting: Take fruits, water, or light satvik food according to your health.',
      'Evening puja: Offer 21 durva blades and recite Ganapati Atharvashirsha.',
      'Moonrise arghya: Check local moonrise time in the Panchang and offer water to the moon.',
      'Break the fast: Share modak or prasad with the family before eating supper.',
    ],
    sankalpMantra: 'ॐ गं गणपतये नमः । विघ्नहर्ता श्री महागणपतये नमः ॥',
    guidanceHi:
        'गर्भवती महिलाएँ, बुजुर्ग या मधुमेह से पीड़ित व्यक्ति कठिन निराहार न करें; सात्विक अल्पाहार सहित गणेश स्मरण भी पूर्ण फलदायी है।',
    guidanceMr:
        'ज्येष्ठ नागरिक, गर्भवती महिला किंवा आजारी व्यक्तींनी कडक निर्जळ उपवास न करता सात्विक फलाहार घ्यावा.',
    guidanceEn:
        'Elders, pregnant women, and anyone on medication should avoid strict waterless fasting; mindful prayer with nourishing light food is completely honoring.',
    bodyHi:
        'संकष्टी चतुर्थी को विघ्नों को हरने वाली चतुर्थी कहा जाता है। मंगलवार को पड़ने पर इसे अंगारकी संकष्टी कहते हैं। यह व्रत धैर्य, संयम और विघ्नहर्ता के प्रति विश्वास का प्रतीक है।',
    bodyMr:
        'संकष्टी चतुर्थी म्हणजे सर्व अडचणी आणि संकटे दूर करणारी चतुर्थी. मंगळवारी येणारी संकष्टी ही अंगारकी चतुर्थी मानली जाते. संपूर्ण दिवस सात्विकता पाळून रात्री चंद्रोदयानंतर पारणा केली जाते.',
    bodyEn:
        'Observed every Krishna Chaturthi (and revered as Angaraki when falling on Tuesday), Sankashti combines Ganesha devotion with calm evening moon-watching.',
  ),
  PujaBookEntry(
    id: 'vrat-ekadashi',
    kind: PujaBookKind.vrat,
    titleHi: 'एकादशी व्रत व पारणा विधि',
    titleMr: 'एकादशी व्रत, तुळस पूजन व पारणा विधी',
    titleEn: 'Ekadashi Vrat & Parana Guide',
    subtitleHi: 'शुक्ल व कृष्ण पक्ष एकादशी • श्री विष्णु एवं वारकरी परंपरा',
    subtitleMr: 'आषाढी-कार्तिकी व नित्य एकादशी • विठ्ठल-विष्णू भक्ती',
    subtitleEn: 'Bi-monthly Lunar Discipline • Vishnu & Pandharpur Tradition',
    timingHi: 'पंचांग के अनुसार स्मार्त/भागवत एकादशी; द्वादशी को सूर्योदय के बाद पारणा।',
    timingMr: 'पंचांगानुसार एकादशी तिथी; दुसऱ्या दिवशी द्वादशीला सूर्योदयानंतर पारणा.',
    timingEn: 'On the Panchang Ekadashi day; break the fast next morning during Dwadashi.',
    samagriHi: [
      'तुलसी दल (द्वादशी या एक दिन पूर्व तोड़े हुए पत्तों सहित)',
      'पीले पुष्प, हल्दी-चंदन व पंचामृत',
      'धूप, घी का दीपक एवं श्री विष्णु सहस्रनाम या हरिपाठ',
      'दान के लिए अन्न या फल',
    ],
    samagriMr: [
      'आदल्या दिवशी काढलेली तुळशीची पाने व मंजिरी',
      'पिवळी फुले, गोपीचंदन, हळद-कुंकू व पंचामृत',
      'निरांजन, धूप व हरिपाठ / विष्णू सहस्रनाम पोथी',
      'द्वादशीस गरिबांना देण्यासाठी धान्य किंवा फळदान',
    ],
    samagriEn: [
      'Fresh tulsi leaves gathered respectfully the day prior',
      'Yellow flowers, sandalwood paste, and panchamrit',
      'Ghee diya, dhoop, and Haripath or Vishnu Sahasranam text',
      'Grain or fruit kept aside for morning dana',
    ],
    stepsHi: [
      'दशमी की पूर्व संध्या: हल्का सात्विक भोजन कर रात्रि को शांत विश्राम करें।',
      'एकादशी प्रातः पूजा: स्नान कर श्री हरि या विठ्ठल के चरणों में तुलसी व पीले पुष्प चढ़ाएँ।',
      'संयम व भजन: दिन में भजन, कीर्तन, हरिपाठ या विष्णु नाम जप करें और अन्न से विराम रखें।',
      'द्वादशी पारणा: अगले दिन प्रातः स्नान के बाद तुलसी जल एवं सात्विक भोजन से व्रत पूर्ण करें।',
    ],
    stepsMr: [
      'दशमीची पूर्वतयारी: दशमीस रात्री हलके व सात्विक भोजन घेऊन शुद्ध आचरणाचा संकल्प करावा.',
      'एकादशीची सकाळची पूजा: श्री विठ्ठल-रुक्मिणी किंवा महाविष्णूस पंचामृत, पिवळी फुले व तुळशीपत्र अर्पण करावे.',
      'नामस्मरण व हरिपाठ: दिवसभर अन्नत्याग किंवा फलाहार करून हरिपाठ, अभंग व विष्णुनामस्मरण करावे.',
      'द्वादशीची पारणा: दुसऱ्या दिवशी द्वादशीस सूर्योदयानंतर तुळशीतीर्थ घेऊन व दान देऊन उपवास सोडावा.',
    ],
    stepsEn: [
      'Dashami eve: Eat a light, simple dinner and rest early.',
      'Morning worship: Offer yellow flowers, panchamrit, and tulsi to Shri Vishnu or Vitthal.',
      'Mindful day: Step back from heavy grains, devote quiet time to Haripath, bhajans, or reading.',
      'Dwadashi Parana: Next morning within the Panchang parana window, offer gratitude and share a meal.',
    ],
    sankalpMantra: 'ॐ नमो भगवते वासुदेवाय । रामकृष्ण हरी जय जय रामकृष्ण हरी ॥',
    guidanceHi:
        'एकादशी के दिन तुलसी के पत्ते न तोड़ें; पूजा हेतु एक दिन पूर्व ही सूखे या गिरे हुए स्वच्छ पत्ते सहेज लें।',
    guidanceMr:
        'एकादशीला तुळशीची पाने तोडू नयेत; आदल्या दिवशीच पूजेसाठी पाने आणून ठेवावीत. तसेच आजारी व्यक्तींनी फलाहार घेऊन व्रत पाळावे.',
    guidanceEn:
        'Avoid plucking tulsi leaves on Ekadashi itself; collect them the evening before. Those on medication may keep a fruit-and-milk fast.',
    bodyHi:
        'महीने में दो बार आने वाली एकादशी तन और मन दोनों को विश्राम देने का वैदिक अनुशासन है। महाराष्ट्र की वारकरी परंपरा में आषाढ़ी व कार्तिकी एकादशी का विशेष महत्व है।',
    bodyMr:
        'महिन्यातून दोनदा येणारी एकादशी म्हणजे शरीराला विश्रांती आणि मनाला भगवंताशी जोडणारी साधना आहे. महाराष्ट्रात आषाढी आणि कार्तिकी एकादशीला पंढरीच्या वारीसह या व्रताचे अनन्यसाधारण महत्त्व आहे.',
    bodyEn:
        'Observed twice each lunar month, Ekadashi rests the digestive system and renews focus through bhajan, Haripath, and charity.',
  ),
  PujaBookEntry(
    id: 'vrat-satyanarayan',
    kind: PujaBookKind.vrat,
    titleHi: 'श्री सत्यनारायण पूजा पद्धति',
    titleMr: 'श्री सत्यनारायण महापूजा व प्रसादाची विधी',
    titleEn: 'Satyanarayan Puja Paddhati',
    subtitleHi: 'पूर्णिमा, संक्रांति व गृह मंगल अवसर • ५ अध्याय कथा क्रम',
    subtitleMr: 'पौर्णिमा, संक्रांत व कौटुंबिक मंगल प्रसंगी • सत्यनारायण पूजा',
    subtitleEn: 'Purnima & Auspicious Home Gatherings • Complete Flow',
    timingHi: 'पूर्णिमा, एकादशी, संक्रांति या किसी भी शुभ कार्य के बाद प्रदोष/संध्या काल में।',
    timingMr: 'पौर्णिमा, एकादशी किंवा कोणत्याही शुभ कार्यक्रमानंतर सायंकाळी.',
    timingEn: 'On Purnima, Sankranti, or auspicious family milestones—often in the evening.',
    samagriHi: [
      'लकड़ी का चौरंग, पीला स्वच्छ वस्त्र व गेहूँ/चावल का कलश',
      'केले के पत्ते या आम के पल्लव (चौरंग सजावट हेतु)',
      'तुलसी दल, पंचामृत (दूध, दही, घी, शहद, शक्कर)',
      'सपाद भक्ष्य (गेहूँ का आटा या सूजी, घी, शक्कर, दूध व केला मिश्रित प्रसाद)',
      'गणेश, नवग्रह व कुलदेवता स्मरण हेतु सुपारी, हल्दी-कुमकुम, पुष्प',
    ],
    samagriMr: [
      'चौरंग, पिवळे स्वच्छ वस्त्र आणि तांदूळ/गहू असलेला तांब्याचा कलश',
      'केळीचे खांब किंवा आंब्याची डहाळी (मंडप सजावटीसाठी)',
      'तुळशीपत्रे, पंचामृत व चंदन-अक्षता',
      'सपाद भक्ष्याचा प्रसादाचा शिरा (रवा, तूप, साखर, दूध व केळे)',
      'सुपारी, हळद-कुंकू, फुले व निरांजन-कापूर',
    ],
    samagriEn: [
      'Low wooden chowrang draped in yellow cloth with a kalash and mango leaves',
      'Banana stalks or fresh mango leaves for the simple canopy',
      'Tulsi leaves, panchamrit, flowers, and sandalwood paste',
      'Satvik Sapad Bhaksha prasad (semolina/wheat halwa with ghee, milk, sugar, banana)',
      'Supari for Ganapati invocation, diya, camphor, and katha booklet',
    ],
    stepsHi: [
      'चौरंग व कलश स्थापना: पूर्व-पश्चिम दिशा में पीला आसन बिछाकर जल व आम्रपल्लव सहित कलश रखें।',
      'प्रथम गणेश व नवग्रह वंदन: सुपारी पर श्री गणेश का आवाहन कर निर्विघ्न पूजा का संकल्प लें।',
      'सत्यनारायण पूजन: भगवान विष्णु के चित्र या प्रतिमा का पंचामृत स्नान कराकर पीले पुष्प व तुलसी चढ़ाएँ।',
      'पाँच अध्याय कथा श्रवण: परिवार व अतिथियों सहित सत्यनारायण कथा के पाँचों अध्यायों का पाठ सुनें।',
      'आरती व प्रसाद वितरण: सपाद भक्ष्य का भोग लगाकर आरती करें और सभी को समान भाव से प्रसाद बाँटें।',
    ],
    stepsMr: [
      'चौरंग व कलश मांडणी: पिवळ्या वस्त्रावर तांदळाची रास करून त्यावर आंब्याच्या डहाळ्यासह कलश स्थापन करावा.',
      'गणपती व नवग्रह पूजन: प्रथम विघ्नहर्ता श्री गणेशाचे पूजन करून व्रताचा संकल्प करावा.',
      'श्री सत्यनारायण पूजन: भगवान विष्णूच्या प्रतिमेस पंचामृत व तुळशीपत्रे अर्पण करून षोडशोपचार किंवा पंचोपचार पूजा करावी.',
      'पाच अध्यायांची कथा: कुटुंब व स्नेहींसमवेत सत्यनारायण कथेचे पाचही अध्याय शांतपणे ऐकावेत.',
      'आरती व तीर्थ-प्रसाद: शिऱ्याचा नैवेद्य दाखवून आरती करावी व सर्वांना समान प्रेमाने प्रसाद वाटावा.',
    ],
    stepsEn: [
      'Set the altar: Drape a clean table in yellow cloth and establish a water kalash topped with mango leaves.',
      'Invoke Ganesha: Begin with Ganesha worship to bless the gathering.',
      'Vishnu Archana: Offer panchamrit, yellow flowers, and tulsi leaves to Lord Satyanarayan.',
      'Listen to the five chapters: Read or listen to all five katha chapters together as a family.',
      'Aarti & Shared Prasad: Offer the sweet sheera naivedya, perform aarti, and share prasad warmly with everyone present.',
    ],
    sankalpMantra: 'ॐ नमो भगवते सत्यनारायणाय । सत्यं वद धर्मं चर ॥',
    guidanceHi:
        'सत्यनारायण पूजा का मुख्य संदेश सत्य आचरण, दिए हुए वचन का पालन तथा अतिथि-सत्कार में किसी प्रकार का भेदभाव न करना है।',
    guidanceMr:
        'सत्यनारायण पूजेचा खरा संदेश म्हणजे सत्याचे आचरण, दिलेले वचन पाळणे आणि आलेल्या प्रत्येक अतिथीचा भेदभाव न करता सन्मान करणे.',
    guidanceEn:
        'The heart of Satyanarayan puja is truthfulness in daily dealings, keeping promises, and sharing prasad equally with guests.',
    bodyHi:
        'गृह-प्रवेश, सफलता, संतान-जन्म या पूर्णिमा के दिन घर में सुख-शांति के लिए सत्यनारायण महापूजा की जाती है। यह पूरे परिवार व पड़ोस को एक साथ जोड़ने वाला सरल वैदिक अनुष्ठान है।',
    bodyMr:
        'नवीन घरात प्रवेश, सुख-समृद्धी किंवा पौर्णिमेच्या निमित्ताने घरात शांतता व कृतज्ञता व्यक्त करण्यासाठी श्री सत्यनारायणाची महापूजा केली जाते.',
    bodyEn:
        'Performed on Purnima or joyful family milestones, Satyanarayan puja gathers relatives and neighbors around shared storytelling, devotion, and prasad.',
  ),
  PujaBookEntry(
    id: 'vrat-pradosh',
    kind: PujaBookKind.vrat,
    titleHi: 'प्रदोष व्रत विधि',
    titleMr: 'प्रदोष व्रत व संध्या शिवपूजन विधी',
    titleEn: 'Pradosh Vrat Guide',
    subtitleHi: 'शुक्ल व कृष्ण पक्ष त्रयोदशी • सूर्यास्त कालीन शिव आराधना',
    subtitleMr: 'त्रयोदशी तिथी • प्रदोष काळातील शिव आराधना',
    subtitleEn: 'Trayodashi Twilight • Evening Shiva Worship',
    timingHi: 'सूर्यास्त से लगभग ४५ मिनट पूर्व से ४५ मिनट बाद का प्रदोष काल श्रेष्ठ है।',
    timingMr: 'सूर्यास्ताच्या आधी सुमारे ४५ मिनिटे ते नंतर ४५ मिनिटे हा प्रदोष काळ श्रेष्ठ मानतात.',
    timingEn: 'Observed around sunset (roughly 45 minutes before and after dusk on Trayodashi).',
    samagriHi: [
      'ताँबे के लोटे में स्वच्छ जल व कच्चा दूध',
      'तीन पत्तियों वाले अखंड बिल्वपत्र व सफेद फूल',
      'सफेद चंदन या भस्म व घी का दीपक',
    ],
    samagriMr: [
      'तांब्याच्या कलशात स्वच्छ जल व कच्चे दूध',
      'तीन पानांचे अखंड बेलपत्र व पांढरी फुले',
      'भस्म, पांढरे चंदन व तुपाचा दिवा',
    ],
    samagriEn: [
      'Pure water and raw milk for abhishekam',
      'Unbroken three-leaved bilva leaves and white flowers',
      'Sacred vibhuti (bhasma), white sandalwood paste, and ghee diya',
    ],
    stepsHi: [
      'संध्या स्नान: प्रदोष काल से पूर्व स्नान कर स्वच्छ वस्त्र धारण करें।',
      'शांतिपूर्वक अभिषेक: शिवलिंग पर जल व दूध की पतली धार से ॐ नमः शिवाय जपते हुए अभिषेक करें।',
      'बिल्वपत्र अर्पण: चंदन लगाकर बिल्वपत्र अर्पित करें और शिव चालीसा या महामृत्युंजय मंत्र पढ़ें।',
      'सात्विक भोजन: आरती के पश्चात् संध्या को हल्का सात्विक भोजन ग्रहण करें।',
    ],
    stepsMr: [
      'प्रदोष पूर्व स्नान: सायंकाळी प्रदोष काळापूर्वी स्नान करून स्वच्छ वस्त्र परिधान करावे.',
      'शिवाभिषेक: महादेवाच्या पिंडीवर जल व दुधाचा अभिषेक करताना ॐ नमः शिवाय जप करावा.',
      'बेलपत्र अर्पण: भस्म लावून तीन पानांचे बेलपत्र वाहावे व शिव स्तोत्र वाचावे.',
      'आरती व अल्पोपहार: आरती करून संध्याकाळी सात्विक व शांत भोजन करावे.',
    ],
    stepsEn: [
      'Evening wash: Bathe before sunset and wear fresh, light clothing.',
      'Gentle abhishekam: Pour water slowly over the Shiva lingam while chanting Om Namah Shivaya.',
      'Offer Bilva: Apply bhasma, offer bilva leaves, and recite Shiv Chalisa or Mahamrityunjaya.',
      'Twilight meal: Close with evening aarti and take simple satvik food.',
    ],
    sankalpMantra: 'ॐ नमः शिवाय । कर्पूरगौरं करुणावतारम् संसारसारं भुजगेन्द्रहारम् ॥',
    guidanceHi:
        'सोमवार को सोमप्रदोष, मंगलवार को भौमप्रदोष और शनिवार को शनिप्रदोष का विशेष महत्व पंचांग में देखा जाता है।',
    guidanceMr:
        'सोमवारी येणारा सोमप्रदोष, मंगळवारी भौमप्रदोष व शनिवारी शनिप्रदोष विशेष फलदायी मानला जातो.',
    guidanceEn:
        'Note Monday (Som), Tuesday (Bhaum), and Saturday (Shani) Pradosh dates directly from the Panchang.',
    bodyHi:
        'हर महीने दोनों पक्षों की त्रयोदशी को सूर्यास्त वेला में भगवान शिव व माता पार्वती की उपासना का प्रदोष व्रत किया जाता है। यह दिनभर के परिश्रम के बाद संध्या शांति प्रदान करता है।',
    bodyMr:
        'प्रत्येक महिन्याच्या दोन्ही पक्षांतील त्रयोदशीला सायंकाळच्या प्रदोष काळात शिव-पार्वतीची पूजा केली जाते. मनाला शांती आणि स्थैर्य देणारे हे अत्यंत साधे व प्रभावी व्रत आहे.',
    bodyEn:
        'Pradosh Vrat marks each Trayodashi twilight with calm Shiva-Parvati worship, turning the transition from day to night into quiet contemplation.',
  ),
  PujaBookEntry(
    id: 'vrat-shivratri',
    kind: PujaBookKind.vrat,
    titleHi: 'महाशिवरात्रि व चार प्रहर पूजा विधि',
    titleMr: 'महाशिवरात्री व चार प्रहर पूजा विधी',
    titleEn: 'Maha Shivaratri Puja Guide',
    subtitleHi: 'फाल्गुन / माघ कृष्ण चतुर्दशी • निशीथ काल व रात्रि जागरण',
    subtitleMr: 'माघ वद्य चतुर्दशी • चार प्रहर अभिषेक व जागरण',
    subtitleEn: 'Shivaratri Chaturdashi • Four-Prahar Night Worship',
    timingHi: 'रात्रि के निशीथ काल और चार प्रहरों (सायं ६ से प्रातः ६) में पंचांग अनुसार।',
    timingMr: 'माघ वद्य चतुर्दशीच्या रात्री चार प्रहरांत आणि निशीथ काळात.',
    timingEn: 'On Shivaratri night through the Nishita hour and four 3-hour night watches.',
    samagriHi: [
      'गंगाजल, शुद्ध जल, कच्चा दूध व दही/शहद (पंचामृत)',
      'बिल्वपत्र, धतूरे का पुष्प या आंक के फूल (उपलब्धता अनुसार)',
      'चंदन, भस्म, रुद्राक्ष माला व अखंड घी का दीपक',
      'बेर, सिंघाड़ा या मौसमी सात्विक फल',
    ],
    samagriMr: [
      'स्वच्छ पाणी, कच्चे दूध व पंचामृत',
      'ताजी बेलपत्रे, पांढरी फुले व धोतऱ्याचे फूल',
      'भस्म, चंदन, रुद्राक्ष माळ व तुपाचा दिवा',
      'बोर, रताळे किंवा सात्विक फळांचा नैवेद्य',
    ],
    samagriEn: [
      'Pure water, milk, curd, and honey for gentle abhishekam',
      'Fresh bilva leaves and white flowers',
      'Bhasma, sandalwood, rudraksha mala, and ghee lamp',
      'Seasonal fruits and simple satvik prasad',
    ],
    stepsHi: [
      'प्रातः व्रत संकल्प: दिन में सात्विक फलाहार व शांत चित्त से शिव नाम जप रखें।',
      'प्रथम प्रहर (सायं): जल व दूध से अभिषेक कर शिव-पार्वती वंदना करें।',
      'द्वितीय व निशीथ प्रहर (मध्यरात्रि): पंचामृत, बिल्वपत्र व रुद्र पाठ के साथ शांत ध्यान करें।',
      'तृतीय व चतुर्थ प्रहर (भोर): भोर की आरती और क्षमा प्रार्थना के साथ प्रातः व्रत का समापन करें।',
    ],
    stepsMr: [
      'सकाळी संकल्प: दिवसभर सात्विक आहार किंवा फलाहार ठेवून शांतपणे शिवस्मरण करावे.',
      'पहिला प्रहर (सायंकाळ): स्वच्छ जल व दुधाचा अभिषेक करून बेलपत्र अर्पण करावे.',
      'निशीथ व मधला प्रहर (मध्यरात्र): पंचामृत अभिषेक, पंचाक्षर जप आणि शांत ध्यान करावे.',
      'चौथा प्रहर (पहाट): पहाटे आरती व प्रार्थना करून दुसऱ्या दिवशी पारणा करावी.',
    ],
    stepsEn: [
      'Morning vow: Keep the day quiet with light satvik food and calm repetition of Shiva’s name.',
      'First & second watches: Offer evening water/milk abhishekam and bilva leaves.',
      'Midnight Nishita hour: Sit in silent meditation with Om Namah Shivaya and panchamrit.',
      'Dawn closing: Conclude at sunrise with aarti and peaceful gratitude.',
    ],
    sankalpMantra: 'ॐ नमः शिवाय । ॐ त्र्यम्बकं यजामहे सुगन्धिं पुष्टिवर्धनम् ॥',
    guidanceHi:
        'जागरण का अर्थ शोर करना नहीं, बल्कि जागृत ध्यान और विनम्र शिव-चिंतन है। विषैले फल या धतूरे के फल को बच्चों की पहुँच से दूर रखें।',
    guidanceMr:
        'शिवरात्रीचे जागरण म्हणजे शांत ध्यान आणि अंतर्मनाचे भान जपणे. पूजेतील धोतरा किंवा फळे लहान मुलांच्या हाती लागू देऊ नयेत.',
    guidanceEn:
        'Keep night vigils peaceful rather than noisy; ensure dhatura or thorny offerings stay out of children’s reach.',
    bodyHi:
        'महाशिवरात्रि शिव और शक्ति के मिलन तथा आंतरिक वैराग्य व संतुलन का महापर्व है। पूरे भारत में इस रात्रि को ध्यान, अभिषेक और पंचाक्षर साधना की सर्वोत्तम रात्रि माना जाता है।',
    bodyMr:
        'महाशिवरात्री ही आध्यात्मिक साधना, ध्यान आणि अंतःशुद्धीची सर्वोत्तम रात्र मानली जाते. चार प्रहरांत साध्या पाण्याने व बेलपत्राने केलेला अभिषेकही अत्यंत पुण्यकारक असतो.',
    bodyEn:
        'Maha Shivaratri celebrates inner stillness, balance, and quiet night meditation through four serene watches of water and bilva worship.',
  ),
  PujaBookEntry(
    id: 'vrat-shravan-somvar',
    kind: PujaBookKind.vrat,
    titleHi: 'श्रावण सोमवार व शिवामूठ व्रत',
    titleMr: 'श्रावण सोमवार व शिवामूठ पूजन विधी',
    titleEn: 'Shravan Somvar & Shiva Muth Guide',
    subtitleHi: 'श्रावण मास के सोमवार • मौसमी सात्विक संयम व शिव पूजा',
    subtitleMr: 'श्रावण महिना • सोमवार उपवास व पाच प्रकारच्या शिवामूठी',
    subtitleEn: 'Sacred Shravan Mondays • Traditional Shiva Muth Grains',
    timingHi: 'श्रावण मास के प्रत्येक सोमवार प्रातः स्नान के बाद या प्रदोष वेला में।',
    timingMr: 'श्रावण महिन्यातील प्रत्येक सोमवारी सकाळी किंवा सायंकाळी.',
    timingEn: 'Every Monday of the lunar Shravan month (check Amant/Purnimant Panchang).',
    samagriHi: [
      'चावल, तिल, मूँग, जौ व सत्तू (सोमवार क्रम से मुट्ठी भर अनाज)',
      'बिल्वपत्र, श्वेत पुष्प, जल एवं दूध',
      'चंदन व घी का दीपक',
    ],
    samagriMr: [
      'तांदूळ (१ला), तीळ (२रा), मूग (३रा), जव (४था) व सातू (५वा सोमवार) — शिवामूठ',
      'ताजी बेलपत्रे, पांढरी फुले, स्वच्छ पाणी व दूध',
      'चंदन, भस्म व तुपाचा दिवा',
    ],
    samagriEn: [
      'Shiva Muth handfuls by Monday: rice, sesame, green moong, barley, roasted gram flour',
      'Fresh bilva leaves, white flowers, pure water, and milk',
      'Sandalwood paste, vibhuti, and ghee lamp',
    ],
    stepsHi: [
      'प्रातः स्नान व शिव अभिषेक: शिवलिंग या चित्र पर शीतल जल अर्पित करें।',
      'शिवामूठ अर्पण (क्रमशः): पहले सोमवार चावल, दूसरे तिल, तीसरे मूँग, चौथे जौ और पाँचवें सोमवार होने पर सत्तू अर्पित करें।',
      'संध्या नक्त भोजन: दिन में भक्ति-भाव से उपवास रख सूर्यास्त के बाद एक समय सात्विक भोजन करें।',
    ],
    stepsMr: [
      'सकाळी स्नान व शिवाभिषेक: शंकराच्या पिंडीवर अभिषेक करून बिल्वपत्र व पांढरी फुले अर्पण करावीत.',
      'शिवामूठ अर्पण: १ल्या सोमवारी तांदूळ, २ऱ्या तीळ, ३ऱ्या मूग, ४थ्या जव आणि ५व्या सोमवारी सातूची मूठ अर्पण करावी.',
      'सायंकाळी भोजन: दिवसभर उपवास किंवा फलाहार करून सायंकाळी शिवआरतीनंतर सात्विक भोजन करावे.',
    ],
    stepsEn: [
      'Morning abhishekam: Offer cool water and fresh bilva leaves to Lord Shiva.',
      'Shiva Muth offering: Offer a clean handful of grain specific to that Monday of Shravan.',
      'Mindful evening meal: Break the daytime fast after sunset aarti with light satvik food.',
    ],
    sankalpMantra: 'शिवाय नमः शिवामूठ अर्पयामि । हर हर महादेव ॥',
    guidanceHi:
        'शिवामूठ के बाद मंदिर या घर में अर्पित अनाज व्यर्थ न फेंकें; इसे स्वच्छ कर पक्षियों या जरूरतमंदों के लिए दान कर दें।',
    guidanceMr:
        'शिवामूठ म्हणून वाहिलेले धान्य वाया घालवू नये; स्वच्छ करून पक्ष्यांना किंवा अन्नदानासाठी द्यावे.',
    guidanceEn:
        'Never waste the Shiva Muth grain—collect it cleanly to feed birds or include in household grain charity.',
    bodyHi:
        'वर्षा ऋतु के श्रावण मास में प्रकृति हरी-भरी होती है और पाचन मंदाग्नि में रहता है। श्रावण सोमवार व्रत हमें हल्के सात्विक आहार और शिव-भक्ति के माध्यम से स्वास्थ्य व शांति देता है।',
    bodyMr:
        'श्रावण महिन्यातील निसर्गसौंदर्यात आणि पावसाळ्याच्या ऋतूत शरीर-मनाचे स्वास्थ्य जपण्यासाठी श्रावण सोमवार व शिवामूठ पूजनाची सुंदर परंपरा आहे.',
    bodyEn:
        'During monsoon Shravan, Monday fasts align seasonal dietary lightness with gratitude to Lord Shiva and traditional Shiva Muth grain offerings.',
  ),
  PujaBookEntry(
    id: 'vrat-karva-chauth',
    kind: PujaBookKind.vrat,
    titleHi: 'करवा चौथ व्रत व चंद्र अर्घ्य विधि',
    titleMr: 'करवा चौथ व्रत व चंद्रोदय अर्घ्य विधी',
    titleEn: 'Karva Chauth Vrat & Puja Guide',
    subtitleHi: 'कार्तिक कृष्ण चतुर्थी • परिवार व दांपत्य कल्याण व्रत',
    subtitleMr: 'कार्तिक कृष्ण चतुर्थी • दांपत्य सुख व चंद्रोदय पूजा',
    subtitleEn: 'Kartik Krishna Chaturthi • Evening Puja & Moonrise Arghya',
    timingHi: 'संध्या पूजा गोधूलि वेला में एवं व्रत पारणा पंचांग के चंद्रोदय समय पर।',
    timingMr: 'सायंकाळची कथा-पूजा व रात्री पंचांगातील चंद्रोदय वेळेस अर्घ्य.',
    timingEn: 'Evening katha before dusk; conclude at local Panchang moonrise.',
    samagriHi: [
      'मिट्टी या पीतल का करवा (जल सहित), दीपक व छलनी',
      'गौरी-गणेश तथा शिव-परिवार का चित्र',
      'रोली, अक्षत, मेहंदी, फूल व घर में बने सात्विक मीठे पकवान',
    ],
    samagriMr: [
      'मातीचा किंवा पितळेचा करुवा (पाण्याने भरलेला), दिवा व चाळणी',
      'शिव-पार्वती व श्री गणेशाचे चित्र',
      'कुंकू, अक्षता, फुले व घरगुती गोड पदार्थ',
    ],
    samagriEn: [
      'Clay or brass karva filled with clean water, diya, and sieve',
      'Picture of Lord Shiva, Parvati, and Ganesha',
      'Kumkum, flowers, rice, and homemade festive sweets',
    ],
    stepsHi: [
      'भोर की सरगी व संकल्प: यदि घर में रीति हो तो सूर्योदय से पूर्व बड़ों द्वारा दी गई सरगी ग्रहण कर संकल्प लें।',
      'संध्या समूह पूजा व कथा: अपराह्न या सायंकाल स्वच्छ वस्त्र पहनकर करवा चौथ की कथा सुनें और करवे फेरें।',
      'चंद्रोदय दर्शन व अर्घ्य: रात्रि में वास्तविक चंद्रमा के दर्शन कर छलनी से दीप व चंद्रमा देखें और जल का अर्घ्य दें।',
      'जल ग्रहण व भोजन: जीवनसाथी के हाथ से जल ग्रहण कर बड़ों का आशीर्वाद लें और साथ भोजन करें।',
    ],
    stepsMr: [
      'पहाटेची सरगी व संकल्प: सूर्योदयापूर्वी मोठ्यांच्या आशीर्वादाने हलका आहार घेऊन व्रताचा संकल्प करावा.',
      'सायंकाळी पूजा व कथा: गौरी-गणेशाचे पूजन करून करवा चौथची कथा ऐकावी.',
      'चंद्रोदय अर्घ्य: पंचांगातील वेळेनुसार चंद्र दर्शन घेऊन चाळणीतून चंद्र व दिवा पाहून अर्घ्य अर्पण करावे.',
      'पारणा व आशीर्वाद: जोडीदाराच्या हातून पाणी पिऊन व मोठ्यांचे आशीर्वाद घेऊन एकत्र भोजन करावे.',
    ],
    stepsEn: [
      'Pre-dawn start: Eat light sargi before sunrise where traditional, and set a calm resolve.',
      'Evening Puja & Katha: Gather in the late afternoon to worship Shiva-Parvati-Ganesha and listen to the story.',
      'Moonrise Arghya: At local moonrise, offer water to the real moon and view both moon and diya.',
      'Break the fast: Sip water offered with affection, honor elders, and dine together.',
    ],
    sankalpMantra: 'ॐ पार्वतीपतये हर हर महादेव । ॐ सोमाय चंद्रमसे नमः ॥',
    guidanceHi:
        'बादल होने पर कृत्रिम रोशनी से व्रत न खोलें, पंचांग का समय देखें। अस्वस्थ या गर्भवती महिलाएँ जल व फलाहार के साथ ही व्रत करें।',
    guidanceMr:
        'ढगाळ हवामान असल्यास पंचांगातील चंद्रोदयाची वेळ मानावी. आजारी किंवा गर्भवती महिलांनी पाण्याविना कडक उपवास टाळावा.',
    guidanceEn:
        'Wait for the Panchang moonrise time even under clouds. Health always comes first—never compromise water or nutrition during pregnancy or illness.',
    bodyHi:
        'करवा चौथ परस्पर विश्वास, स्नेह और परिवार की दीर्घायु की कामना का पावन व्रत है। उत्तर और पश्चिम भारत के अनेक परिवारों में यह पर्व उत्साह व आत्मीयता से मनाया जाता है।',
    bodyMr:
        'करवा चौथ हे परस्पर प्रेम, विश्वास आणि कुटुंबाच्या सुख-समृद्धीसाठी केले जाणारे पावन व्रत आहे.',
    bodyEn:
        'Karva Chauth brings families together in mutual care, patience, and evening moon-watching across Kartik Krishna Chaturthi.',
  ),
  PujaBookEntry(
    id: 'vrat-vat-purnima',
    kind: PujaBookKind.vrat,
    titleHi: 'वट पूर्णिमा / वट सावित्री व्रत',
    titleMr: 'वटपौर्णिमा (वटसावित्री) पूजन विधी',
    titleEn: 'Vat Purnima / Vat Savitri Guide',
    subtitleHi: 'ज्येष्ठ अमावस्या (उत्तर) • ज्येष्ठ पूर्णिमा (महाराष्ट्र व दक्षिण)',
    subtitleMr: 'ज्येष्ठ पौर्णिमा • वड पूजा व निसर्ग संवर्धन',
    subtitleEn: 'Jyeshtha Banyan Tradition • Eco-Mindful Tree Worship',
    timingHi: 'ज्येष्ठ मास की अमावस्या या पूर्णिमा को प्रातःकाल से दोपहर पूर्व तक।',
    timingMr: 'ज्येष्ठ पौर्णिमेच्या दिवशी सकाळी स्वच्छ वातावरणात वटवृक्षाची पूजा.',
    timingEn: 'Morning hours on Jyeshtha Amavasya (North) or Jyeshtha Purnima (Maharashtra).',
    samagriHi: [
      'जल कलश, हल्दी-कुमकुम, अक्षत व पुष्प',
      'कच्चा सूती धागा (केवल प्राकृतिक सूत)',
      'पाँच मौसमी फल (आम, जामुन, केला आदि) व हाथ का पंखा (सूप/बिजना)',
    ],
    samagriMr: [
      'पाण्याचा तांब्या, हळद-कुंकू, अक्षता व फुले',
      'फक्त नैसर्गिक पांढरा सुती दोरा (प्लास्टिक दोरा टाळावा)',
      'आंबा, जांभूळ, केळी अशी पाच फळे व बांबूचा हातपंखा',
    ],
    samagriEn: [
      'Water vessel, haldi-kumkum, flowers, and rice',
      'Unbleached natural cotton thread only',
      'Five seasonal fruits (mango, jamun) and a traditional palm fan',
    ],
    stepsHi: [
      'वृक्ष व प्रकृति वंदन: वटवृक्ष की जड़ों में थोड़ा जल अर्पित कर हल्दी-कुमकुम लगाएँ।',
      'सूत परिक्रमा: प्राकृतिक सूत लपेटते हुए सावित्री-सत्यवान के धैर्य का स्मरण कर ७ परिक्रमा करें।',
      'कथा श्रवण व वाण: सत्यवान-सावित्री की धर्मनिष्ठा की कथा सुनें और मौसमी फल व सुहाग सामग्री भेंट करें।',
    ],
    stepsMr: [
      'वटवृक्ष वंदन: वडाच्या मुळांशी पाणी घालून हळद-कुंकू व फळांचा नैवेद्य दाखवावा.',
      'सावित्री-सत्यवान स्मरण व प्रदक्षिणा: शुद्ध सुती दोरा गुंडाळून सात प्रदक्षिणा घालाव्यात.',
      'कथा व वाण: ज्येष्ठ महिलांना फळांचे वाण देऊन आशीर्वाद घ्यावेत व एका झाडाचे रोप लावण्याचा संकल्प करावा.',
    ],
    stepsEn: [
      'Honor the tree: Pour a little water at the banyan roots and apply turmeric and kumkum.',
      'Mindful parikrama: Walk seven slow rounds with pure cotton thread remembering Savitri’s resolve.',
      'Story & Gratitude: Listen to the Savitri-Satyavan narrative and share seasonal summer fruit.',
    ],
    sankalpMantra: 'ॐ सावित्र्यै नमः । वटवृक्षाय नमो नमः ॥',
    guidanceHi:
        'पेड़ की शाखाएँ या टहनियाँ घर लाकर न तोड़ें! यदि वटवृक्ष पास न हो तो गमले में एक नया वट या तुलसी पौधा रोपकर उसकी पूजा करें—यही सच्ची प्रकृति-भक्ति है।',
    guidanceMr:
        'कृपया झाडाच्या फांद्या तोडू नका! जवळ वड नसेल तर कुंडीत तुळस किंवा वडाचे नवीन रोप लावून त्याची पूजा करा आणि प्लॅस्टिक दोरा टाळा.',
    guidanceEn:
        'Never break living banyan branches to bring indoors! If no tree is nearby, plant a sapling or worship a potted plant at home and avoid synthetic nylon threads.',
    bodyHi:
        'वट सावित्री केवल एक कथा नहीं, बल्कि दीर्घायु देने वाले विशाल वटवृक्ष, पर्यावरण और कठिन समय में अडिग रहने वाले धैर्य की आराधना है।',
    bodyMr:
        'वटपौर्णिमा म्हणजे निसर्ग रक्षण, दीर्घायुष्य देणारा विशाल वड आणि संकटात न डगमगणाऱ्या सावित्रीच्या धैर्याचा उत्सव.',
    bodyEn:
        'Honoring both Savitri’s fearless wisdom and the life-giving banyan ecosystem, this summer observance connects household wellbeing with ecological care.',
  ),
  PujaBookEntry(
    id: 'vrat-pitru',
    kind: PujaBookKind.vrat,
    titleHi: 'पितृ पक्ष तर्पण व श्रद्धा नियम',
    titleMr: 'पितृपक्ष (महालय) व पूर्वज स्मरण विधी',
    titleEn: 'Pitru Paksha Remembrance Guide',
    subtitleHi: 'आश्विन कृष्ण पक्ष • पूर्वजों के प्रति कृतज्ञता व अन्नदान',
    subtitleMr: 'भाद्रपद वद्य पक्ष • पूर्वजांचे कृतज्ञता स्मरण व अन्नदान',
    subtitleEn: 'Ashwin/Bhadrapada Krishna Paksha • Ancestral Gratitude',
    timingHi: 'पूर्वज की मृत्यु तिथि या सर्वपितृ अमावस्या के दिन मध्याह्न से पूर्व।',
    timingMr: 'पूर्वजांच्या तिथीनुसार किंवा सर्वपित्री अमावास्येच्या दिवशी दुपारी.',
    timingEn: 'On the lunar tithi of a departed elder or on Sarvapitri Amavasya.',
    samagriHi: [
      'स्वच्छ जल, काले तिल व कुश या दूर्वा',
      'घर में शुद्धता से बना सादा सात्विक भोजन (खीर, भात, रोटी, सब्जी)',
      'गाय, कौए/पक्षी व जरूरतमंद के लिए निकाले गए भोजन के अंश',
    ],
    samagriMr: [
      'स्वच्छ पाणी, काळे तीळ व दर्भ/दूर्वा',
      'घरी प्रेमाने बनवलेला सात्विक नैवेद्य (खीर, भात, भाजी-भाकरी)',
      'गोग्रास, कावळा-पक्षी व अन्नदानासाठी वेगळे काढलेले अन्न',
    ],
    samagriEn: [
      'Clean water, black sesame seeds, and kusha/durva grass',
      'Simple home-cooked satvik meal (kheer, rice, dal, seasonal vegetables)',
      'Portions set aside for animals, birds, and someone in need',
    ],
    stepsHi: [
      'सात्विक प्रातः स्नान: घर में शांत, बिना क्रोध व विवाद का वातावरण रखें।',
      'सरल तर्पण: दक्षिण मुख कर जल व काले तिल अर्पित करते हुए अपने माता-पिता, दादा-दादी व समस्त ज्ञात-अज्ञात पूर्वजों को स्मरण करें।',
      'अन्नदान व पशु-पक्षी भाग: भोजन का प्रथम अंश गाय, पक्षियों एवं किसी भूखे व्यक्ति को सम्मानपूर्वक भेंट करें।',
    ],
    stepsMr: [
      'शांत व सात्विक सकाळ: घरात कोणताही कलह न ठेवता शांततेने पूर्वजांचे स्मरण करावे.',
      'साधे तर्पण: दक्षिण दिशेला तोंड करून काळे तीळ व पाण्याने पूर्वजांना कृतज्ञतेने अर्घ्य द्यावे.',
      'अन्नदान व भूतदया: घरी बनवलेल्या भोजनातील भाग गाय, पक्षी आणि गरजू व्यक्तीस प्रेमाने अर्पण करावा.',
    ],
    stepsEn: [
      'Calm household: Keep speech gentle and thank your ancestors for the life and values passed down.',
      'Simple tarpana: Facing South, offer water mixed with black sesame seeds in memory of departed elders.',
      'Feed and give: Share cooked food respectfully with animals, birds, and anyone in need—without lavish show.',
    ],
    sankalpMantra: 'ॐ पितृभ्यः स्वधायिभ्यः स्वधा नमः । ॐ शान्तिः शान्तिः शान्तिः ॥',
    guidanceHi:
        'शास्त्रों में श्रद्धा और करुणा ही मुख्य है; दिखावे या कर्ज लेकर किए गए भारी भोज से पूर्वज प्रसन्न नहीं होते।',
    guidanceMr:
        'पूर्वज स्मरणात अंतःकरणाची कृतज्ञता व गरजू व्यक्तीस केलेले अन्नदान महत्त्वाचे आहे; दिखाव्यासाठी कर्ज काढू नये.',
    guidanceEn:
        'Sincere gratitude and quiet feeding of the hungry are the soul of Shraddha—never borrow money for display.',
    bodyHi:
        'भाद्रपद पूर्णिमा के बाद आने वाले कृष्ण पक्ष के पंद्रह दिन उन पूर्वजों को स्मरण करने का समय हैं जिनके परिश्रम और आशीर्वाद से आज हमारा परिवार खड़ा है।',
    bodyMr:
        'पितृपक्ष म्हणजे आपल्या पूर्वजांनी केलेल्या कष्टांबद्दल आणि संस्कारांबद्दल कृतज्ञता व्यक्त करण्याचा कालावधी.',
    bodyEn:
        'These fifteen lunar days pause to honor parents, grandparents, and lineage elders through gratitude, humility, and feeding others.',
  ),
  PujaBookEntry(
    id: 'vrat-havan',
    kind: PujaBookKind.vrat,
    titleHi: 'गृह हवन एवं अग्निहोत्र सावधानियाँ',
    titleMr: 'घरगुती हवन व सुरक्षा मार्गदर्शन',
    titleEn: 'Home Havan Safety & Outline',
    subtitleHi: 'खुले व हवादार स्थान हेतु सरल पारिवारिक क्रम',
    subtitleMr: 'मोकळ्या जागेत करावयाची साधी हवन रचना',
    subtitleEn: 'Courtyard Household Outline • Ventilation First',
    timingHi: 'नवरात्रि अष्टमी-नवमी, दशहरा या प्रातःकाल खुले आँगन में।',
    timingMr: 'नवरात्री अष्टमी-नवमी किंवा सकाळी हवेशीर अंगणात.',
    timingEn: 'Morning hours on auspicious days like Ashtami/Navami in open courtyard air.',
    samagriHi: [
      'ताँबे या लोहे का सुरक्षित हवन कुंड व बालू/रेत की तह',
      'सूखी शुद्ध समिधा (आम/पलाश की लकड़ी), शुद्ध गाय का घी व हवन सामग्री (जौ, तिल)',
      'कपूर व जल की भरी बाल्टी (सुरक्षा हेतु अनिवार्य)',
    ],
    samagriMr: [
      'तांब्याचे किंवा लोखंडाचे हवनकुंड आणि खाली वाळूचा थर',
      'कोरड्या समिधा, शुद्ध गाईचे तूप, तीळ व जव',
      'कापूर तसेच सुरक्षेसाठी पाण्याने भरलेली बादली जवळ ठेवणे आवश्यक',
    ],
    samagriEn: [
      'Copper or iron havan kund resting on sand or fire-safe brick',
      'Dry mango twigs, pure cow ghee, sesame, barley, and camphor',
      'A full bucket of water kept within arm’s reach for safety',
    ],
    stepsHi: [
      'स्थान चयन: केवल खुले आँगन, बालकनी या पूरी तरह हवादार स्थान पर ही रेत बिछाकर कुंड रखें।',
      'अग्नि स्थापना: जल छिड़क कर गणेश व इष्ट का स्मरण करें और कपूर से समिधा प्रज्वलित करें।',
      'आहुति (११ या २१ बार): गायत्री मंत्र या इष्ट मंत्र के अंत में "स्वाहा" बोलकर थोड़ी सामग्री-घी अर्पित करें।',
      'पूर्णाहुति व शमन: अंतिम आहुति और शांति पाठ के बाद अग्नि स्वयं शांत होने दें; धुआँ बंद करें।',
    ],
    stepsMr: [
      'हवेशीर जागा: केवळ अंगणात किंवा खुल्या मोकळ्या हवेत खाली वाळू टाकून हवनकुंड ठेवावे.',
      'संकल्प व अग्नी प्रज्वलन: श्री गणेशाचे स्मरण करून कापराने समिधा प्रज्वलित कराव्यात.',
      'आहुती (११ किंवा २१ वेळा): गायत्री किंवा इष्ट मंत्राच्या शेवटी "स्वाहा" म्हणून थोडे तूप-तीळ अर्पण करावे.',
      'पूर्णाहुती व शांती पाठ: शेवटच्या आहुतीनंतर शांतपणे अग्नी विझू द्यावा; धूर त्रासदायक होणार नाही याची काळजी घ्यावी.',
    ],
    stepsEn: [
      'Choose open air: Never light a havan in a closed bedroom or near curtains; keep water handy.',
      'Invoke Ganesha & fire: Sprinkle water around the kund and kindle dry wood with camphor.',
      '11 or 21 oblations: Offer a pinch of sesame/ghee saying "Svaha" after Gayatri or your ishta mantra.',
      'Purnahuti & Cool down: Recite Shanti Path and wait until embers are completely cool.',
    ],
    sankalpMantra: 'ॐ भूर्भुवः स्वः तत्सवितुर्वरेण्यं... स्वाहा इदं गायत्र्यै इदं न मम ॥',
    guidanceHi:
        'बंद कमरे, एसी के नीचे, पर्दों के पास या अस्थमा/साँस के रोगियों के करीब हवन न करें। पूर्ण वैदिक अनुष्ठान योग्य आचार्य के मार्गदर्शन में ही करें।',
    guidanceMr:
        'बंद खोलीत, पडद्यांजवळ किंवा लहान मुलांच्या अगदी जवळ हवन करू नये. दमा/श्वसनाचा त्रास असल्यास धुरापासून दूर राहावे.',
    guidanceEn:
        'Avoid lighting fire indoors without full ventilation, near fabrics, or around people with respiratory sensitivities. For full Vedic rites, invite a qualified priest.',
    bodyHi:
        'यह रूपरेखा केवल घर में छोटे सात्विक हवन और सुरक्षा नियमों को समझने के लिए है। अग्नि को स्वच्छ रखकर संयमित आहुति देने से वातावरण शुद्ध होता है।',
    bodyMr:
        'ही मार्गदर्शिका घरच्या घरी साध्या व सुरक्षित हवनासाठी आहे. शुद्ध व कमी सामग्री वापरून शांत वातावरणात आहुती अर्पण कराव्यात.',
    bodyEn:
        'A practical household safety outline for small courtyard havans using minimal ghee, dry twigs, and attentive fire safety.',
  ),

  // ── MAJOR FESTIVALS (TYOHAR) ──────────────────────────────────────────────
  PujaBookEntry(
    id: 'tyohar-gudi-padwa',
    kind: PujaBookKind.tyohar,
    titleHi: 'गुड़ी पड़वा व चैत्र नवसंवत्सर',
    titleMr: 'गुढीपाडवा व मराठी नववर्ष स्वागत',
    titleEn: 'Gudi Padwa & Lunar New Year',
    subtitleHi: 'चैत्र शुक्ल प्रतिपदा • संवत्सरारंभ व कड़वा नीम-गुड़ प्रसाद',
    subtitleMr: 'चैत्र शुद्ध प्रतिपदा • गुढी उभारणी व कडुलिंब-गूळ प्रसाद',
    subtitleEn: 'Chaitra Shukla Pratipada • Sacred New Year',
    timingHi: 'सूर्योदय के ठीक बाद प्रातःकाल गुड़ी/कलश स्थापना व पंचांग श्रवण।',
    timingMr: 'सूर्योदयानंतर सकाळच्या शुभ वेळेत गुढी उभारणी व संवत्सर पूजन.',
    timingEn: 'Early morning right after sunrise on Chaitra Shukla Pratipada.',
    samagriHi: [
      'स्वच्छ बांस की छड़ी, रेशमी/साफ पीला-नारंगी वस्त्र व ताँबे का कलश',
      'नीम की कोमल पत्तियाँ, आम्रपल्लव व फूलों-बताशों की माला',
      'हल्दी-कुमकुम, अक्षत, रंगोली व घी का दीपक',
      'नीम, गुड़, जीरा व काली मिर्च से बना आरोग्य प्रसाद',
    ],
    samagriMr: [
      'स्वच्छ बांबूची काठी, रेशमी साडी/वस्त्र (खण) व तांब्या-पितळेचा कलश',
      'कडुलिंबाची डहाळी, आंब्याची पाने व साखरेच्या गाठींची माळ',
      'रांगोळी, हळद-कुंकू, अक्षता व निरांजन',
      'कडुलिंब, गूळ, मिरे व जिरे यांचा आयुर्वेदिक प्रसाद',
    ],
    samagriEn: [
      'Clean bamboo pole, bright cloth, and inverted copper/brass kalash',
      'Neem twigs, mango leaves, flower garland, and gathi sugar garland',
      'Haldi-kumkum, flowers, threshold rangoli, and morning lamp',
      'Seasonal neem-jaggery-pepper health prasad',
    ],
    stepsHi: [
      'प्रातः स्नान व तोरण: घर के प्रवेश द्वार पर रंगोली और आम के पत्तों का तोरण बाँधें।',
      'गुड़ी/ध्वज स्थापना: स्वच्छ वस्त्र, नीम-आम पल्लव व ताँबे के कलश सहित पूर्वोत्तर दिशा में गुड़ी स्थापित कर पूजा करें।',
      'आरोग्य प्रसाद: वर्ष भर सुख-दुःख में संतुलन की भावना से नीम-गुड़ प्रसाद ग्रहण करें।',
      'पंचांग व संकल्प: वर्ष का नया संवत्सर सुनकर अच्छे कर्मों और विद्या-अभ्यास का संकल्प लें।',
    ],
    stepsMr: [
      'सकाळी स्नान व रांगोळी: अंगणात सुंदर रांगोळी काढून दाराला आंब्याचे तोरण लावावे.',
      'गुढी उभारणी व पूजन: बांबूवर नवे वस्त्र, कडुलिंब, फुले व गाठी बांधून त्यावर कलश ठेवून गुढी उभारावी व हळद-कुंकू लावून पूजा करावी.',
      'कडुलिंब प्रसाद: कडू-गोड अनुभवांचे प्रतीक म्हणून कुटुंबासोबत कडुलिंब-गुळाचा प्रसाद घ्यावा.',
      'सूर्यास्तास गुढी उतरवणे: संध्याकाळी गोड नैवेद्य दाखवून आदराने गुढी खाली उतरवावी.',
    ],
    stepsEn: [
      'Clean entrance & toran: Wash the threshold, draw rangoli, and hang fresh mango leaves.',
      'Raise the Gudi: Tie clean silk/bright cloth, neem sprigs, flowers, and an inverted copper vessel; worship with haldi-kumkum.',
      'Neem-Jaggery Prasad: Taste bitter neem balanced with sweet jaggery as wisdom for life’s ups and downs.',
      'Lower at sunset: Offer evening food and respectfully lower the Gudi before nightfall.',
    ],
    sankalpMantra: 'ॐ श्री चैत्रशुक्लप्रतिपत्संवत्सराधिपतये नमः ।',
    guidanceHi:
        'इसी दिन से वासंतिक चैत्र नवरात्रि का भी प्रारंभ होता है। गुड़ी को सूर्यास्त के पूर्व सादर उतार लेना चाहिए।',
    guidanceMr:
        'याच दिवशी चैत्र नवरात्रीचाही प्रारंभ होतो. सायंकाळी सूर्यास्तापूर्वी आदराने गुढी उतरवून ठेवावी.',
    guidanceEn:
        'Also marks the opening day of Chaitra Navratri. Respectfully lower the Gudi before dusk.',
    bodyHi:
        'चैत्र शुक्ल प्रतिपदा भारतीय शालिवाहन संवत्सर का नववर्ष दिवस है। महाराष्ट्र में गुड़ी पड़वा, कर्नाटक-आंध्र में उगादि और कश्मीर में नवरेह के रूप में वसंत ऋतु के नव-उल्लास का स्वागत होता है।',
    bodyMr:
        'चैत्र शुद्ध प्रतिपदा म्हणजे शालिवाहन शकाचा पहिला दिवस आणि साडेतीन मुहूर्तांपैकी एक अत्यंत शुभ मुहूर्त. महाराष्ट्रात गुढीपाडवा म्हणून विजयाची आणि समृद्धीची गुढी उभारली जाते.',
    bodyEn:
        'Celebrated as Gudi Padwa in Maharashtra and Ugadi across southern India, Chaitra Shukla Pratipada welcomes the lunar New Year and spring harvest.',
  ),
  PujaBookEntry(
    id: 'tyohar-ram-navami',
    kind: PujaBookKind.tyohar,
    titleHi: 'श्री राम नवमी पूजन विधि',
    titleMr: 'श्री रामनवमी व मध्याह्न जन्मोत्सव विधी',
    titleEn: 'Shri Ram Navami Worship Guide',
    subtitleHi: 'चैत्र शुक्ल नवमी • दोपहर १२ बजे जन्मोत्सव आरती',
    subtitleMr: 'चैत्र शुद्ध नवमी • दुपारी १२ वाजता श्रीराम जन्मोत्सव',
    subtitleEn: 'Chaitra Shukla Navami • Noon Birth Celebration',
    timingHi: 'मध्याह्न काल (दोपहर लगभग १२:०० बजे) प्रभु श्रीराम जन्म आरती।',
    timingMr: 'दुपारी मध्याह्न काळात (१२ वाजता) श्रीराम जन्मोत्सव व सुंठवडा प्रसाद.',
    timingEn: 'Midday hour around 12:00 PM on Chaitra Shukla Navami.',
    samagriHi: [
      'श्रीराम दरबार चित्र या बालरूप प्रतिमा एवं छोटा पालना (यदि हो)',
      'तुलसी दल, पीले पुष्प, चंदन व अक्षत',
      'धनिया की पंजीरी या सोंठ-गुड़ (सुंठवडा) व पंचामृत',
    ],
    samagriMr: [
      'प्रभू श्रीरामांची प्रतिमा, तुळशीपत्रे व पिवळी फुले',
      'चंदन, अक्षता, धूप व निरांजन',
      'सुंठवडा प्रसाद (सुंठ व साखर/गूळ) तसेच पंचामृत व फळे',
    ],
    samagriEn: [
      'Shri Ram Darbar image, fresh tulsi leaves, and yellow flowers',
      'Sandalwood paste, rice, dhoop, and ghee lamp',
      'Traditional sunthavada (dry ginger & jaggery) or dhaniya panjiri & panchamrit',
    ],
    stepsHi: [
      'प्रातः पाठ: रामरक्षा स्तोत्र, सुंदरकांड या श्रीरामचरितमानस की चौपाइयों का शांत पाठ करें।',
      'मध्याह्न जन्म आरती (१२ बजे): "भये प्रगट कृपाला" या "श्रीरामचंद्र कृपालु भजु मन" गाकर शंख-घंटा नाद के साथ आरती करें।',
      'प्रसाद वितरण: सोंठ-धनिया पंजीरी एवं पानकम का भोग लगाकर सभी को प्रसाद बाँटें।',
    ],
    stepsMr: [
      'सकाळी स्तोत्र पठण: रामरक्षा स्तोत्र किंवा रामचरितमानस मधील प्रसंग शांतपणे वाचावेत.',
      'मध्याह्न जन्मोत्सव (दुपारी १२): श्रीराम जन्मसमयी शंख-घंटानाद करून आरती व राम स्तुती म्हणावी.',
      'सुंठवडा प्रसाद: सुंठवडा, पंचामृत व पन्ह्याचा नैवेद्य दाखवून सर्वांना प्रसाद वाटावा.',
    ],
    stepsEn: [
      'Morning reading: Recite Shri Ram Raksha Stotra or verses from Ramcharitmanas.',
      'Noon birth celebration: At midday, sing Shri Ramchandra Kripalu and wave aarti.',
      'Share cooling prasad: Distribute sunthavada, panchamrit, or panakam in warm spring gratitude.',
    ],
    sankalpMantra: 'श्रीरामचन्द्राय नमः । श्रीराम जय राम जय जय राम ॥',
    guidanceHi:
        'चैत्र नवमी चैत्र नवरात्रि की पूर्णाहुति का भी दिन है; रामजी के चरित्र से मर्यादा, सत्य और परिवार-धर्म की प्रेरणा लें।',
    guidanceMr:
        'रामनवमीला प्रभू श्रीरामांच्या एकवचनी, सत्यनिष्ठ आणि मर्यादाशील आचरणाचे अनुकरण करण्याचा संकल्प करावा.',
    guidanceEn:
        'Marks the culmination of Chaitra Navratri and celebrates integrity, restraint, and compassion.',
    bodyHi:
        'चैत्र मास की शुक्ल नवमी को मध्याह्न में अयोध्या नरेश भगवान श्रीराम का प्राकट्य दिवस बड़े श्रद्धा-भाव से मनाया जाता है।',
    bodyMr:
        'चैत्र शुद्ध नवमी हा मर्यादापुरुषोत्तम प्रभू श्रीरामांचा जन्मोत्सव संपूर्ण भारतात भक्तिभावाने साजरा केला जातो.',
    bodyEn:
        'Shri Ram Navami celebrates the noon birth anniversary of Shri Rama with scripture recitation, community kirtan, and cooling spring offerings.',
  ),
  PujaBookEntry(
    id: 'tyohar-hanuman-jayanti',
    kind: PujaBookKind.tyohar,
    titleHi: 'श्री हनुमान जन्मोत्सव पूजा विधि',
    titleMr: 'श्री हनुमान जन्मोत्सव (चैत्र पौर्णिमा)',
    titleEn: 'Shri Hanuman Jayanti Guide',
    subtitleHi: 'चैत्र शुक्ल पूर्णिमा • सूर्योदय जन्म व चमेली-सिंदूर अर्पण',
    subtitleMr: 'चैत्र पौर्णिमा • सूर्योदय जन्मोत्सव व शेंदूर-रुई माळ',
    subtitleEn: 'Chaitra Purnima • Sunrise Prayer & Strength',
    timingHi: 'चैत्र पूर्णिमा को सूर्योदय के समय प्रातः आरती एवं हनुमान चालीसा पाठ।',
    timingMr: 'चैत्र पौर्णिमेला सूर्योदयाच्या वेळी हनुमान जन्मोत्सव व मारुती स्तोत्र पठण.',
    timingEn: 'At sunrise on Chaitra Purnima, followed by Chalisa and community kirtan.',
    samagriHi: [
      'लाल फूल, तुलसी की माला और आक/मदार के पत्तों की माला',
      'चमेली का तेल व सिंदूर (प्रतिमा अनुसार), गुड़-चना या बेसन लड्डू',
      'घी का दीपक व हनुमान चालीसा / मारुति स्तोत्र',
    ],
    samagriMr: [
      'लाल फुले, तुळशीची पाने आणि रुईच्या पानांची माळ',
      'शेंदूर-तेल, गूळ-चणे किंवा बुंदी/बेसनाचे लाडू',
      'तुपाचा दिवा व हनुमान चालीसा / भीमरूपी मारुती स्तोत्र',
    ],
    samagriEn: [
      'Red flowers, tulsi garland, and clean calotropis leaves where customary',
      'Jasmine oil/sindoor where traditional, jaggery-gram or besan laddus',
      'Ghee diya with Hanuman Chalisa or Maruti Stotra',
    ],
    stepsHi: [
      'सूर्योदय आरती: भोर में स्नान कर "आरती कीजै हनुमान लला की" गाकर दीप जलाएँ।',
      'तुलसी व लड्डू अर्पण: हनुमान जी को तुलसी दल और श्रीराम नाम स्मरण के साथ लड्डू अर्पित करें।',
      'चालीसा / सुंदरकांड पाठ: हनुमान चालीसा या भीमरूपी मारुति स्तोत्र का शांतिपूर्ण पाठ करें।',
    ],
    stepsMr: [
      'सूर्योदय जन्मोत्सव: पहाटे सूर्योदयाच्या वेळी आरती करून हनुमानाचे स्मरण करावे.',
      'तुळस व लाडूचा नैवेद्य: श्रीरामांच्या नावाने तुळशीची पाने व लाडू-चणे अर्पण करावेत.',
      'चालीसा व मारुती स्तोत्र: हनुमान चालीसा व समर्थ रामदासकृत मारुती स्तोत्र म्हणावे.',
    ],
    stepsEn: [
      'Sunrise greeting: Light a diya at dawn and sing Aarti Keeje Hanuman Lala Ki.',
      'Offer Tulsi & Bhog: Remember Lord Rama as you offer tulsi leaves and simple gram-jaggery or laddus.',
      'Recite Chalisa: Read Hanuman Chalisa or Bhimarupi Maruti Stotra with calm focus.',
    ],
    sankalpMantra: 'मनोजवं मारुततुल्यवेगं जितेन्द्रियं बुद्धिमतां वरिष्ठम् । श्री हनुमते नमः ॥',
    guidanceHi:
        'हनुमान जी बल के साथ विनम्रता और सेवा के आदर्श हैं; इस दिन किसी अस्वस्थ या बुजुर्ग की निःस्वार्थ सहायता अवश्य करें।',
    guidanceMr:
        'हनुमानाप्रमाणेच बल, बुद्धी आणि विनयशीलता अंगी बाणवावी; या दिवशी एखाद्या गरजूची मदत करावी.',
    guidanceEn:
        'Hanuman embodies strength paired with humility—honor the day through practical service and self-discipline.',
    bodyHi:
        'चैत्र शुक्ल पूर्णिमा को सूर्योदय के समय श्री हनुमान जी का जन्मोत्सव मनाया जाता है। अखाड़ों, मंदिरों और घरों में चालीसा पाठ व प्रसाद वितरण होता है।',
    bodyMr:
        'चैत्र पौर्णिमेला सूर्योदयासमयी श्री हनुमान जन्मोत्सव साजरा होतो. बल, बुद्धी आणि भक्तीची प्रेरणा देणारा हा पवित्र दिवस आहे.',
    bodyEn:
        'Observed at sunrise on Chaitra Purnima (and in some southern traditions in Margashirsha), celebrating Hanuman’s fearless service to Shri Rama.',
  ),
  PujaBookEntry(
    id: 'tyohar-ganesh',
    kind: PujaBookKind.tyohar,
    titleHi: 'गणेश चतुर्थी व इको-फ्रेंडली विसर्जन',
    titleMr: 'श्री गणेशोत्सव प्रतिष्ठापना व शाडू माती विसर्जन',
    titleEn: 'Ganesh Chaturthi & Eco-Visarjan',
    subtitleHi: 'भाद्रपद शुक्ल चतुर्थी • शाडू मिट्टी व पर्यावरण-सुरक्षित पूजा',
    subtitleMr: 'भाद्रपद शुद्ध चतुर्थी • घरगुती प्रतिष्ठापना व पर्यावरणपूरक विसर्जन',
    subtitleEn: 'Bhadrapada Shukla Chaturthi • Clay Murti & Sacred Return',
    timingHi: 'पंचांग के मध्याह्न या प्रातः शुभ मुहूर्त में स्थापना; १.५, ५, ७ या अनंत चतुर्दशी को विसर्जन।',
    timingMr: 'पंचांगानुसार सकाळी ते दुपारच्या शुभ मुहूर्तात प्राणप्रतिष्ठापना व ठराविक दिवसांनी विसर्जन.',
    timingEn: 'Installed during morning/midday muhurat on Chaturthi; immersed on day 1.5, 5, 7, or Anant Chaturdashi.',
    samagriHi: [
      'केवल प्राकृतिक चिकनी/शाडू मिट्टी की गणेश प्रतिमा (पीओपी रहित)',
      '२१ दूर्वा, लाल जास्वंद/गुड़हल पुष्प, शमी पत्र व मोदक',
      'चंदन, हल्दी-कुमकुम, अक्षत व पंचामृत',
      'विसर्जन हेतु घर का स्वच्छ बड़ा पात्र/टब',
    ],
    samagriMr: [
      'फक्त नैसर्गिक शाडू मातीची श्री गणेश मूर्ती (पीओपी टाळावे)',
      '२१ ताज्या दूर्वा, लाल जास्वंद फूल, शमी व उकडीचे २१ मोदक',
      'अष्टगंध, हळद-कुंकू, अक्षता व पंचामृत',
      'विसर्जनासाठी घरचे स्वच्छ मोठे भांडे किंवा टाकी',
    ],
    samagriEn: [
      '100% natural clay (shadu mati) Ganesha murti—free of plaster of Paris or toxic paint',
      '21 blades of durva grass, red hibiscus flowers, and steamed modaks',
      'Sandalwood paste, haldi-kumkum, akshata, and panchamrit',
      'Clean household water tub for safe home immersion',
    ],
    stepsHi: [
      'स्थापना व प्राण-संकल्प: स्वच्छ पाटे पर चावल या गेहूँ बिछाकर मिट्टी के गणपति को विराजित करें।',
      'अथर्वशीर्ष व २१ दूर्वा: धूप-दीप जलाकर दूर्वा की इक्कीस पत्तियाँ तथा लाल पुष्प अर्पित करें।',
      'नित्य आरती व मोदक भोग: प्रतिदिन प्रातः-संध्या "सुखकर्ता दुःखहर्ता" व "जय गणेश देवा" आरती गाएँ।',
      'पर्यावरण-सुरक्षित विसर्जन: उत्तरपूजा के बाद घर के स्वच्छ पानी भरे टब में मिट्टी की मूर्ति का विसर्जन कर उस जल-मिट्टी को बगीचे या गमलों में डालें।',
    ],
    stepsMr: [
      'मूर्ती प्रतिष्ठापना: स्वच्छ चौरंगावर रांगोळी व तांदूळ ठेवून शाडू मातीच्या गणरायाची स्थापना करावी.',
      '२१ दूर्वा व अथर्वशीर्ष: दूर्वांच्या २१ जुड्या व लाल फूल वाहून गणपती अथर्वशीर्ष म्हणावे.',
      'दोन वेळा आरती व नैवेद्य: दररोज सकाळ-संध्याकाळ सुखकर्ता दुःखहर्ता व घालीन लोटांगण आरती म्हणावी.',
      'घरी पर्यावरणपूरक विसर्जन: उत्तरपूजा करून घरच्या स्वच्छ पाण्याच्या टाकीत विसर्जन करावे व विरघळलेली माती झाडांच्या कुंड्यांत घालावी.',
    ],
    stepsEn: [
      'Seat on the altar: Place the natural clay murti on clean grain and a decorated chowrang.',
      'Durva & Atharvashirsha: Offer 21 durva blades, red flowers, and recite Ganapati Atharvashirsha.',
      'Daily aarti & modak: Sing Sukhkarta Dukhharta morning and evening; offer fresh prasad.',
      'Eco-friendly visarjan: Dissolve natural clay respectfully in a clean home vessel and nourish garden plants with the clay water—never pollute rivers with POP.',
    ],
    sankalpMantra: 'गणपती बाप्पा मोरया, मंगलमूर्ती मोरया । ॐ गं गणपतये नमः ॥',
    guidanceHi:
        'प्लास्टर ऑफ पेरिस (PoP) व रासायनिक रंग नदियों व जलाशयों को दूषित करते हैं। शुद्ध शाडू मिट्टी एवं घर में विसर्जन ही सच्ची श्रीगणेश सेवा है।',
    guidanceMr:
        'पीओपीच्या मूर्ती व रासायनिक रंग पाण्याला प्रदूषित करतात. त्यामुळे शाडू मातीची मूर्ती आणि घरच्या घरी विसर्जन हाच सर्वोत्तम पर्याय आहे.',
    guidanceEn:
        'Protecting rivers and aquatic life honors Ganesha as the Lord of natural elements—always prefer unbaked natural clay and clean home immersion.',
    bodyHi:
        'भाद्रपद शुक्ल चतुर्थी से प्रारंभ होने वाला गणेशोत्सव बुद्धि, कला और सामुदायिक एकता का महोत्सव है।',
    bodyMr:
        'भाद्रपद शुद्ध चतुर्थीपासून सुरू होणारा श्री गणेशोत्सव म्हणजे भक्ती, कला आणि पर्यावरणाची जाणीव जपणारा महाराष्ट्राचा व भारताचा लोकोत्सव आहे.',
    bodyEn:
        'Ganeshotsav celebrates wisdom, music, and neighborhood fellowship from Bhadrapada Shukla Chaturthi through Anant Chaturdashi.',
  ),
  PujaBookEntry(
    id: 'tyohar-navratri',
    kind: PujaBookKind.tyohar,
    titleHi: 'शारदीय नवरात्रि व घटस्थापना विधि',
    titleMr: 'शारदीय नवरात्रौत्सव व घटस्थापना विधी',
    titleEn: 'Sharad Navratri & Ghatasthapana',
    subtitleHi: 'आश्विन शुक्ल प्रतिपदा से नवमी • शक्ति व अखंड ज्योत साधना',
    subtitleMr: 'अश्विन शुद्ध प्रतिपदा ते नवमी • घटस्थापना व देवी उपासना',
    subtitleEn: 'Ashwin Shukla 1–9 • Nine Sacred Nights of Shakti',
    timingHi: 'प्रतिपदा को अभिजीत या प्रातः शुभ मुहूर्त में घटस्थापना (पंचांग अनुसार)।',
    timingMr: 'अश्विन शुद्ध प्रतिपदेस सकाळी किंवा अभिजित मुहूर्तात घटस्थापना.',
    timingEn: 'Morning or Abhijit muhurat on Ashwin Shukla Pratipada; Ashtami/Navami Kanya Puja.',
    samagriHi: [
      'मिट्टी का बड़ा थाल, स्वच्छ बगीचे की मिट्टी व जौ/गेहूँ के बीज',
      'जल से भरा मिट्टी या ताँबे का कलश, आम्रपल्लव व जटा वाला नारियल',
      'माँ दुर्गा का चित्र, लाल चुनरी, अखंड घी/तिल तेल दीपक, पुष्प व नौ दिन की माला',
    ],
    samagriMr: [
      'मातीचा परात/पात्र, स्वच्छ माती व सप्तधान्य (गहू, जव, तांदूळ इत्यादी)',
      'पाण्याने भरलेला मातीचा घट, आंब्याची पाने व नारळ',
      'दुर्गा देवीची प्रतिमा, अखंड नंदादीप, झेंडू व ताज्या फुलांच्या माळा',
    ],
    samagriEn: [
      'Broad earthen tray, clean soil, and barley/mixed grain seeds (navadhanya)',
      'Water-filled clay/copper kalash, mango leaves, and coconut',
      'Devi picture, red cloth, steady oil/ghee lamp, and daily flower garland',
    ],
    stepsHi: [
      'खेतरी व घट स्थापना: मिट्टी में जौ बोकर बीच में जल कलश, आम के पत्ते व लाल कपड़े में लिपटा नारियल रखें।',
      'अखंड दीप या नित्य संध्या आरती: यदि अखंड ज्योत रखें तो सुरक्षा का पूरा ध्यान रखें; अन्यथा सुबह-शाम नियमित दीप व "जय अम्बे गौरी" आरती करें।',
      'नौ दिनों का नियम: प्रत्येक दिन सात्विक विचार, मातृ-शक्ति का सम्मान व देवी स्तुति का पाठ करें।',
      'अष्टमी / नवमी व कन्या पूजन: अष्टमी या नवमी को हवन, कन्या भोज तथा जौ के अंकुरों का श्रद्धा से विसर्जन करें।',
    ],
    stepsMr: [
      'घट व सप्तधान्य स्थापना: स्वच्छ परडीत माती पसरून सप्तधान्य पेरावे व मध्यभागी पाण्याचा घट व त्यावर आंब्याची पाने-नारळ ठेवावा.',
      'नऊ दिवसांची माळ व आरती: दररोज देवीस नवी फुलांची माळ घालून दुर्गा स्तोत्र व आरती म्हणावी.',
      'सात्विक आचरण: नऊ दिवस संयम, स्वच्छता व घरातील स्त्रियांचा आदर राखावा.',
      'अष्टमी/नवमी उत्थापन: कुमारिका पूजन करून दसऱ्याच्या दिवशी घट हलवून उगवलेल्या रोपांचा प्रसाद म्हणून स्वीकार करावा.',
    ],
    stepsEn: [
      'Plant & establish Ghat: Sow grain in clean damp earth and place the decorated water kalash in the center.',
      'Daily lamp & Devi stuti: Maintain an attended diya carefully (or light morning and evening), offer a fresh flower garland daily, and sing Jai Ambe Gauri.',
      'Nine days of restraint: Practice kindness, clean eating, and deep respect for women and elders.',
      'Ashtami / Navami conclusion: Perform Kanya Puja or havan on Ashtami/Navami and honor the sprouted shoots on Vijayadashami.',
    ],
    sankalpMantra: 'या देवी सर्वभूतेषु शक्तिरूपेण संस्थिता । नमस्तस्यै नमस्तस्यै नमस्तस्यै नमो नमः ॥',
    guidanceHi:
        'रात में सोते समय अखंड ज्योत के पास कोई कपड़ा, कागज या ज्वलनशील वस्तु न छोड़ें; हवा से बचाने हेतु काँच की सुरक्षित चिमनी लगाएँ।',
    guidanceMr:
        'नंदादीपाजवळ कापड किंवा कागद ठेवू नये; सुरक्षेसाठी दिव्यावर काचेची सुरक्षित चिमणी वापरावी.',
    guidanceEn:
        'Use a protective glass chimney over any continuous lamp and keep all cloth and paper well away.',
    bodyHi:
        'नवरात्रि आसुरी प्रवृत्तियों (क्रोध, आलस्य, अहंकार) पर दैवी शक्ति, अनुशासन और करुणा की विजय के नौ पावन दिन हैं।',
    bodyMr:
        'शारदीय नवरात्रौत्सव म्हणजे आळस, राग आणि भीतीवर विजय मिळवणाऱ्या आदिशक्तीची नऊ दिवसांची भक्ती आणि सृजनशील उपासना.',
    bodyEn:
        'Sharad Navratri honors the nine forms of Shakti through discipline, music, community Garba/Bhondla, and gratitude to the feminine divine.',
  ),
  PujaBookEntry(
    id: 'tyohar-dussehra',
    kind: PujaBookKind.tyohar,
    titleHi: 'विजयदशमी (दशहरा) व आयुध पूजा',
    titleMr: 'विजयादशमी (दसरा), सरस्वती व शस्त्र/उपकरण पूजन',
    titleEn: 'Vijayadashami (Dussehra) & Ayudha Puja',
    subtitleHi: 'आश्विन शुक्ल दशमी • शमी/आपटा पत्ता एवं विद्या-कर्म पूजन',
    subtitleMr: 'अश्विन शुद्ध दशमी • सोनं लुटणे व पुस्तके-उपकरणांचे पूजन',
    subtitleEn: 'Ashwin Shukla Dashami • Shami Leaf & Tools Blessing',
    timingHi: 'दशमी तिथि को विजय मुहूर्त या दोपहर-संध्या (सीमोल्लंघन काल) में।',
    timingMr: 'दशमी तिथीस विजय मुहूर्तावर सकाळी व सायंकाळी सीमोल्लंघन.',
    timingEn: 'On Dashami, especially during Vijay Muhurat and late afternoon Seemollanghan.',
    samagriHi: [
      'पुस्तकें, लेखनी, संगीत वाद्य या कार्य के प्रमुख औजार/उपकरण',
      'शमी या आपटा वृक्ष के कुछ ताजे पत्ते, हल्दी-कुमकुम व गेंदे के फूल',
      'घी का दीपक व सात्विक मिठाई',
    ],
    samagriMr: [
      'पुस्तके, वह्या, वाद्ये तसेच कामाची उपकरणे/अवजारे',
      'आपट्याची किंवा शमीची काही पाने (सोनं), झेंडूची फुले व हळद-कुंकू',
      'निरांजन व घरगुती गोड नैवेद्य',
    ],
    samagriEn: [
      'Books, notebooks, instruments, or tools of your daily work',
      'A few leaves of Shami or Apta (exchanged symbolically as gold), marigold flowers, haldi-kumkum',
      'Lamp and simple festive sweet',
    ],
    stepsHi: [
      'सरस्वती एवं आयुध पूजन: प्रातः स्नान के बाद अपनी पुस्तकें, वाहन व कार्य के उपकरण स्वच्छ कर पुष्प व तिलक लगाएँ।',
      'प्रभु राम व देवी स्मरण: असत्य व अहंकार पर सत्य-धैर्य की विजय के लिए श्रीराम स्तुति करें।',
      'शमी/आपटा आदान-प्रदान: संध्या को बड़ों को प्रणाम कर शमी पत्तों का "सोना" देकर शुभ कामनाएँ लें।',
    ],
    stepsMr: [
      'सरस्वती व आयुध पूजन: कामाची साधने, पुस्तके व वाहने स्वच्छ करून त्यांस झेंडूचे फूल व हळद-कुंकू वाहावे.',
      'सीमोल्लंघन व अपराजिता पूजन: नव्या चांगल्या संकल्पांसाठी मर्यादा पार करण्याचे प्रतीक म्हणून शमी/आपट्याचे पूजन करावे.',
      'सोनं देणे व आशीर्वाद: सायंकाळी मोठ्यांच्या पाया पडून आपट्याची पाने (सोनं) देऊन स्नेह जपावा.',
    ],
    stepsEn: [
      'Bless tools & learning: Clean your books, workspace instruments, or craft tools and apply kumkum and marigold flowers.',
      'Recall the victory of Dharma: Remember Shri Rama’s steadiness and Devi’s courage over arrogance.',
      'Exchange Shami / Apta leaves: Greet elders and neighbors gently in the evening with symbolic leaves and warm wishes.',
    ],
    sankalpMantra: 'शमी शमयते पापं शमी शत्रुविनाशिनी । श्रीरामाय नमः ॥',
    guidanceHi:
        'आपटा/शमी की पूरी डालियाँ कभी न तोड़ें; केवल कुछ गिरे या सहज उपलब्ध पत्तों का ही प्रतीकात्मक उपयोग करें।',
    guidanceMr:
        'आपट्याची झाडे तोडून नुकसान करू नका; केवळ काही पाने प्रतीकात्मक म्हणून वापरा आणि रावण दहनावेळी अग्नीपासून सुरक्षित अंतर राखा.',
    guidanceEn:
        'Take only a few symbolic leaves without stripping trees; maintain a safe distance from public bonfires with children.',
    bodyHi:
        'दशहरा वर्ष के साढ़े तीन सर्वाधिक शुभ मुहूर्तों में से एक है। यह दिन अपने कर्म-कौशल, शिक्षा और विद्या के प्रति सम्मान प्रकट कर नए शुभ कार्य आरंभ करने की प्रेरणा देता है।',
    bodyMr:
        'विजयादशमी हा साडेतीन मुहूर्तांपैकी एक अत्यंत मंगलमय दिवस आहे. विद्या, कला व कष्टाच्या साधनांचा आदर करून नव्या संकल्पांना सुरुवात करण्याचा हा सण आहे.',
    bodyEn:
        'One of the year’s supreme auspicious days (Sade-Teen Muhurtas), Dashami blesses tools of livelihood, learning, and reconciliation.',
  ),
  PujaBookEntry(
    id: 'tyohar-dhanteras',
    kind: PujaBookKind.tyohar,
    titleHi: 'धनतेरस (धन्वंतरि पूजा व यमदीपदान)',
    titleMr: 'धनत्रयोदशी (धन्वंतरी पूजन व यमदीपदान)',
    titleEn: 'Dhanteras & Yamadeepdaan Guide',
    subtitleHi: 'कार्तिक कृष्ण त्रयोदशी • आरोग्य के देवता धन्वंतरि एवं यम दीप',
    subtitleMr: 'कार्तिक वद्य त्रयोदशी • उत्तम आरोग्य व संध्याकाळचा यमदीप',
    subtitleEn: 'Kartik Krishna Trayodashi • Health & Threshold Lamp',
    timingHi: 'त्रयोदशी प्रदोष वेला में धन्वंतरि पूजा व संध्या के बाद दक्षिणमुखी यमदीपदान।',
    timingMr: 'सायंकाळी प्रदोष काळात धन्वंतरी पूजन आणि घराबाहेर दक्षिण दिशेस यमदीपदान.',
    timingEn: 'Evening Pradosh hour on Kartik Krishna Trayodashi.',
    samagriHi: [
      'स्वच्छ मिट्टी का चार मुँह वाला (या एक बड़ा) दीपक व सरसों/तिल का तेल',
      'धन्वंतरि भगवान के स्मरण हेतु हल्दी, तुलसी, सूखे धनिये के बीज व नीम/आयुर्वेदिक औषधि',
      'साफ सिक्के, नवीन छोटा बर्तन या दीपक व घर के सभी कोनों हेतु छोटे मिट्टी के दीये',
    ],
    samagriMr: [
      'कणकेचा किंवा मातीचा दक्षिणमुखी दिवा (यमदीप) व तीळ/मोहरीचे तेल',
      'धन्वंतरी देवतेच्या पूजेसाठी धणे, गूळ, तुळशीपत्र व आयुर्वेदिक वनस्पती',
      'स्वच्छ नाणे किंवा घरासाठी घेतलेले नवे ताट/दिवा',
    ],
    samagriEn: [
      'Earthen diya for dusk Yamadeepdaan facing South outside the door',
      'Coriander seeds, jaggery, turmeric, and tulsi in honor of Lord Dhanvantari',
      'Cleaned coin or modest household utensil and bees/clay diyas',
    ],
    stepsHi: [
      'घर व दहलीज की सफाई: प्रवेश द्वार स्वच्छ कर शुभ-लाभ रंगोली बनाएँ।',
      'धन्वंतरि आरोग्य वंदना: परिवार के सभी सदस्यों के अच्छे स्वास्थ्य के लिए धन्वंतरि देव का स्मरण कर धनिया-गुड़ का भोग लगाएँ।',
      'दक्षिणमुखी यमदीपदान: संध्या के समय मुख्य द्वार के बाहर अनाज के छोटे ढेर पर दक्षिण दिशा की ओर मुँह कर यमराज के निमित्त एक दीप जलाएँ।',
    ],
    stepsMr: [
      'घर व उंबऱ्याची स्वच्छता: मुख्य दरवाजा स्वच्छ करून शुभ रांगोळी काढावी.',
      'धन्वंतरी आरोग्य पूजन: कुटुंबाच्या उत्तम आरोग्यासाठी धणे-गुळाचा नैवेद्य दाखवून धन्वंतरी देवाचे स्मरण करावे.',
      'यमदीपदान: सायंकाळी घराबाहेर दाराजवळ धान्यावर दक्षिण दिशेस तोंड करून तेलाचा दिवा लावावा.',
    ],
    stepsEn: [
      'Prepare the threshold: Clean the entryway and draw simple rangoli.',
      'Dhanvantari health prayer: Offer coriander seeds and jaggery praying for bodily health—the highest wealth.',
      'Yamadeepdaan outside: Place an earthen lamp on a pinch of grain outside the door facing South at dusk.',
    ],
    sankalpMantra: 'ॐ धन्वन्तरये नमः । मृत्योः अपमृत्यु निवारणाय यमदीपदानं समर्पयामि ॥',
    guidanceHi:
        'आयुर्वेद में "पहला सुख निरोगी काया" कहा गया है—धनतेरस की खरीदारी से भी अधिक महत्वपूर्ण स्वास्थ्य और कर्ज से दूर रहना है।',
    guidanceMr:
        'पहिलं सुख म्हणजे निरोगी शरीर; त्यामुळे धनत्रयोदशीला महागड्या खरेदीपेक्षा आरोग्याची काळजी घेण्याचा संकल्प अधिक मोलाचा आहे.',
    guidanceEn:
        'Good health is the real wealth celebrated by Lord Dhanvantari—spend within your means without straining household peace.',
    bodyHi:
        'कार्तिक कृष्ण त्रयोदशी से पंचदिवसीय दीपोत्सव का प्रारंभ होता है। यह दिन समुद्र मंथन से आयुर्वेद का अमृत लेकर प्रकट हुए भगवान धन्वंतरि की जयंती भी है।',
    bodyMr:
        'कार्तिक कृष्ण त्रयोदशी म्हणजेच धनत्रयोदशीपासून दिवाळीच्या मंगल पर्वाचा प्रारंभ होतो. हा दिवस देवांचे वैद्य श्री धन्वंतरी यांच्या जयंतीचा दिवस आहे.',
    bodyEn:
        'Dhanteras opens the five-day Deepavali cycle, honoring Lord Dhanvantari (wellness and Ayurveda) alongside the evening Yamadeep.',
  ),
  PujaBookEntry(
    id: 'tyohar-diwali',
    kind: PujaBookKind.tyohar,
    titleHi: 'दीपावली लक्ष्मी-कुबेर पूजन विधि',
    titleMr: 'दीपावली लक्ष्मी-कुबेर पूजन विधी',
    titleEn: 'Deepavali Lakshmi Pujan Guide',
    subtitleHi: 'कार्तिक अमावस्या • प्रदोष शुभ मुहूर्त व पंचदीपोत्सव',
    subtitleMr: 'कार्तिक अमावास्या • प्रदोष काळांतील लक्ष्मी-सरस्वती पूजन',
    subtitleEn: 'Kartik Amavasya • Pradosh Lakshmi Puja & Diyas',
    timingHi: 'अमावस्या के दिन प्रदोष काल एवं स्थिर लग्न (पंचांग से सटीक समय देखें)।',
    timingMr: 'कार्तिक अमावास्येच्या सायंकाळी प्रदोष काळात पंचांगातील शुभ मुहूर्तावर.',
    timingEn: 'During Pradosh / Sthira Lagna on Kartik Amavasya (check Panchang timing).',
    samagriHi: [
      'माँ लक्ष्मी, श्री गणेश व सरस्वती प्रतिमा एवं चौकी पर लाल स्वच्छ वस्त्र',
      'धोया हुआ स्वच्छ सिक्का, खाता-बही / कार्य-पुस्तिका, कमल या गेंदा पुष्प',
      'लावा-बताशा (धान का लावा), मीठा, पान-सुपारी, हल्दी-कुमकुम, अक्षत',
      'माटी के दीपक (रुई की बाती व घी/तेल सहित)',
    ],
    samagriMr: [
      'लक्ष्मी, श्री गणेश व सरस्वती प्रतिमा तसेच पाटावर लाल नवे वस्त्र',
      'स्वच्छ नाणे, हिशोबाची वही / कामाची पुस्तिका, कमळ किंवा झेंडूची फुले',
      'लाह्या-बत्तासे, केरसुणी (प्रतीकात्मक स्वच्छता पूजा), गोड फराळ व विड्याची पाने',
      'मातीच्या पणत्या व तुपाचे निरांजन',
    ],
    samagriEn: [
      'Images of Lakshmi, Ganesha, and Saraswati on a red-draped chowki',
      'Clean coin, ledger/work notebook, lotus or marigold flowers',
      'Puffed paddy (kheel/lahya), batasha, sweets, haldi-kumkum, and rice',
      'Traditional earthen diyas with cotton wicks',
    ],
    stepsHi: [
      'प्रथम श्री गणेश स्मरण: पूजन के प्रारंभ में श्री गणेश को तिलक कर प्रथम पूजन करें ताकि सद्बुद्धि बनी रहे।',
      'लक्ष्मी-कुबेर व कर्म-पुस्तक पूजन: माँ लक्ष्मी के साथ अपनी कार्य-पुस्तिका, खाता या लैपटॉप पर स्वास्तिक-तिलक कर ईमानदारी से समृद्धि की प्रार्थना करें।',
      'आरती व लावा-बताशा भोग: "ॐ जय लक्ष्मी माता" आरती गाकर परिवार सहित दीपोत्सव का प्रसाद ग्रहण करें।',
      'दीपमालिका प्रज्वलन: घर, आँगन व अंधेरे कोनों को स्वच्छ मिट्टी के दीयों से आलोकित करें; पटाखों के शोर-धुएँ से बचें।',
    ],
    stepsMr: [
      'प्रथम श्री गणेश वंदन: संपत्तीसोबत सद्बुद्धी लाभावी म्हणून सर्वप्रथम श्री गणेशाचे पूजन करावे.',
      'लक्ष्मी, कुबेर व कष्टाच्या साधनांची पूजा: वही-पुस्तके किंवा कामाच्या साधनांवर स्वस्तिक काढून प्रामाणिक श्रमांबद्दल कृतज्ञता व्यक्त करावी.',
      'लाह्या-बत्तासे नैवेद्य व आरती: आरती म्हणून सर्वांना फराळ व प्रसाद द्यावा.',
      'मंगल दीपोत्सव: अंगण व दाराशी मातीच्या पणत्या लावून पर्यावरणपूरक व शांत दिवाळी साजरी करावी.',
    ],
    stepsEn: [
      'Begin with Ganesha: Honor Ganesha first so wisdom always guides prosperity.',
      'Bless work & ledgers: Mark your work notebook or craft tools with kumkum, giving thanks for honest livelihood.',
      'Naivedya & Aarti: Offer kheel-batasha and sweets, sing Om Jai Lakshmi Mata together, and share prasad.',
      'Light the earthen lamps: Illuminate doorways and courtyards with clay diyas—keep celebrations warm, peaceful, and low-smoke.',
    ],
    sankalpMantra: 'ॐ श्रीं ह्रीं श्रीं कमले कमलालये प्रसीद प्रसीद महालक्ष्म्यै नमः ॥',
    guidanceHi:
        'तेज आवाज वाले पटाखे वृद्धों, रोगियों, बच्चों व पालतू पशु-पक्षियों के लिए कष्टकारी होते हैं; दीपदान व मिठाई बाँटकर दीपावली मनाना श्रेष्ठ है।',
    guidanceMr:
        'फटाक्यांच्या आवाजाने वृद्ध, लहान मुले व प्राणी यांना त्रास होतो; त्यामुळे पणत्या, रांगोळी आणि फराळ वाटून आनंद द्विगुणित करावा.',
    guidanceEn:
        'Choose warm clay lamps and shared sweets over loud fireworks that distress elders, infants, and neighborhood animals.',
    bodyHi:
        'दीपावली अंधकार से प्रकाश, अज्ञान से ज्ञान और कृपणता से दान-सौहार्द की ओर ले जाने वाला प्रकाश पर्व है।',
    bodyMr:
        'दिवाळीचा मुख्य सण लक्ष्मीपूजन आपल्याला अंधारातून प्रकाशाकडे आणि प्रामाणिक कष्टांतून समृद्धीकडे नेणारा आनंद सोहळा आहे.',
    bodyEn:
        'Deepavali marks Kartik Amavasya by welcoming light, gratitude for honest work, and warmth between neighbors.',
  ),
  PujaBookEntry(
    id: 'tyohar-govardhan',
    kind: PujaBookKind.tyohar,
    titleHi: 'गोवर्धन पूजा व बलिप्रतिपदा (पड़वा)',
    titleMr: 'बलिप्रतिपदा (दिवाळी पाडवा) व गोवर्धन पूजा',
    titleEn: 'Govardhan Puja & Bali Pratipada',
    subtitleHi: 'कार्तिक शुक्ल प्रतिपदा • साढ़े तीन मुहूर्त एवं अन्नकूट पर्व',
    subtitleMr: 'कार्तिक शुद्ध प्रतिपदा • दिवाळी पाडवा व कृतज्ञता दिवस',
    subtitleEn: 'Kartik Shukla Pratipada • Gratitude to Nature & Partner',
    timingHi: 'कार्तिक शुक्ल प्रतिपदा प्रातः से संध्या के पूर्व तक।',
    timingMr: 'कार्तिक शुद्ध प्रतिपदेस सकाळी गोवर्धन पूजन व पाडव्याचे औक्षण.',
    timingEn: 'Morning to afternoon on Kartik Shukla Pratipada.',
    samagriHi: [
      'गौमाता के गोबर या स्वच्छ मिट्टी से बनी छोटी गोवर्धन आकृति',
      'नए धान्य के व्यंजन (अन्नकूट: बाजरा, खिचड़ी, कढ़ी, ताजी सब्जियाँ)',
      'गेंदे के फूल, हल्दी-कुमकुम, दीप व गौमाता हेतु हरा चारा',
    ],
    samagriMr: [
      'शेणाचा किंवा स्वच्छ मातीचा प्रतीकात्मक गोवर्धन पर्वत',
      'घरात बनवलेला सात्विक अन्नकूट व गोड पदार्थ',
      'झेंडूची फुले, हळद-कुंकू, निरांजन व गाईसाठी चारा',
    ],
    samagriEn: [
      'Symbolic Govardhan hill shaped cleanly with earth or cow-dung',
      'Seasonal harvest dishes (annakut: khichdi, autumn vegetables, sweets)',
      'Marigold flowers, haldi-kumkum, and green fodder for cattle',
    ],
    stepsHi: [
      'प्रकृति व पर्वत पूजा: छोटे गोवर्धन को फूलों से सजाकर श्रीकृष्ण को अन्नकूट का भोग लगाएँ।',
      'गौ-सेवा: यदि आसपास गौशाला या गाय हो तो हरा चारा व रोटी-गुड़ भेंट करें।',
      'पड़वा सम्मान: महाराष्ट्र व पश्चिम भारत में इसे दिवाळी पाडवा (पति-पत्नी के परस्पर स्नेह व नवीन लेखा-बही आरंभ) के रूप में मनाते हैं।',
    ],
    stepsMr: [
      'पाडवा औक्षण: महाराष्ट्रात दिवाळी पाडव्याच्या दिवशी पत्नी पतीला औक्षण करते व नव्या व्यावसायिक वर्षाचा प्रारंभ होतो.',
      'गोवर्धन व गोपूजन: निसर्ग व शेतीचा आधार असलेल्या गोवर्धनाची पूजा करून अन्नकूट अर्पण करतात.',
      'अन्नदान व स्नेहभाव: तयार केलेला अन्नकूट कुटुंब व शेजाऱ्यांसोबत वाटून खावा.',
    ],
    stepsEn: [
      'Honor mountain & nature: Decorate a symbolic Govardhan mound with marigolds and offer seasonal dishes to Shri Krishna.',
      'Care for cattle & earth: Feed cows or support a local shelter as gratitude for food and soil.',
      'Diwali Padwa greeting: Celebrated in Maharashtra as Bali Pratipada (one of the year’s most auspicious muhurats) with mutual spousal blessing and new ledger openings.',
    ],
    sankalpMantra: 'ॐ नमो भगवते गोवर्धनधराय कृष्णाय नमः ।',
    guidanceHi:
        'गोवर्धन पूजा हमें सिखाती है कि पहाड़, वर्षा, जंगल और किसान—यही हमारे जीवन के वास्तविक पालनहार हैं।',
    guidanceMr:
        'निसर्ग, डोंगर, पाऊस आणि शेतकरी यांच्याबद्दल कृतज्ञ राहण्याचा सुंदर संदेश गोवर्धन पूजेतून मिळतो.',
    guidanceEn:
        'Remembers Krishna’s timeless lesson: mountains, rain, soil, and farmers deserve daily reverence.',
    bodyHi:
        'कार्तिक शुक्ल प्रतिपदा को उत्तर भारत में गोवर्धन-अन्नकूट और महाराष्ट्र में अत्यंत शुभ "दिवाळी पाडवा" (बलिप्रतिपदा) के रूप में मनाया जाता है।',
    bodyMr:
        'कार्तिक शुद्ध प्रतिपदा म्हणजेच साडेतीन मुहूर्तांपैकी एक असलेला दिवाळी पाडवा आणि गोवर्धन पूजेचा मंगल दिवस.',
    bodyEn:
        'Combining northern India’s Govardhan Annakut harvest gratitude with Maharashtra’s auspicious Diwali Padwa and Bali Pratipada.',
  ),
  PujaBookEntry(
    id: 'tyohar-bhai-dooj',
    kind: PujaBookKind.tyohar,
    titleHi: 'भाई दूज (यम द्वितीया) पूजा विधि',
    titleMr: 'भाऊबीज (यमद्वितीया) व बहीण-भावंड स्नेह सोहळा',
    titleEn: 'Bhai Dooj / Bhau Beej Guide',
    subtitleHi: 'कार्तिक शुक्ल द्वितीया • दीपावली का पंचम व समापन दिवस',
    subtitleMr: 'कार्तिक शुद्ध द्वितीया • दिवाळी उत्सवाची स्नेहपूर्ण सांगता',
    subtitleEn: 'Kartik Shukla Dwitiya • Sibling Bond & Blessing',
    timingHi: 'कार्तिक शुक्ल द्वितीया को अपराह्न से संध्या के भीतर किसी भी सहज समय पर।',
    timingMr: 'कार्तिक शुद्ध द्वितीयेच्या दिवशी कुटुंबाच्या सोयीच्या शुभ वेळी.',
    timingEn: 'Afternoon or early evening on Kartik Shukla Dwitiya.',
    samagriHi: [
      'पूजा थाली, रोली/कुमकुम, अक्षत व घी का दीपक',
      'नारियल या मिठाई (सूखे मेवे/बर्फी/लड्डू)',
      'भाई के बैठने हेतु स्वच्छ पाटा या आसन',
    ],
    samagriMr: [
      'आरतीचे ताट, हळद-कुंकू, अक्षता व निरांजन',
      'फराळ व गोड मिठाई',
      'भावाला बसण्यासाठी स्वच्छ पाट आणि भोवती रांगोळी',
    ],
    samagriEn: [
      'Aarti plate with kumkum, akshata rice, and lit ghee diya',
      'Homemade festive sweets or dry fruit',
      'Clean wooden seat (paat) framed with small rangoli',
    ],
    stepsHi: [
      'आसन व तिलक: भाई को आसन पर बिठाकर बहन तिलक और अक्षत लगाकर आरती उतारती है।',
      'दीर्घायु व रक्षा प्रार्थना: दोनों एक-दूसरे के स्वास्थ्य, सफलता और मंगल की कामना करते हैं।',
      'सह-भोज व भेंट: मिठाई खिलाकर स्नेहपूर्वक भेंट देते हैं; दूर होने पर वीडियो कॉल या शुभकामना संदेश भेजें।',
    ],
    stepsMr: [
      'पाट मांडणे व औक्षण: पाटाभोवती रांगोळी काढून बहीण भावाला कुंकवाचा टिळा लावून ओवाळते.',
      'दीर्घायुष्याची प्रार्थना: बहीण भावाच्या सुखासाठी व भाऊ बहिणीच्या सौख्यासाठी प्रार्थना करतो.',
      'फराळ व ओवाळणी: गोड मिठाई देऊन प्रेमाची भेट दिली जाते; दूर असल्यास फोनवरून आशीर्वाद द्यावेत.',
    ],
    stepsEn: [
      'Seat & Tilak: Seat your brother comfortably; apply tilak with akshata and wave the aarti lamp gently.',
      'Mutual blessing: Offer sweets and pray for each other’s health, integrity, and strength.',
      'Distant siblings: If living far away, share a warm call—never let distance weaken family ties.',
    ],
    sankalpMantra: 'यमुना यमराजाय प्रीत्या प्रददौ शुभाम् । स्वस्तिस्तु सर्वभ्रातृभ्यः ॥',
    guidanceHi:
        'भेंट का मूल्य धन से नहीं, बल्कि एक-दूसरे के प्रति सदा खड़े रहने के विश्वास से आँका जाता है।',
    guidanceMr:
        'ओवाळणीची किंमत महागड्या वस्तूत नसून, अडीअडचणीत एकमेकांच्या पाठीशी खंबीरपणे उभे राहण्याच्या विश्वासात असते.',
    guidanceEn:
        'Gifts matter far less than checking on one another throughout the year in joy and difficulty.',
    bodyHi:
        'भाई दूज यम और उनकी बहन यमुना के स्नेह को याद दिलाता है और दीपावली के पाँच दिवसीय पर्व का मधुर समापन करता है।',
    bodyMr:
        'भाऊबीज म्हणजे बहीण-भावाच्या अतूट नात्याचा उत्सव आणि दिवाळीच्या पाच दिवसांच्या पर्वाला स्नेहाने पूर्णविराम देणारा दिवस.',
    bodyEn:
        'Bhai Dooj / Bhau Beej closes the five-day Deepavali week by honoring lifelong care between sisters and brothers.',
  ),
  PujaBookEntry(
    id: 'tyohar-tulsi-vivah',
    kind: PujaBookKind.tyohar,
    titleHi: 'तुलसी विवाह व देवउठनी एकादशी',
    titleMr: 'तुळशी विवाह व प्रबोधिनी एकादशी विधी',
    titleEn: 'Tulsi Vivah & Prabodhini Ekadashi',
    subtitleHi: 'कार्तिक शुक्ल एकादशी से पूर्णिमा • शालिग्राम-तुलसी पूजन',
    subtitleMr: 'कार्तिक शुद्ध एकादशी ते पौर्णिमा • शुभ कार्यांचा आरंभ',
    subtitleEn: 'Kartik Shukla 11–15 • Household Auspiciousness',
    timingHi: 'कार्तिक शुक्ल द्वादशी या पूर्णिमा की गोधूलि वेला में (चातुर्मास समापन पर)।',
    timingMr: 'कार्तिक शुद्ध द्वादशी ते पौर्णिमेदरम्यान सायंकाळी गोरज मुहूर्तावर.',
    timingEn: 'Evening twilight between Kartik Shukla Dwadashi and Kartik Purnima.',
    samagriHi: [
      'तुलसी का स्वच्छ गमला एवं भगवान शालिग्राम/बालकृष्ण की प्रतिमा',
      'गन्ने का छोटा मंडप, हल्दी-कुमकुम, लाल चुनरी व फूलों की माला',
      'सिंघाड़ा, आंवला, बेर, गन्ने के टुकड़े व मीठा भोग',
    ],
    samagriMr: [
      'तुळशीचे वृंदावन, उसाची तीन-पाच कांडी (मंडपासाठी) व श्रीकृष्ण/शालिग्राम मूर्ती',
      'झेंडूची फुले, नवीन वस्त्र, हळद-कुंकू व अक्षता',
      'आवळा, चिंच, बोर व गोड प्रसाद',
    ],
    samagriEn: [
      'Healthy home tulsi plant and Shri Krishna / Shaligram image',
      'Sugarcanes to frame a small mandap, marigold garlands, red cloth',
      'Fresh amla (gooseberry), tamarind, seasonal fruits, and sweets',
    ],
    stepsHi: [
      'तुलसी वृंदावन सजावट: तुलसी के गमले को स्वच्छ कर गन्ने का सुंदर छोटा मंडप सजाएँ।',
      'शालिग्राम व तुलसी पूजन: दोनों को हल्दी-कुमकुम व पुष्प माला अर्पित कर मंगल गीत गाएँ।',
      'मंगलाष्टक व आरती: अक्षत अर्पण कर "ॐ जय जगदीश हरे" आरती के साथ आंवला व फलों का प्रसाद बाँटें।',
    ],
    stepsMr: [
      'तुळशी वृंदावन सजावट: तुळशीभोवती रांगोळी काढून ऊस, आंब्याची पाने व फुलांचा छोटा मंडप सजवावा.',
      'अंतरपाट व मंगलाष्टक: तुळस व श्रीकृष्ण यांमध्ये अंतरपाट धरून आनंदाने मंगलाष्टके म्हणावीत.',
      'आवळा-प्रसाद व आरती: आवळा, बोर व गोड फराळाचा नैवेद्य दाखवून आरती करावी.',
    ],
    stepsEn: [
      'Decorate Tulsi: Frame the tulsi planter with sugarcanes and clean threshold rangoli.',
      'Sacred union: Offer marigold garlands to Tulsi and Shri Krishna while chanting auspicious blessings.',
      'Aarti & Amla prasad: Wave aarti and distribute fresh amla, berries, and festive sweets.',
    ],
    sankalpMantra: 'वृन्दायै तुलसीदेव्यै प्रियायै केशवस्य च । कृष्णभक्तिप्रदे देवि सत्यवत्यै नमो नमः ॥',
    guidanceHi:
        'तुलसी औषधीय गुणों की खान है; इसकी देखभाल में स्वच्छ पानी और अच्छी धूप का ध्यान वर्ष भर रखें।',
    guidanceMr:
        'तुळशी विवाहासोबतच चातुर्मासाची सांगता होते आणि विवाह व इतर शुभ कार्यांची सुरुवात केली जाते.',
    guidanceEn:
        'Marks the close of Chaturmas and opens the traditional winter season of auspicious home celebrations.',
    bodyHi:
        'कार्तिक शुक्ल एकादशी को चार मास के बाद चातुर्मास पूर्ण होता है और देवप्रबोधिनी से तुलसी विवाह के साथ मंगल कार्यों का शुभारंभ होता है।',
    bodyMr:
        'प्रबोधिनी एकादशी ते कार्तिक पौर्णिमेदरम्यान घरोघरी तुळशीचे लग्न मोठ्या आनंदाने लावले जाते.',
    bodyEn:
        'Tulsi Vivah closes Chaturmas and welcomes winter celebrations by honoring the sacred medicinal tulsi plant alongside Lord Vishnu.',
  ),
  PujaBookEntry(
    id: 'tyohar-janmashtami',
    kind: PujaBookKind.tyohar,
    titleHi: 'श्री कृष्ण जन्माष्टमी पूजा विधि',
    titleMr: 'श्रीकृष्ण जन्माष्टमी व रात्री १२ चा जन्मोत्सव',
    titleEn: 'Shri Krishna Janmashtami Guide',
    subtitleHi: 'भाद्रपद कृष्ण अष्टमी • मध्यरात्रि निशीथ जन्मोत्सव',
    subtitleMr: 'श्रावण/भाद्रपद वद्य अष्टमी • मध्यरात्री श्रीकृष्ण जन्म',
    subtitleEn: 'Bhadrapada Krishna Ashtami • Midnight Celebration',
    timingHi: 'मध्यरात्रि १२:०० बजे (निशीथ काल) बालकृष्ण जन्मोत्सव व आरती।',
    timingMr: 'रात्री १२ वाजता निशीथ काळात बाळकृष्णाचा जन्मोत्सव व पाळणा.',
    timingEn: 'Midnight Nishita hour (around 12:00 AM) on Janmashtami night.',
    samagriHi: [
      'बालगोपाल की प्रतिमा, छोटा पालना, मोरपंख व मुरली',
      'पंचामृत, ताजा माखन-मिश्री व भुने धनिया की पंजीरी',
      'तुलसी दल, पीले पुष्प व खीरा (पारंपरिक जन्म प्रतीक)',
    ],
    samagriMr: [
      'बाळकृष्णाची मूर्ती, पाळणा, मोरपीस व बासरी',
      'पंचामृत, ताजे लोणी-खडीसाखर व सुंठ-गोपाळकाला प्रसाद',
      'तुळशीपत्रे, पिवळी फुले व निरांजन',
    ],
    samagriEn: [
      'Bal Gopal murti, small cradle, peacock feather, and flute',
      'Fresh white butter with rock sugar (makhan-mishri) and panchamrit',
      'Tulsi leaves, yellow flowers, and gopalkala / dhaniya panjiri',
    ],
    stepsHi: [
      'दिन भर कृष्ण स्मरण: दिन में सात्विक फलाहार रखकर गीता पाठ या भजन गाएँ।',
      'निशीथ जन्मोत्सव (रात्रि १२): बालगोपाल का पंचामृत व शुद्ध जल से स्नान कराकर पीले वस्त्र पहनाएँ।',
      'झूला व कुंजबिहारी आरती: माखन-मिश्री एवं तुलसी दल अर्पित कर "आरती कुंजबिहारी की" गाएँ और पालना झुलाएँ।',
    ],
    stepsMr: [
      'दिवसभर भक्ती: सात्विक फलाहार करून हरिपाठ, गीता पठण किंवा कृष्ण भजन म्हणावे.',
      'मध्यरात्री जन्मोत्सव (रात्री १२): बाळकृष्णास पंचामृत स्नान घालून नवे वस्त्र व मोरपीस अर्पण करावे.',
      'पाळणा व गोपाळकाला: लोणी-खडीसाखर व सुंठवड्याचा नैवेद्य दाखवून आरती करावी व पाळणा झुलवावा.',
    ],
    stepsEn: [
      'Daytime mindfulness: Keep a light fast with Bhagavad Gita reading or soothing bhajans.',
      'Midnight arrival: Bathe Bal Gopal gently in panchamrit and water, dress in bright yellow, and set in the cradle.',
      'Aarti & Makhan-Mishri: Offer tulsi-topped butter-mishri, swing the cradle, and share prasad before resting.',
    ],
    sankalpMantra: 'ॐ नमो भगवते वासुदेवाय । कृष्णाय वासुदेवाय हरये परमात्मने ॥',
    guidanceHi:
        'बालकृष्ण के प्रत्येक भोग में एक स्वच्छ तुलसी दल अवश्य रखें; जन्माष्टमी अगले दिन दही-हांडी व गोपालकाला के उत्साह के साथ मनाई जाती है।',
    guidanceMr:
        'भगवान श्रीकृष्णाच्या नैवेद्यावर तुळशीचे पान अवश्य ठेवावे. दुसऱ्या दिवशी गोपाळकाला आणि दहीहंडीचा आनंदोत्सव साजरा होतो.',
    guidanceEn:
        'Always place a tulsi leaf on the offering; next morning celebrates community spirit with Gopalkala and Dahi Handi.',
    bodyHi:
        'भाद्रपद कृष्ण अष्टमी की रोहिणी नक्षत्र-युक्त रात्रि को मथुरा में भगवान श्रीकृष्ण के जन्म का उत्सव आनंद और भक्ति के साथ मनाया जाता है।',
    bodyMr:
        'श्रावण वद्य अष्टमीच्या मध्यरात्री गोकुळ-मथुरेतील श्रीकृष्ण जन्माचा उत्सव भजन, कीर्तन आणि पाळण्यासह उत्साहात साजरा केला जातो.',
    bodyEn:
        'Janmashtami rejoices in the midnight birth of Shri Krishna through cradle songs, Gita reflection, and sharing sweet butter prasad.',
  ),
  PujaBookEntry(
    id: 'tyohar-sankranti',
    kind: PujaBookKind.tyohar,
    titleHi: 'मकर संक्रांति व उत्तरायण पुण्यकाल',
    titleMr: 'मकरसंक्रांत व उत्तरायण पुण्यकाळ',
    titleEn: 'Makar Sankranti (Uttarayana)',
    subtitleHi: 'सूर्य मकर राशि प्रवेश • स्नान, तिल-गुड़ व अन्नदान पर्व',
    subtitleMr: 'सूर्याचे मकर राशीत संक्रमण • तीळगूळ घ्या, गोड गोड बोला',
    subtitleEn: 'Sun Enters Makara • Harvest Gratitude & Warmth',
    timingHi: 'पंचांग के अनुसार संक्रांति पुण्यकाल (प्रायः १४ या १५ जनवरी सूर्योदय के बाद)।',
    timingMr: 'पंचांगातील मकरसंक्रांतीचा पुण्यकाळ (सामान्यतः १४ किंवा १५ जानेवारीस).',
    timingEn: 'During the Panchang Punya-Kal after sunrise on Makar Sankranti day.',
    samagriHi: [
      'ताँबे के लोटे में जल, लाल रोली व लाल फूल (सूर्य अर्घ्य हेतु)',
      'तिल और गुड़ के लड्डू या तिलकुट व खिचड़ी सामग्री',
      'शीत ऋतु दान हेतु कंबल, ऊनी वस्त्र या अनाज',
    ],
    samagriMr: [
      'तांब्याच्या तांब्यात पाणी, कुंकू व लाल फूल (सूर्य अर्घ्यासाठी)',
      'तिळगुळाचे लाडू, गुळाची पोळी व संक्रांत वाणासाठी सुगड/मातीची भांडी',
      'गरजूंना दानासाठी धान्य, उबदार वस्त्र किंवा ब्लँकेट',
    ],
    samagriEn: [
      'Copper vessel with water, kumkum, and red flower for Surya Arghya',
      'Sesame-jaggery laddus (tilgul), khichdi rice-dal',
      'Warm blanket, shawl, or winter grain for charity',
    ],
    stepsHi: [
      'सूर्योदय स्नान व अर्घ्य: प्रातः स्नान कर उगते सूर्य को जल अर्पित कर गायत्री मंत्र पढ़ें।',
      'तिल-गुड़ व खिचड़ी: शीत ऋतु में ऊष्मा देने वाले तिल-गुड़ का सेवन करें और खिचड़ी बाँटें।',
      'स्नेह-संवाद व दान: कड़वाहट भुलाकर "तिलगुड़ घ्या, गोड गोड बोला" कहें और जरूरतमंदों को अन्न या गरम वस्त्र दान करें।',
    ],
    stepsMr: [
      'सूर्योदय स्नान व सूर्य अर्घ्य: सकाळी उगवत्या सूर्याला जल अर्पण करून आरोग्य व तेजाची प्रार्थना करावी.',
      'सुगड व हळद-कुंकू पूजन: नवीन धान्य, हरभरे व गाजर सुगडामध्ये भरून पूजा व वाण अर्पण करावे.',
      'स्नेह व दान: सर्व मतभेद विसरून "तिळगुळ घ्या आणि गोड गोड बोला" म्हणत लहानांपासून मोठ्यांपर्यंत स्नेह वाढवावा.',
    ],
    stepsEn: [
      'Morning bath & Surya Arghya: Offer water to the rising sun and chant Gayatri Mantra.',
      'Share Tilgul & Khichdi: Prepare nourishing sesame-jaggery sweets and harvest khichdi.',
      'Speak kindly & donate: Mend strained relationships with the Marathi blessing "Tilgul ghya, god god bola" and donate winter warmth.',
    ],
    sankalpMantra: 'ॐ घृणिः सूर्याय नमः । ॐ आदित्याय विद्महे सहस्रकिरणाय धीमहि ॥',
    guidanceHi:
        'पतंग उड़ाते समय बच्चों को खुले व मुँडेर रहित छत पर न जाने दें और सुरक्षित सूती मांझे का ही उपयोग करें जिससे पक्षियों को चोट न पहुँचे।',
    guidanceMr:
        'पतंग उडवताना पक्ष्यांना इजा करणारा धारदार नायलॉन मांजा अजिबात वापरू नये आणि छतावर लहान मुलांची काळजी घ्यावी.',
    guidanceEn:
        'Protect birds—never use glass-coated synthetic kite string, and supervise children safely away from roof edges.',
    bodyHi:
        'मकर संक्रांति सूर्य के उत्तरायण होने का खगोलीय पर्व है। पूरे भारत में इसे पोंगल, लोहड़ी, माघ बिहू और संक्रांति के विविध रूपों में मनाया जाता है।',
    bodyMr:
        'मकरसंक्रांत हा सूर्याच्या उत्तरायणाचा आणि स्नेहसंवर्धनाचा महान सण आहे. याच कालावधीत पोंगल, लोहडी आणि माघ बिहू हे शेतीचे सण साजरे होतात.',
    bodyEn:
        'Marking the sun’s northward Uttarayana turn, celebrated across India as Makar Sankranti, Pongal, Lohri, and Magh Bihu.',
  ),
  PujaBookEntry(
    id: 'tyohar-basant',
    kind: PujaBookKind.tyohar,
    titleHi: 'बसंत पंचमी (माँ सरस्वती पूजा)',
    titleMr: 'वसंत पंचमी (सरस्वती व विद्या पूजन)',
    titleEn: 'Basant Panchami (Saraswati Puja)',
    subtitleHi: 'माघ शुक्ल पंचमी • विद्या, कला एवं वाणी आराधना',
    subtitleMr: 'माघ शुद्ध पंचमी • विद्यारंभ, संगीत व ज्ञान पूजन',
    subtitleEn: 'Magha Shukla Panchami • Wisdom & Learning',
    timingHi: 'माघ शुक्ल पंचमी को पूर्वाह्न (प्रातः सूर्योदय के बाद से मध्याह्न पूर्व तक)।',
    timingMr: 'माघ शुद्ध पंचमीस सकाळी पूर्वाण्ह काळात सरस्वती पूजन.',
    timingEn: 'Morning purvahna hours on Magha Shukla Panchami.',
    samagriHi: [
      'माँ सरस्वती का चित्र, पीले या श्वेत पुष्प, आम के बौर (मंजर)',
      'पढ़ाई की पुस्तकें, कलम अथवा संगीत वाद्य',
      'केसरिया मीठे चावल या बेसन लड्डू',
    ],
    samagriMr: [
      'सरस्वती देवीची प्रतिमा, पिवळी किंवा पांढरी फुले',
      'अभ्यासाची पुस्तके, पेन तसेच संगीताची वाद्ये',
      'केसरी भात किंवा पिवळा गोड नैवेद्य',
    ],
    samagriEn: [
      'Image of Maa Saraswati with yellow or white flowers',
      'School/study books, pens, or musical instruments',
      'Saffron-tinted sweet rice or yellow seasonal prasad',
    ],
    stepsHi: [
      'पीत वस्त्र व पुस्तक स्थापना: स्नान के बाद अध्ययन मेज के पास पुस्तकें और वाद्य स्वच्छ रखकर सरस्वती जी को पुष्प चढ़ाएँ।',
      'अक्षरारंभ / विद्या वंदना: छोटे बच्चों का अक्षरारंभ अथवा नए ज्ञान-कौशल की शुरुआत आज अत्यंत शुभ मानी जाती है।',
      'सादा पाठ: ॐ ऐं सरस्वत्यै नमः जपकर विद्यार्थियों को सृजनात्मक पढ़ने की प्रेरणा दें।',
    ],
    stepsMr: [
      'पुस्तके व वाद्यांची मांडणी: स्वच्छ अभ्यास टेबलावर पुस्तके व वाद्ये मांडून सरस्वती देवीची पूजा करावी.',
      'विद्यारंभ मुहूर्त: लहान मुलांच्या शिक्षणाचा श्रीगणेशा किंवा नवीन कलेची सुरुवात करण्यासाठी हा अत्यंत शुभ दिवस आहे.',
      'प्रसाद व संकल्प: पिवळा नैवेद्य दाखवून दररोज प्रामाणिक अभ्यास करण्याचा संकल्प करावा.',
    ],
    stepsEn: [
      'Arrange books & instruments: Place study materials respectfully on a clean surface with yellow flowers.',
      'Vidyarambha auspicious start: Ideal day to guide children’s first writing or begin a new course or art.',
      'Chant & commit: Recite Om Aim Saraswatyai Namah and share saffron prasad.',
    ],
    sankalpMantra: 'या कुन्देन्दुतुषारहारधवला या शुभ्रवस्त्रावृता । ॐ ऐं सरस्वत्यै नमः ॥',
    guidanceHi:
        'पुस्तक या कलम को लात न लगने दें—विद्या के प्रति यह दैनिक सम्मान ही सच्ची सरस्वती पूजा है।',
    guidanceMr:
        'पुस्तकांचा व ज्ञानाचा दररोज आदर राखणे हीच खरी सरस्वती उपासना आहे.',
    guidanceEn:
        'Everyday respect for books, truthfulness in speech, and curiosity in learning are the truest honors to Saraswati.',
    bodyHi:
        'शीत ऋतु के पश्चात् सरसों के पीले फूलों से सजे वसंत के आगमन और ज्ञान की अधिष्ठात्री देवी सरस्वती की आराधना का यह पावन दिन है।',
    bodyMr:
        'थंडी सरून निसर्गात वसंत ऋतूची चाहूल लागताना विद्या आणि कलादेवता सरस्वतीची पूजा केली जाते.',
    bodyEn:
        'Welcoming early spring in golden yellow, Basant Panchami honors Goddess Saraswati—source of learning, music, and clarity.',
  ),
  PujaBookEntry(
    id: 'tyohar-chhath',
    kind: PujaBookKind.tyohar,
    titleHi: 'छठ महापर्व व सूर्य षष्ठी व्रत',
    titleMr: 'छठ महापर्व व सूर्य षष्ठी पूजन क्रम',
    titleEn: 'Chhath Mahaparva (Surya Shashthi)',
    subtitleHi: 'कार्तिक शुक्ल चतुर्थी से सप्तमी • अस्त व उदय दोनों सूर्य को अर्घ्य',
    subtitleMr: 'कार्तिक शुद्ध चतुर्थी ते सप्तमी • अस्तास व उगवत्या सूर्यास अर्घ्य',
    subtitleEn: 'Kartik Shukla 4–7 • Four-Day Solar Discipline',
    timingHi: 'षष्ठी की संध्या (अस्ताचलगामी सूर्य) और सप्तमी प्रातः (उदीयमान सूर्य) पंचांग अनुसार।',
    timingMr: 'कार्तिक षष्ठीस सायंकाळी आणि सप्तमीस पहाटे सूर्योदयाच्या वेळी अर्घ्य.',
    timingEn: 'Sunset on Kartik Shukla Shashthi and sunrise on Saptami per Panchang.',
    samagriHi: [
      'बांस का स्वच्छ सूप या दउरा (टोकरी)',
      'गेहूँ व गुड़ से बना पारंपरिक ठेकुआ, चावल के लड्डू व गन्ना',
      'केला, डाभ नींबू, सिंघाड़ा, अदरक-हल्दी पौधे व मिट्टी का दीप',
    ],
    samagriMr: [
      'बांबूचे स्वच्छ सूप किंवा टोपली (दउरा)',
      'गहू व गुळापासून बनवलेला ठेकुआ, भाताचे लाडू व ऊस',
      'केळी, आंबेहळद, लिंबू, फळे व अर्घ्यासाठी स्वच्छ दूध-पाणी',
    ],
    samagriEn: [
      'Woven bamboo winnowing tray (soop) and basket (daura)',
      'Traditional thekua (wheat & jaggery), rice laddus, and sugarcane',
      'Bananas, citrus, seasonal tubers, and pure water & milk for arghya',
    ],
    stepsHi: [
      'प्रथम दिन (नहाय-खाय): घर की पूर्ण स्वच्छता के बाद लौकी-भात का सात्विक भोजन ग्रहण किया जाता है।',
      'द्वितीय दिन (खरना): सायंकाल मिट्टी के चूल्हे पर गुड़ की खीर व रोटी बनाकर प्रसाद ग्रहण के बाद निर्जला व्रत आरंभ होता है।',
      'तृतीय दिन (संध्या अर्घ्य): परिवार के साथ नदी या स्वच्छ घाट/जलकुंड पर डूबते सूर्य को बांस के सूप से अर्घ्य देते हैं।',
      'चतुर्थ दिन (उषा अर्घ्य): उगते सूर्य को अर्घ्य देकर अदरक व ठेकुआ प्रसाद से व्रत का समापन होता है।',
    ],
    stepsMr: [
      'पहिला दिवस (नहाय-खाय): स्वच्छतेने स्नान करून दुधीभोपळ्याची भाजी व भाताचे सात्विक भोजन घेतले जाते.',
      'दुसरा दिवस (खरना): सायंकाळी गुळाची खीर व पोळीचा नैवेद्य दाखवून उपवास सुरू होतो.',
      'तिसरा दिवस (सायंकाळचे अर्घ्य): नदीकाठी किंवा स्वच्छ कुंडात अस्ताला जाणाऱ्या सूर्याला बांबूच्या सुपातून अर्घ्य दिले जाते.',
      'चौथा दिवस (पहाटेचे अर्घ्य): उगवत्या सूर्यास अर्घ्य अर्पण करून ठेकुआ प्रसादाने व्रताची सांगता केली जाते.',
    ],
    stepsEn: [
      'Day 1 (Nahay-Khay): Deep home cleaning followed by a simple bottle-gourd and rice meal.',
      'Day 2 (Kharna): Evening offering of jaggery kheer and roti before starting the main fast.',
      'Day 3 (Sandhya Arghya): Gather cleanly at sunset with bamboo baskets to salute the setting sun.',
      'Day 4 (Usha Arghya): Welcome the rising sun at dawn with water and milk arghya before breaking the fast.',
    ],
    sankalpMantra: 'ॐ आदित्याय नमः । ॐ छठी मइया रक्षां कुरु ॥',
    guidanceHi:
        'घाट या जलाशय के तट पर प्लास्टिक या कचरा न छोड़ें। बिना भेदभाव और पूर्ण स्वच्छता ही छठ पर्व की पवित्रता है।',
    guidanceMr:
        'नदी किंवा तलावाच्या काठावर कोणताही कचरा वा प्लॅस्टिक टाकू नये; स्वच्छता हेच छठ पूजेचे मुख्य तत्त्व आहे.',
    guidanceEn:
        'Leave riverbanks and ponds spotless—cleanliness, equality, and natural bamboo offerings are the true spirit of Chhath.',
    bodyHi:
        'छठ विश्व के उन अनूठे पर्वों में से है जहाँ केवल उगते ही नहीं, अपितु डूबते हुए सूर्य को भी कृतज्ञता के साथ प्रथम अर्घ्य दिया जाता है।',
    bodyMr:
        'छठ महापर्व हे निसर्गाची स्वच्छता आणि उगवत्या तसेच अस्ताला जाणाऱ्या दोन्ही सूर्याबद्दल कृतज्ञता व्यक्त करणारे अद्वितीय व्रत आहे.',
    bodyEn:
        'Uniquely honoring both the setting and rising sun without intermediaries, Chhath celebrates ecology, gratitude, and community cleanliness.',
  ),
];
