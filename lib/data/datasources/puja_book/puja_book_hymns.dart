import '../../../domain/entities/puja_book_entry.dart';

/// Curated public-domain classical Aartis, Chalisas, and Stotras for BhaktiDhara.
///
/// Every composition here belongs to long-established pre-1900 Bhakti or Vedic
/// traditions (e.g., Samarth Ramdas Swami, Sant Namdev, Goswami Tulsidas,
/// Pandit Shardha Ram Phillauri [c. 1870], Puranic / Upanishadic texts),
/// formatted cleanly for trilingual reading without third-party app text.
const pujaBookHymns = <PujaBookEntry>[
  // ── CLASSICAL AARTIS ─────────────────────────────────────────────────────
  PujaBookEntry(
    id: 'aarti-01',
    kind: PujaBookKind.aarti,
    titleHi: 'श्री गणेश आरती (जय गणेश देवा)',
    titleMr: 'श्री गणेश आरती (जय गणेश देवा)',
    titleEn: 'Shri Ganesh Aarti (Jai Ganesh Deva)',
    subtitleHi: 'पारंपरिक विघ्नहर्ता आरती • सर्व शुभ कार्यारंभ',
    subtitleMr: 'पारंपरिक श्री गणेश आरती • शुभ कार्यारंभ',
    subtitleEn: 'Traditional Ganesh Aarti • Auspicious Beginning',
    timingHi: 'नित्य प्रातः-संध्या पूजा, बुधवार एवं गणेश चतुर्थी के समय।',
    timingMr: 'नित्य सकाळ-संध्याकाळची पूजा, बुधवार तसेच गणेश चतुर्थीच्या वेळी.',
    timingEn: 'Daily morning or evening puja, Wednesdays, and Ganesh Chaturthi.',
    sankalpMantra: 'ॐ गं गणपतये नमः । वक्रतुण्ड महाकाय सूर्यकोटि समप्रभ ॥',
    guidanceHi:
        'आरती के समय शुद्ध घी या कर्पूर का दीप प्रज्वलित रखें और अंत में पुष्प व जल से आचमन-प्रणाम करें।',
    guidanceMr:
        'आरती करताना शुद्ध तुपाचा किंवा कापुराचा दिवा लावावा आणि शेवटी शांत मनाने नमस्कार करावा.',
    guidanceEn:
        'Light a ghee or camphor lamp while singing gently, and bow mindfully at the close of the aarti.',
    bodyHi: '''जय गणेश, जय गणेश, जय गणेश देवा ।
माता जाकी पार्वती, पिता महादेवा ॥

एकदंत दयावंत, चार भुजाधारी ।
मस्तक सिंदूर सोहे, मूषक की सवारी ॥
पान चढ़े फूल चढ़े, और चढ़े मेवा ।
लड्डुअन का भोग लगे, संत करें सेवा ॥
जय गणेश, जय गणेश, जय गणेश देवा ।
माता जाकी पार्वती, पिता महादेवा ॥

अंधन को आँख देत, कोढ़िन को काया ।
बाँझन को पुत्र देत, निर्धन को माया ॥
सूर श्याम शरण आए, सफल कीजे सेवा ।
माता जाकी पार्वती, पिता महादेवा ॥
जय गणेश, जय गणेश, जय गणेश देवा ।
माता जाकी पार्वती, पिता महादेवा ॥''',
    bodyMr: '''जय गणेश, जय गणेश, जय गणेश देवा ।
माता जाकी पार्वती, पिता महादेवा ॥

एकदंत दयावंत, चार भुजाधारी ।
मस्तक सिंदूर सोहे, मूषक की सवारी ॥
पान चढ़े फूल चढ़े, और चढ़े मेवा ।
लड्डुअन का भोग लगे, संत करें सेवा ॥
जय गणेश, जय गणेश, जय गणेश देवा ।
माता जाकी पार्वती, पिता महादेवा ॥

अंधन को आँख देत, कोढ़िन को काया ।
बाँझन को पुत्र देत, निर्धन को माया ॥
सूर श्याम शरण आए, सफल कीजे सेवा ।
माता जाकी पार्वती, पिता महादेवा ॥
जय गणेश, जय गणेश, जय गणेश देवा ।
माता जाकी पार्वती, पिता महादेवा ॥

भावार्थ: हे पार्वती-महादेव नंदन श्री गणेशा, तुम्ही एकदंत व चार भुजांचे दयाळू स्वामी आहात. दूर्वा, पान, फुले व मोदक-लाडूंच्या नैवेद्याने भक्तांच्या संकटांचे निवारण करणाऱ्या विघ्नहर्त्याला आमचा प्रणाम.''',
    bodyEn: '''Jai Ganesh, Jai Ganesh, Jai Ganesh Deva,
Mata Jaaki Parvati, Pita Mahadeva.

Ekadant Dayawant, Char Bhujadhari,
Mastak Sindoor Sohe, Mooshak Ki Sawari.
Paan Chadhe Phool Chadhe, Aur Chadhe Mewa,
Ladduan Ka Bhog Lage, Sant Karein Sewa.

Andhan Ko Aankh Det, Kodhin Ko Kaaya,
Banjhan Ko Putra Det, Nirdhan Ko Maaya.
Sur Shyam Sharan Aaye, Safal Keeje Sewa,
Mata Jaaki Parvati, Pita Mahadeva.

Meaning: Salutations to Lord Ganesha, son of Goddess Parvati and Lord Shiva, compassionate remover of obstacles who blesses devotees with clarity, courage, and peace.''',
  ),
  PujaBookEntry(
    id: 'aarti-sukhkarta',
    kind: PujaBookKind.aarti,
    titleHi: 'सुखकर्ता दुःखहर्ता (श्री गणेश आरती)',
    titleMr: 'सुखकर्ता दुःखहर्ता (श्री गणेश आरती)',
    titleEn: 'Sukhkarta Dukhharta (Ganesh Aarti)',
    subtitleHi: 'समर्थ रामदास स्वामी विरचित (१७वीं शताब्दी)',
    subtitleMr: 'समर्थ रामदासस्वामी रचित (१७वे शतक)',
    subtitleEn: 'By Samarth Ramdas Swami (17th Century)',
    timingHi: 'प्रत्येक शुभ आरती के प्रथम, संकष्टी चतुर्थी व गणेशोत्सव में।',
    timingMr: 'प्रत्येक मंगल आरतीच्या सुरुवातीला, संकष्टी चतुर्थी व गणेशोत्सवात.',
    timingEn: 'Sung first in daily Marathi aarti, on Sankashti, and during Ganeshotsav.',
    sankalpMantra: 'जय देव जय देव, जय मंगलमूर्ती । दर्शनमात्रे मनकामना पूर्ती ॥',
    guidanceHi:
        'पारंपरिक क्रम में यह आरती सबसे पहले गाकर अन्य देवताओं की आरती प्रारंभ की जाती है।',
    guidanceMr:
        'परंपरेनुसार सर्वप्रथम गणरायाची ही आरती म्हणून इतर देवतांच्या आरत्या गायल्या जातात.',
    guidanceEn:
        'Traditionally recited before all other household aartis to invoke auspiciousness.',
    bodyHi: '''सुखकर्ता दुःखहर्ता वार्ता विघ्नाची ।
नुरवी पुरवी प्रेम कृपा जयाची ।
सर्वांगी सुंदर उटी शेंदूराची ।
कंठी झळके माळ मुक्ताफळांची ॥

जय देव जय देव जय मंगलमूर्ती ।
दर्शनमात्रे मनकामना पूर्ती ॥

रत्नखचित फरा तुज गौरीकुमरा ।
चंदनाची उटी कुंकुम केशरा ।
हीरे जडित मुकुट शोभतो बरा ।
रुणझुणती नूपुरे चरणी घागरिया ॥

लंबोदर पीतांबर फणिवर बंधना ।
सरळ सोंड वक्रतुंड त्रिनयना ।
दास रामाचा वाट पाहे सदना ।
संकटी पावावे निर्वाणी रक्षावे सुरवरवंदना ॥''',
    bodyMr: '''सुखकर्ता दुःखहर्ता वार्ता विघ्नाची ।
नुरवी पुरवी प्रेम कृपा जयाची ।
सर्वांगी सुंदर उटी शेंदूराची ।
कंठी झळके माळ मुक्ताफळांची ॥

जय देव जय देव जय मंगलमूर्ती ।
दर्शनमात्रे मनकामना पूर्ती ॥ धृ. ॥

रत्नखचित फरा तुज गौरीकुमरा ।
चंदनाची उटी कुंकुम केशरा ।
हीरे जडित मुकुट शोभतो बरा ।
रुणझुणती नूपुरे चरणी घागरिया ॥ १ ॥

लंबोदर पीतांबर फणिवरबंधना ।
सरळ सोंड वक्रतुण्ड त्रिनयना ।
दास रामाचा वाट पाहे सदना ।
संकटी पावावे निर्वाणी रक्षावे सुरवरवंदना ॥ २ ॥''',
    bodyEn: '''Sukhkarta Dukhharta Varta Vighnachi,
Nurvi Purvi Prem Krupa Jayachi.
Sarvangi Sundar Uti Shendurachi,
Kanthi Zalke Maal Muktaphalaanchi.

Jai Dev Jai Dev Jai Mangal Murti,
Darshanmatre Man Kamanapurti.

Ratnakhachit Phara Tuj Gauri Kumara,
Chandanachi Uti Kumkum Keshara.
Heere Jadit Mukut Shobhato Bara,
Runzhunti Nupure Charani Ghagariya.

Lambodar Peetambar Phanivar Bandhana,
Saral Sond Vakratund Trinayana.
Das Ramacha Vaat Pahe Sadana,
Sankati Pavaave Nirvani Rakshave Suravarvandana.''',
  ),
  PujaBookEntry(
    id: 'aarti-jagdish',
    kind: PujaBookKind.aarti,
    titleHi: 'ॐ जय जगदीश हरे (विष्णु आरती)',
    titleMr: 'ॐ जय जगदीश हरे (विष्णू आरती)',
    titleEn: 'Om Jai Jagdish Hare (Vishnu Aarti)',
    subtitleHi: 'पं. श्रद्धाराम फिल्लौरी रचित (१८७० ई.)',
    subtitleMr: 'पं. श्रद्धाराम फिल्लौरी रचित (इ.स. १८७०)',
    subtitleEn: 'By Pt. Shardha Ram Phillauri (c. 1870)',
    timingHi: 'नित्य संध्या आरती, गुरुवार, एकादशी एवं सत्यनारायण पूजा में।',
    timingMr: 'नित्य संध्याकाळची आरती, गुरुवार, एकादशी आणि सत्यनारायण पूजेत.',
    timingEn: 'Daily evening worship, Thursdays, Ekadashi, and Satyanarayan puja.',
    sankalpMantra: 'ॐ नमो भगवते वासुदेवाय ।',
    guidanceHi:
        'परिवार के सभी सदस्यों के साथ एकत्र होकर समवेत स्वर में गाना अत्यंत मंगलमय माना जाता है।',
    guidanceMr:
        'कुटुंबातील सर्वांनी एकत्र येऊन शांत व भावपूर्ण स्वरात ही आरती म्हणावी.',
    guidanceEn:
        'Chanted together as a family prayer honoring the all-pervading Sustainer.',
    bodyHi: '''ॐ जय जगदीश हरे, स्वामी जय जगदीश हरे ।
भक्त जनों के संकट, क्षण में दूर करे ॥

जो ध्यावे फल पावे, दुःख बिनसे मन का ।
सुख सम्पत्ति घर आवे, कष्ट मिटे तन का ॥

मात-पिता तुम मेरे, शरण गहूँ मैं किसकी ।
तुम बिन और न दूजा, आस करूँ जिसकी ॥

तुम पूरण परमात्मा, तुम अन्तर्यामी ।
पारब्रह्म परमेश्वर, तुम सबके स्वामी ॥

तुम करुणा के सागर, तुम पालनकर्ता ।
मैं मूरख खलकामी, कृपा करो भर्ता ॥

तुम हो एक अगोचर, सबके प्राणपति ।
किस विधि मिलूँ दयामय, तुमको मैं कुमति ॥

दीनबन्धु दुःखहर्ता, ठाकुर तुम मेरे ।
अपने हाथ उठाओ, द्वार पड़ा तेरे ॥

विषय-विकार मिटाओ, पाप हरो देवा ।
श्रद्धा-भक्ति बढ़ाओ, संतन की सेवा ॥

तन-मन-धन सब कुछ है तेरा ।
तेरा तुझको अर्पण, क्या लागे मेरा ॥''',
    bodyMr: '''ॐ जय जगदीश हरे, स्वामी जय जगदीश हरे ।
भक्त जनों के संकट, क्षण में दूर करे ॥

जो ध्यावे फल पावे, दुःख बिनसे मन का ।
सुख सम्पत्ति घर आवे, कष्ट मिटे तन का ॥

मात-पिता तुम मेरे, शरण गहूँ मैं किसकी ।
तुम बिन और न दूजा, आस करूँ जिसकी ॥

तुम पूरण परमात्मा, तुम अन्तर्यामी ।
पारब्रह्म परमेश्वर, तुम सबके स्वामी ॥

तुम करुणा के सागर, तुम पालनकर्ता ।
मैं मूरख खलकामी, कृपा करो भर्ता ॥

दीनबन्धु दुःखहर्ता, ठाकुर तुम मेरे ।
अपने हाथ उठाओ, द्वार पड़ा तेरे ॥

विषय-विकार मिटाओ, पाप हरो देवा ।
श्रद्धा-भक्ति बढ़ाओ, संतन की सेवा ॥

तन-मन-धन सब कुछ है तेरा ।
तेरा तुझको अर्पण, क्या लागे मेरा ॥

भावार्थ: हे जगदीश्वरा, तुम्हीच आमचे माता-पिता, पालनहार आणि करुणासागर आहात. तन-मन-धन हे सर्व तुमचेच आहे; तेच तुम्हाला समर्पित करताना मनात श्रद्धा आणि भक्ती वृद्धिंगत होवो.''',
    bodyEn: '''Om Jai Jagdish Hare, Swami Jai Jagdish Hare,
Bhakta Janon Ke Sankat, Kshan Mein Door Kare.

Jo Dhyave Phal Pave, Dukh Binase Man Ka,
Sukh Sampatti Ghar Aave, Kasht Mite Tan Ka.

Mata Pita Tum Mere, Sharan Gahun Main Kiski,
Tum Bin Aur Na Dooja, Aas Karun Jiski.

Tum Pooran Paramatma, Tum Antaryami,
Parabrahm Parameshwar, Tum Sabke Swami.

Deenbandhu Dukh Harta, Thakur Tum Mere,
Apne Haath Uthao, Dwar Pada Tere.

Tan Man Dhan Sab Kuch Hai Tera,
Tera Tujhko Arpan, Kya Lage Mera.''',
  ),
  PujaBookEntry(
    id: 'aarti-shiva',
    kind: PujaBookKind.aarti,
    titleHi: 'ॐ जय शिव ओंकारा (शिव आरती)',
    titleMr: 'ॐ जय शिव ओंकारा (शिव आरती)',
    titleEn: 'Om Jai Shiv Omkara (Shiva Aarti)',
    subtitleHi: 'पारंपरिक त्रिगुण शिवानंद आरती • सोमवार व प्रदोष',
    subtitleMr: 'पारंपरिक शिव आरती • सोमवार व प्रदोष व्रत',
    subtitleEn: 'Traditional Shiva Aarti • Monday & Pradosh',
    timingHi: 'सोमवार, प्रदोष काल, श्रावण मास एवं महाशिवरात्रि की पूजा के पश्चात्।',
    timingMr: 'सोमवार, प्रदोष काळ, श्रावण महिना आणि महाशिवरात्रीच्या पूजेनंतर.',
    timingEn: 'On Mondays, Pradosh twilight, Shravan, and Maha Shivaratri.',
    sankalpMantra: 'ॐ नमः शिवाय । कर्पूरगौरं करुणावतारम् ॥',
    guidanceHi:
        'बेलपत्र, शीतल जल और भस्म अर्पण करने के बाद शांत मन से यह आरती गाएँ।',
    guidanceMr:
        'बेलपत्र, स्वच्छ जल आणि भस्म अर्पण केल्यानंतर शांत चित्ताने ही आरती म्हणावी.',
    guidanceEn:
        'Offer bilva leaves and pure water first, then sing calmly at twilight.',
    bodyHi: '''ॐ जय शिव ओंकारा, स्वामी जय शिव ओंकारा ।
ब्रह्मा विष्णु सदाशिव, अर्द्धांगी धारा ॥

एकानन चतुरानन पंचानन राजे ।
हंसासन गरुड़ासन वृषवाहन साजे ॥

दो भुज चार चतुर्भुज दशभुज अति सोहे ।
त्रिगुण रूप निरखते त्रिभुवन जन मोहे ॥

अक्षमाला वनमाला मुंडमाला धारी ।
चंदन मृगमद सोहे भाले शशि धारी ॥

श्वेताम्बर पीताम्बर बाघाम्बर अंगे ।
सनकादिक गरुड़ादिक भूतादिक संगे ॥

कर मध्ये कमंडलु चक्र त्रिशूलधारी ।
सुखकर्ता दुखहर्ता जग पालनकर्ता ॥

ब्रह्मा विष्णु सदाशिव जानत अविवेका ।
प्रणवाक्षर मध्ये ये तीनो एका ॥

त्रिगुण स्वामी जी की आरती जो कोई नर गावे ।
कहत शिवानंद स्वामी मनवांछित फल पावे ॥''',
    bodyMr: '''ॐ जय शिव ओंकारा, स्वामी जय शिव ओंकारा ।
ब्रह्मा विष्णु सदाशिव, अर्द्धांगी धारा ॥

एकानन चतुरानन पंचानन राजे ।
हंसासन गरुड़ासन वृषवाहन साजे ॥

दो भुज चार चतुर्भुज दशभुज अति सोहे ।
त्रिगुण रूप निरखते त्रिभुवन जन मोहे ॥

अक्षमाला वनमाला मुंडमाला धारी ।
चंदन मृगमद सोहे भाले शशि धारी ॥

श्वेताम्बर पीताम्बर बाघाम्बर अंगे ।
सनकादिक गरुड़ादिक भूतादिक संगे ॥

कर मध्ये कमंडलु चक्र त्रिशूलधारी ।
सुखकर्ता दुखहर्ता जग पालनकर्ता ॥

ब्रह्मा विष्णु सदाशिव जानत अविवेका ।
प्रणवाक्षर मध्ये ये तीनो एका ॥

त्रिगुण स्वामी जी की आरती जो कोई नर गावे ।
कहत शिवानंद स्वामी मनवांछित फल पावे ॥''',
    bodyEn: '''Om Jai Shiv Omkara, Swami Jai Shiv Omkara,
Brahma Vishnu Sadashiv, Ardhangi Dhara.

Ekanan Chaturanan Panchanan Raje,
Hansasan Garudasan Vrishavahan Saje.

Akshamala Vanamala Mundamala Dhari,
Chandan Mrigamad Sohe Bhale Shashi Dhari.

Shvetambar Pitambar Baghambar Ange,
Sanakadik Garudadik Bhutadik Sange.

Brahma Vishnu Sadashiv Janat Aviveka,
Pranavakshar Madhye Ye Teeno Eka.

Trigun Swamiji Ki Aarti Jo Koi Nar Gave,
Kahat Shivanand Swami Manvanchhit Phal Pave.''',
  ),
  PujaBookEntry(
    id: 'aarti-lavthavti',
    kind: PujaBookKind.aarti,
    titleHi: 'लवथवती विक्राळा (मराठी शिव आरती)',
    titleMr: 'लवथवती विक्राळा (श्री शंकर आरती)',
    titleEn: 'Lavthavti Vikrala (Marathi Shiva Aarti)',
    subtitleHi: 'समर्थ रामदास स्वामी विरचित (१७वीं शताब्दी)',
    subtitleMr: 'समर्थ रामदासस्वामी रचित (१७वे शतक)',
    subtitleEn: 'By Samarth Ramdas Swami (17th Century)',
    timingHi: 'सोमवार, श्रावण, प्रदोष व नित्य आरती में।',
    timingMr: 'सोमवार, श्रावण मास, प्रदोष काळ व नित्य आरतीच्या वेळी.',
    timingEn: 'On Mondays, Shravan, Pradosh, and daily Marathi home aarti.',
    sankalpMantra: 'जय देव जय देव जय श्री शंकरा । आरती ओवाळू तुज कर्पुरगौरा ॥',
    guidanceHi:
        'यह आरती भगवान शंकर के नीलकंठ स्वरूप एवं समुद्र मंथन की करुणा का स्मरण कराती है।',
    guidanceMr:
        'ही आरती भगवान शंकराचे नीळकंठ स्वरूप आणि भक्तांवरील करुणेचे स्मरण करून देते.',
    guidanceEn:
        'Celebrates Shiva’s cosmic form and selfless compassion in drinking the ocean’s poison.',
    bodyHi: '''लवथवती विक्राळा ब्रह्मांडी माळा ।
विषे कंठ काळा त्रिनेत्री ज्वाळा ।
लावण्य सुंदर मस्तकी वाळा ।
तेथुनिया जळ निर्मळ वाहे झुळझुळा ॥

जय देव जय देव जय श्री शंकरा ।
आरती ओवाळू तुज कर्पुरगौरा ॥

कर्पुरगौरा भोळा नयनी विशाळा ।
अर्धांगी पार्वती सुमनांच्या माळा ।
विभुतीचे उधळण शितकंठ नीळा ।
ऐसा शंकर शोभे उमावेल्हाळा ॥

देवी दैत्य सागर मंथन पै केले ।
त्यामाजी अवचीत हलहल जे उठले ।
ते त्वा असुरपणे प्राशन केले ।
नीळकंठ नाम प्रसिद्ध झाले ॥

व्याघ्रांबर फणिवरधर सुंदर मदनारी ।
पंचानन मनमोहन मुनिजन सुखकारी ।
शतकोटीचे बीज वाचे उच्चारी ।
रघुकुळटिळक रामदासा अंतरी ॥''',
    bodyMr: '''लवथवती विक्राळा ब्रह्मांडी माळा ।
विषे कंठ काळा त्रिनेत्री ज्वाळा ।
लावण्य सुन्दर मस्तकी वाळा ।
तेथुनिया जळ निर्मळ वाहे झुळझुळा ॥

जय देव जय देव जय श्री शंकरा ।
आरती ओवाळू तुज कर्पुरगौरा ॥ धृ. ॥

कर्पुरगौरा भोळा नयनी विशाळा ।
अर्धांगी पार्वती सुमनांच्या माळा ।
विभुतीचे उधळण शितकंठ नीळा ।
ऐसा शंकर शोभे उमावेल्हाळा ॥ १ ॥

देवी दैत्य सागर मंथन पै केले ।
त्यामाजी अवचीत हलहल जे उठले ।
ते त्वा असुरपणे प्राशन केले ।
नीळकंठ नाम प्रसिद्ध झाले ॥ २ ॥

व्याघ्रांबर फणिवरधर सुंदर मदनारी ।
पंचानन मनमोहन मुनिजन सुखकारी ।
शतकोटीचे बीज वाचे उच्चारी ।
रघुकुळटिळक रामदासा अंतरी ॥ ३ ॥''',
    bodyEn: '''Lavthavti Vikrala Brahmandi Mala,
Vishe Kanth Kala Trinetri Jwala.
Lavanya Sundar Mastaki Vala,
Tethuniya Jal Nirmal Vahe Zhulzhula.

Jai Dev Jai Dev Jai Shri Shankara,
Aarti Ovaloo Tuj Karpuragaura.

Karpuragaura Bhola Nayani Vishala,
Ardhangi Parvati Sumananchya Mala.
Devi Daitya Sagar Manthan Pai Kele,
Neelkanth Naam Prasiddha Zhale.

Vyaghrambar Phanivardhar Sundar Madanari,
Raghukul Tilak Ramadasa Antari.''',
  ),
  PujaBookEntry(
    id: 'aarti-durga',
    kind: PujaBookKind.aarti,
    titleHi: 'जय अम्बे गौरी (माँ दुर्गा आरती)',
    titleMr: 'जय अम्बे गौरी (दुर्गा माता आरती)',
    titleEn: 'Jai Ambe Gauri (Durga Aarti)',
    subtitleHi: 'पारंपरिक शक्ति वंदना • नवरात्रि व शुक्रवार',
    subtitleMr: 'पारंपरिक दुर्गा स्तुती • नवरात्री व मंगळवार-शुक्रवार',
    subtitleEn: 'Traditional Devi Aarti • Navratri & Fridays',
    timingHi: 'नवरात्रि के नौ दिन, अष्टमी, नवमी और मंगलवार-शुक्रवार की संध्या में।',
    timingMr: 'नवरात्रीचे नऊ दिवस, दुर्गाष्टमी, नवमी तसेच मंगळवार-शुक्रवारच्या पूजेत.',
    timingEn: 'During the nine nights of Navratri, Ashtami, and Tuesday/Friday evening puja.',
    sankalpMantra: 'सर्वमङ्गलमाङ्गल्ये शिवे सर्वार्थसाधिके । नारायणि नमोऽस्तु ते ॥',
    guidanceHi:
        'माँ को लाल पुष्प, रोली-कुमकुम और गुड़-चने का सात्विक भोग अर्पित कर आरती करें।',
    guidanceMr:
        'देवीला लाल फुले, हळद-कुंकू व सात्विक नैवेद्य अर्पण करून भक्तिभावाने आरती करावी.',
    guidanceEn:
        'Offer red flowers, kumkum, and simple satvik prasad before singing the aarti.',
    bodyHi: '''जय अम्बे गौरी, मैया जय श्यामा गौरी ।
तुमको निशदिन ध्यावत, हरि ब्रह्मा शिवरी ॥

माँग सिंदूर बिराजत, टीको मृगमद को ।
उज्ज्वल से दोऊ नैना, चंद्रवदन नीको ॥

कनक समान कलेवर, रक्ताम्बर राजे ।
रक्त-पुष्प गल माला, कण्ठन पर साजे ॥

केहरि वाहन राजत, खड्ग खप्परधारी ।
सुर-नर मुनि-जन सेवत, तिनके दुखहारी ॥

कानन कुंडल शोभित, नासाग्रे मोती ।
कोटिक चंद्र दिवाकर, राजत सम ज्योती ॥

शुम्भ निशुम्भ विदारे, महिषासुर घाती ।
धूम्र विलोचन नैना, निशदिन मदमाती ॥

चंद्रसूर्य धृत शीश, मुकुट पर राजैं ।
त्रिभुवन से नर नारी, तेरी दुति छाजें ॥

जो जन तुमको ध्यावत, निशदिन मन लाई ।
ताके दुख दरिद्र, निकट नहिं आई ॥''',
    bodyMr: '''जय अम्बे गौरी, मैया जय श्यामा गौरी ।
तुमको निशदिन ध्यावत, हरि ब्रह्मा शिवरी ॥

माँग सिंदूर बिराजत, टीको मृगमद को ।
उज्ज्वल से दोऊ नैना, चंद्रवदन नीको ॥

कनक समान कलेवर, रक्ताम्बर राजे ।
रक्त-पुष्प गल माला, कण्ठन पर साजे ॥

केहरि वाहन राजत, खड्ग खप्परधारी ।
सुर-नर मुनि-जन सेवत, तिनके दुखहारी ॥

कानन कुंडल शोभित, नासाग्रे मोती ।
कोटिक चंद्र दिवाकर, राजत सम ज्योती ॥

शुम्भ निशुम्भ विदारे, महिषासुर घाती ।
धूम्र विलोचन नैना, निशदिन मदमाती ॥

जो जन तुमको ध्यावत, निशदिन मन लाई ।
ताके दुख दरिद्र, निकट नहिं आई ॥

भावार्थ: हे जगज्जननी अंबामाते, ब्रह्मा-विष्णू-महेश देखील तुझे नित्य ध्यान करतात. भक्तांचे दुःख व दारिद्र्य दूर करणाऱ्या मातेचा आम्ही कृतज्ञतेने जयजयकार करतो.''',
    bodyEn: '''Jai Ambe Gauri, Maiya Jai Shyama Gauri,
Tumko Nishdin Dhyavat, Hari Brahma Shivari.

Mang Sindur Birajat, Tiko Mrigamad Ko,
Ujjwal Se Dou Naina, Chandravadan Niko.

Kanak Saman Kalevar, Raktambar Raje,
Rakt Pushp Gal Mala, Kanthan Par Saje.

Kehari Vahan Rajat, Khadga Khappar Dhari,
Sur Nar Muni Jan Sevat, Tinke Dukh Hari.

Jo Jan Tumko Dhyavat, Nishidin Man Lai,
Take Dukh Daridra, Nikat Nahin Aai.''',
  ),
  PujaBookEntry(
    id: 'aarti-lakshmi',
    kind: PujaBookKind.aarti,
    titleHi: 'ॐ जय लक्ष्मी माता (महालक्ष्मी आरती)',
    titleMr: 'ॐ जय लक्ष्मी माता (महालक्ष्मी आरती)',
    titleEn: 'Om Jai Lakshmi Mata (Lakshmi Aarti)',
    subtitleHi: 'पारंपरिक दीपावली व शुक्रवार आरती',
    subtitleMr: 'पारंपरिक दिवाळी व शुक्रवारची आरती',
    subtitleEn: 'Traditional Diwali & Friday Aarti',
    timingHi: 'शुक्रवार, कोजागिरी पूर्णिमा और दीपावली लक्ष्मी पूजन के समय।',
    timingMr: 'शुक्रवार, कोजागिरी पौर्णिमा व दिवाळीतील लक्ष्मीपूजनाच्या वेळी.',
    timingEn: 'On Fridays, Kojagiri Purnima, and Diwali Lakshmi Puja evening.',
    sankalpMantra: 'ॐ श्रीं ह्रीं श्रीं कमले कमलालये प्रसीद प्रसीद ॥',
    guidanceHi:
        'लक्ष्मी पूजन में स्वच्छता, शांत वाणी और घर में सौहार्द को ही सच्चा ऐश्वर्य माना गया है।',
    guidanceMr:
        'लक्ष्मीपूजनाचा खरा अर्थ घरातील स्वच्छता, कष्टाची कमाई व परस्पर स्नेह जपणे हा आहे.',
    guidanceEn:
        'True prosperity in Lakshmi puja honors cleanliness, honest livelihood, and harmony at home.',
    bodyHi: '''ॐ जय लक्ष्मी माता, मैया जय लक्ष्मी माता ।
तुमको निशदिन सेवत, हरि विष्णु विधाता ॥

उमा, रमा, ब्रह्माणी, तुम ही जग-माता ।
सूर्य-चन्द्रमा ध्यावत, नारद ऋषि गाता ॥

दुर्गा रूप निरंजनी, सुख सम्पत्ति दाता ।
जो कोई तुमको ध्यावत, ऋद्धि-सिद्धि धन पाता ॥

तुम पाताल-निवासिनि, तुम ही शुभदाता ।
कर्म-प्रभाव-प्रकाशिनी, भवनिधि की त्राता ॥

जिस घर में तुम रहतीं, सब सद्गुण आता ।
सब सम्भव हो जाता, मन नहीं घबराता ॥

तुम बिन यज्ञ न होते, वस्त्र न कोई पाता ।
खान-पान का वैभव, सब तुमसे आता ॥

शुभ-गुण मंदिर सुंदर, क्षीरोदधि-जाता ।
रत्न चतुर्दश तुम बिन, कोई नहीं पाता ॥

महालक्ष्मीजी की आरती, जो कोई जन गाता ।
उर आनन्द समाता, पाप उतर जाता ॥''',
    bodyMr: '''ॐ जय लक्ष्मी माता, मैया जय लक्ष्मी माता ।
तुमको निशदिन सेवत, हरि विष्णु विधाता ॥

उमा, रमा, ब्रह्माणी, तुम ही जग-माता ।
सूर्य-चन्द्रमा ध्यावत, नारद ऋषि गाता ॥

दुर्गा रूप निरंजनी, सुख सम्पत्ति दाता ।
जो कोई तुमको ध्यावत, ऋद्धि-सिद्धि धन पाता ॥

जिस घर में तुम रहतीं, सब सद्गुण आता ।
सब सम्भव हो जाता, मन नहीं घबराता ॥

शुभ-गुण मंदिर सुंदर, क्षीरोदधि-जाता ।
रत्न चतुर्दश तुम बिन, कोई नहीं पाता ॥

महालक्ष्मीजी की आरती, जो कोई जन गाता ।
उर आनन्द समाता, पाप उतर जाता ॥

भावार्थ: ज्या घरात सद्गुण, प्रामाणिकपणा आणि शांती असते तेथे महालक्ष्मीचा निवास असतो. सुख, सद्बुद्धी व समृद्धी देणाऱ्या आई महालक्ष्मीला आमचा नमस्कार.''',
    bodyEn: '''Om Jai Lakshmi Mata, Maiya Jai Lakshmi Mata,
Tumko Nishdin Sevat, Hari Vishnu Vidhata.

Uma Rama Brahmani, Tum Hi Jag Mata,
Surya Chandrama Dhyavat, Narad Rishi Gata.

Durga Roop Niranjani, Sukh Sampatti Data,
Jo Koi Tumko Dhyavat, Riddhi Siddhi Dhan Pata.

Jis Ghar Mein Tum Rahtin, Sab Sadgun Aata,
Sab Sambhav Ho Jata, Man Nahin Ghabrata.

Mahalakshmi Ji Ki Aarti, Jo Koi Jan Gata,
Ur Anand Samata, Paap Utar Jata.''',
  ),
  PujaBookEntry(
    id: 'aarti-hanuman',
    kind: PujaBookKind.aarti,
    titleHi: 'आरती कीजै हनुमान लला की',
    titleMr: 'आरती कीजै हनुमान लला की (हनुमान आरती)',
    titleEn: 'Aarti Keeje Hanuman Lala Ki',
    subtitleHi: 'पारंपरिक रामानंदी परंपरा • मंगलवार व शनिवार',
    subtitleMr: 'पारंपरिक रामानंदी परंपरा • मंगळवार व शनिवार',
    subtitleEn: 'Classical Ramanandi Tradition • Tuesdays & Saturdays',
    timingHi: 'मंगलवार, शनिवार, हनुमान जयंती एवं सुंदरकांड पाठ के उपरांत।',
    timingMr: 'मंगळवार, शनिवार, हनुमान जयंती व सुंदरकांड पाठानंतर.',
    timingEn: 'On Tuesdays, Saturdays, Hanuman Jayanti, and after Sundarkand recitation.',
    sankalpMantra: 'बुद्धिर्बलं यशो धैर्यं निर्भयत्वमरोगता । अजाड्यं वाक्पटुत्वं च हनुमत्स्मरणाद्भवेत् ॥',
    guidanceHi:
        'हनुमान जी को सिंदूर, चमेली का तेल अथवा स्वच्छ तुलसी दल अर्पित कर श्रीराम का स्मरण करें।',
    guidanceMr:
        'हनुमानास शेंदूर, चमेलीचे तेल किंवा तुळशीपत्र अर्पण करून प्रभू श्रीरामांचे स्मरण करावे.',
    guidanceEn:
        'Offer tulsi leaves and remember Lord Rama as the source of Hanuman’s strength and humility.',
    bodyHi: '''आरती कीजै हनुमान लला की ।
दुष्ट दलन रघुनाथ कला की ॥

जाके बल से गिरिवर काँपै ।
रोग-दोष जाके निकट न झाँपै ॥
अंजनि पुत्र महा बलदाई ।
संतन के प्रभु सदा सहाई ॥

दे बीरा रघुनाथ पठाए ।
लंका जारि सिया सुधि लाए ॥
लंका सो कोट समुद्र सी खाई ।
जात पवनसुत बार न लाई ॥

लंका जारि असुर संहारे ।
सियाराम जी के काज सँवारे ॥
लक्ष्मण मूर्छित पड़े सकारे ।
आनि सजीवन प्राण उबारे ॥

पैठि पताल तोरि जम-कारे ।
अहिरावन की भुजा उखारे ॥
बाएँ भुजा असुर दल मारे ।
दाहिने भुजा संत जन तारे ॥

सुर नर मुनि जन आरती उतारें ।
जय जय जय हनुमान उचारें ॥
कंचन थार कपूर लौ छाई ।
आरती करत अंजना माई ॥''',
    bodyMr: '''आरती कीजै हनुमान लला की ।
दुष्ट दलन रघुनाथ कला की ॥

जाके बल से गिरिवर काँपै ।
रोग-दोष जाके निकट न झाँपै ॥
अंजनि पुत्र महा बलदाई ।
संतन के प्रभु सदा सहाई ॥

दे बीरा रघुनाथ पठाए ।
लंका जारि सिया सुधि लाए ॥
लंका सो कोट समुद्र सी खाई ।
जात पवनसुत बार न लाई ॥

लंका जारि असुर संहारे ।
सियाराम जी के काज सँवारे ॥
लक्ष्मण मूर्छित पड़े सकारे ।
आनि सजीवन प्राण उबारे ॥

सुर नर मुनि जन आरती उतारें ।
जय जय जय हनुमान उचारें ॥
कंचन थार कपूर लौ छाई ।
आरती करत अंजना माई ॥''',
    bodyEn: '''Aarti Keeje Hanuman Lala Ki,
Dusht Dalan Raghunath Kala Ki.

Jake Bal Se Girivar Kampai,
Rog Dosh Jake Nikat Na Jhampai.
Anjani Putra Maha Baldai,
Santan Ke Prabhu Sada Sahai.

De Beera Raghunath Pathaye,
Lanka Jari Siya Sudhi Laye.
Lakshman Moorchhit Pade Sakare,
Aani Sajeevan Pran Ubare.

Sur Nar Muni Jan Aarti Utarein,
Jai Jai Jai Hanuman Ucharein.
Kanchan Thar Kapoor Lau Chhai,
Aarti Karat Anjana Mai.''',
  ),
  PujaBookEntry(
    id: 'aarti-yuge-atthavis',
    kind: PujaBookKind.aarti,
    titleHi: 'युगे अठ्ठावीस विटेवरी उभा (विट्ठल आरती)',
    titleMr: 'युगे अठ्ठावीस विटेवरी उभा (श्री विठ्ठल आरती)',
    titleEn: 'Yuge Atthavis (Pandharpur Vitthal Aarti)',
    subtitleHi: 'संत नामदेव महाराज रचित (१३वीं शताब्दी • वारकरी परंपरा)',
    subtitleMr: 'संत नामदेव महाराज रचित (१३वे शतक • वारकरी संप्रदाय)',
    subtitleEn: 'By Sant Namdev Maharaj (13th Century • Warkari)',
    timingHi: 'आषाढ़ी-कार्तिकी एकादशी और नित्य महाराष्ट्र आरती क्रम में।',
    timingMr: 'आषाढी-कार्तिकी एकादशी व नित्य मराठी आरती क्रमात.',
    timingEn: 'On Ashadhi & Kartiki Ekadashi and in traditional Marathi aarti sequence.',
    sankalpMantra: 'जय देव जय देव जय पांडुरंगा । रखुमाईवल्लभा राहीच्या वल्लभा पावे जिवलगा ॥',
    guidanceHi:
        'तुलसी की माला व सात्विक भाव के साथ पंढरपुर के श्री विठ्ठल का ध्यान करें।',
    guidanceMr:
        'तुळशीची माळ व सात्विक भक्तीसह पंढरीनाथाचे स्मरण करावे; हीच खरी वारी.',
    guidanceEn:
        'Meditate on Lord Vitthal of Pandharpur with simplicity, tulsi, and humility.',
    bodyHi: '''युगे अठ्ठावीस विटेवरी उभा ।
वामांगी रखुमाई दिसे दिव्य शोभा ।
पुंडलिकाचे भेटी परब्रह्म आलें गा ।
चरणी वाहे भीमा उद्धरी जगा ॥

जय देव जय देव जय पांडुरंगा ।
रखुमाईवल्लभा राहीच्या वल्लभा पावे जिवलगा ॥

तुळसीमाळा गळां कर ठेवूनि कटी ।
कांसे पीतांबर कस्तुरी लल्लाटी ।
देव सुरवर नित्य येती भेटी ।
गरुड हनुमंत पुढे उभे राहती ॥

धन्य वेणुनाद अनुक्षेत्रपाळा ।
सुवर्णाची कमळें वनमाळा गळां ।
राही रखुमाबाई राणीया सकळा ।
ओंवाळिती राजा विठोबा सावळा ॥''',
    bodyMr: '''युगे अठ्ठावीस विटेवरी उभा ।
वामांगी रखुमाई दिसे दिव्य शोभा ।
पुंडलिकाचे भेटी परब्रह्म आलें गा ।
चरणी वाहे भीमा उद्धरी जगा ॥

जय देव जय देव जय पांडुरंगा ।
रखुमाईवल्लभा राहीच्या वल्लभा पावे जिवलगा ॥ धृ. ॥

तुळसीमाळा गळां कर ठेवूनि कटी ।
कांसे पीतांबर कस्तुरी लल्लाटी ।
देव सुरवर नित्य येती भेटी ।
गरुड हनुमंत पुढे उभे राहती ॥ १ ॥

धन्य वेणुनाद अनुक्षेत्रपाळा ।
सुवर्णाची कमळें वनमाळा गळां ।
राही रखुमाबाई राणीया सकळा ।
ओंवाळिती राजा विठोबा सावळा ॥ २ ॥''',
    bodyEn: '''Yuge Atthavis Vitevari Ubha,
Vamangi Rakhumai Dise Divya Shobha.
Pundalikache Bheti Parabrahma Aale Ga,
Charani Vahe Bhima Uddhari Jaga.

Jai Dev Jai Dev Jai Panduranga,
Rakhumaivallabha Rahichya Vallabha Pave Jivalaga.

Tulsi Mala Gala Kar Thevuni Kati,
Kanse Pitambar Kasturi Lallati.
Owaliti Raja Vithoba Savala.''',
  ),
  PujaBookEntry(
    id: 'aarti-ghalin-lotangan',
    kind: PujaBookKind.aarti,
    titleHi: 'घालीन लोटांगण व मंत्रपुष्पांजलि (समापन प्रार्थना)',
    titleMr: 'घालीन लोटांगण व मंत्रपुष्पांजली (आरती समापन)',
    titleEn: 'Ghalin Lotangan & Mantra Pushpanjali',
    subtitleHi: 'संत नामदेव व वैदिक समापन प्रार्थना',
    subtitleMr: 'संत नामदेव अभंग व वैदिक मंत्रपुष्पांजली',
    subtitleEn: 'Sant Namdev Surrender Prayer & Vedic Finale',
    timingHi: 'सभी आरतियों के उपरांत पूजा समापन के समय।',
    timingMr: 'सर्व आरत्या झाल्यावर हातात फुले व अक्षता घेऊन म्हणावे.',
    timingEn: 'Chanted at the close of aarti with flowers in folded hands.',
    sankalpMantra: 'त्वमेव माता च पिता त्वमेव । त्वमेव बन्धुश्च सखा त्वमेव ॥',
    guidanceHi:
        'प्रणाम करते समय जान-अनजाने में हुई पूजा की त्रुटियों के लिए क्षमा प्रार्थना अवश्य करें।',
    guidanceMr:
        'पूजेत कळत-नकळत राहिलेल्या न्यूनतेबद्दल भगवंताची क्षमा मागून फुले चरणी अर्पण करावीत.',
    guidanceEn:
        'Close with a humble prayer for forgiveness of any oversight in ritual.',
    bodyHi: '''घालीन लोटांगण वंदीन चरण ।
डोळ्यांनी पाहीन रूप तुझें ।
प्रेमें आलिंगन आनंदे पूजिन ।
भावें ओवाळीन म्हणे नामा ॥

त्वमेव माता च पिता त्वमेव ।
त्वमेव बन्धुश्च सखा त्वमेव ।
त्वमेव विद्या द्रविणं त्वमेव ।
त्वमेव सर्वं मम देव देव ॥

कायेन वाचा मनसेन्द्रियैर्वा
बुद्ध्यात्मना वा प्रकृतिस्वभावात् ।
करोमि यद्यत् सकलं परस्मै
नारायणायेति समर्पयामि ॥

ॐ यज्ञेन यज्ञमयजन्त देवास्तानि धर्माणि प्रथमान्यासन् ।
ते ह नाकं महिमानः सचन्त यत्र पूर्वे साध्याः सन्ति देवाः ॥''',
    bodyMr: '''घालीन लोटांगण वंदीन चरण ।
डोळ्यांनी पाहीन रूप तुझें ।
प्रेमें आलिंगन आनंदे पूजिन ।
भावें ओवाळीन म्हणे नामा ॥

त्वमेव माता च पिता त्वमेव ।
त्वमेव बन्धुश्च सखा त्वमेव ।
त्वमेव विद्या द्रविणं त्वमेव ।
त्वमेव सर्वं मम देव देव ॥

कायेन वाचा मनसेन्द्रियैर्वा
बुद्ध्यात्मना वा प्रकृतिस्वभावात् ।
करोमि यद्यत् सकलं परस्मै
नारायणायेति समर्पयामि ॥

ॐ यज्ञेन यज्ञमयजन्त देवास्तानि धर्माणि प्रथमान्यासन् ।
ते ह नाकं महिमानः सचन्त यत्र पूर्वे साध्याः सन्ति देवाः ॥''',
    bodyEn: '''Ghalin Lotangan Vandin Charan,
Dolyani Pahin Roop Tujhe.
Preme Alingan Anande Pujin,
Bhave Ovalin Mhane Nama.

Tvameva Mata Cha Pita Tvameva,
Tvameva Bandhushcha Sakha Tvameva.
Tvameva Vidya Dravinam Tvameva,
Tvameva Sarvam Mama Deva Deva.

Kayena Vacha Manasendriyairva,
Buddhyatmana Va Prakritih Svabhavat.
Karomi Yadyat Sakalam Parasmai,
Narayanayeti Samarpayami.''',
  ),

  // ── CLASSICAL CHALISAS & STOTRAS ──────────────────────────────────────────
  PujaBookEntry(
    id: 'chalisa-hanuman',
    kind: PujaBookKind.chalisa,
    titleHi: 'श्री हनुमान चालीसा',
    titleMr: 'श्री हनुमान चालीसा',
    titleEn: 'Shri Hanuman Chalisa',
    subtitleHi: 'गोस्वामी तुलसीदास रचित (१६वीं शताब्दी • ४० चौपाई)',
    subtitleMr: 'गोस्वामी तुलसीदास रचित (१६वे शतक • ४० चौपाया)',
    subtitleEn: 'By Goswami Tulsidas (16th Century • 40 Verses)',
    timingHi: 'मंगलवार, शनिवार अथवा नित्य प्रातः स्नान के पश्चात्।',
    timingMr: 'मंगळवार, शनिवार किंवा दररोज सकाळी स्नानानंतर शांत चित्ताने.',
    timingEn: 'Daily morning or evening, especially on Tuesdays and Saturdays.',
    sankalpMantra: 'संकट कटै मिटै सब पीरा । जो सुमिरै हनुमत बलबीरा ॥',
    guidanceHi:
        'चालीसा का पाठ स्पष्ट उच्चारण एवं राम-नाम के प्रति श्रद्धा के साथ करें; शीघ्रता न करें।',
    guidanceMr:
        'हनुमान चालीसा म्हणताना प्रत्येक चौपाई शांतपणे व स्पष्ट उच्चारात वाचावी.',
    guidanceEn:
        'Read unhurriedly with focus on courage, humility, and devotion to Shri Rama.',
    bodyHi: '''॥ दोहा ॥
श्रीगुरु चरन सरोज रज, निज मनु मुकुरु सुधारि ।
बरनऊँ रघुबर बिमल जसु, जो दायकु फल चारि ॥
बुद्धिहीन तनु जानिके, सुमिरौं पवन-कुमार ।
बल बुद्धि बिद्या देहु मोहिं, हरहु कलेस बिकार ॥

॥ चौपाई ॥
जय हनुमान ज्ञान गुन सागर । जय कपीस तिहुँ लोक उजागर ॥
राम दूत अतुलित बल धामा । अंजनि-पुत्र पवनसुत नामा ॥
महाबीर बिक्रम बजरंगी । कुमति निवार सुमति के संगी ॥
कंचन बरन बिराज सुबेसा । कानन कुंडल कुंचित केसा ॥
हाथ बज्र औ ध्वजा बिराजै । काँधे मूँज जनेऊ साजै ॥
संकर सुवन केसरीनंदन । तेज प्रताप महा जग बन्दन ॥
विद्यावान गुनी अति चातुर । राम काज करिबे को आतुर ॥
प्रभु चरित्र सुनिबे को रसिया । राम लखन सीता मन बसिया ॥
सूक्ष्म रूप धरि सियहिं दिखावा । बिकट रूप धरि लंक जरावा ॥
भीम रूप धरि असुर सँहारे । रामचंद्र के काज सँवारे ॥
लाय सजीवन लखन जियाये । श्रीरघुबीर हरषि उर लाये ॥
रघुपति कीन्ही बहुत बड़ाई । तुम मम प्रिय भरतहि सम भाई ॥
सहस बदन तुम्हरो जस गावैं । अस कहि श्रीपति कंठ लगावैं ॥
सनकादिक ब्रह्मादि मुनीसा । नारद सारद सहित अहीसा ॥
जम कुबेर दिगपाल जहाँ ते । कबि कोबिद कहि सके कहाँ ते ॥
तुम उपकार सुग्रीवहिं कीन्हा । राम मिलाय राज पद दीन्हा ॥
तुम्हरो मंत्र बिभीषन माना । लंकेस्वर भए सब जग जाना ॥
जुग सहस्र जोजन पर भानू । लील्यो ताहि मधुर फल जानू ॥
प्रभु मुद्रिका मेलि मुख माहीं । जलधि लाँघि गये अचरज नाहीं ॥
दुर्गम काज जगत के जेते । सुगम अनुग्रह तुम्हरे तेते ॥
राम दुआरे तुम रखवारे । होत न आज्ञा बिनु पैसारे ॥
सब सुख लहै तुम्हारी सरना । तुम रक्षक काहू को डर ना ॥
आपन तेज सम्हारो आपै । तीनों लोक हाँक तें काँपै ॥
भूत पिसाच निकट नहिं आवै । महाबीर जब नाम सुनावै ॥
नासै रोग हरै सब पीरा । जपत निरंतर हनुमत बीरा ॥
संकट तें हनुमान छुड़ावै । मन क्रम बचन ध्यान जो लावै ॥
सब पर राम तपस्वी राजा । तिन के काज सकल तुम साजा ॥
और मनोरथ जो कोई लावै । सोइ अमित जीवन फल पावै ॥
चारों जुग परताप तुम्हारा । है परसिद्ध जगत उजियारा ॥
साधु-संत के तुम रखवारे । असुर निकंदन राम दुलारे ॥
अष्ट सिद्धि नौ निधि के दाता । अस बर दीन जानकी माता ॥
राम रसायन तुम्हरे पासा । सदा रहो रघुपति के दासा ॥
तुम्हरे भजन राम को पावै । जनम-जनम के दुख बिसरावै ॥
अन्तकाल रघुबर पुर जाई । जहाँ जन्म हरि-भक्त कहाई ॥
और देवता चित्त न धरई । हनुमत सेइ सर्ब सुख करई ॥
संकट कटै मिटै सब पीरा । जो सुमिरै हनुमत बलबीरा ॥
जै जै जै हनुमान गोसाईं । कृपा करहु गुरुदेव की नाईं ॥
जो सत बार पाठ कर कोई । छूटहि बंदि महा सुख होई ॥
जो यह पढ़ै हनुमान चालीसा । होय सिद्धि साखी गौरीसा ॥
तुलसीदास सदा हरि चेरा । कीजै नाथ हृदय मँह डेरा ॥

॥ दोहा ॥
पवनतनय संकट हरन, मंगल मूरति रूप ।
राम लखन सीता सहित, हृदय बसहु सुर भूप ॥''',
    bodyMr: '''॥ दोहा ॥
श्रीगुरु चरन सरोज रज, निज मनु मुकुरु सुधारि ।
बरनऊँ रघुबर बिमल जसु, जो दायकु फल चारि ॥
बुद्धिहीन तनु जानिके, सुमिरौं पवन-कुमार ।
बल बुद्धि बिद्या देहु मोहिं, हरहु कलेस बिकार ॥

॥ चौपाई ॥
जय हनुमान ज्ञान गुन सागर । जय कपीस तिहुँ लोक उजागर ॥
राम दूत अतुलित बल धामा । अंजनि-पुत्र पवनसुत नामा ॥
महाबीर बिक्रम बजरंगी । कुमति निवार सुमति के संगी ॥
कंचन बरन बिराज सुबेसा । कानन कुंडल कुंचित केसा ॥
हाथ बज्र औ ध्वजा बिराजै । काँधे मूँज जनेऊ साजै ॥
संकर सुवन केसरीनंदन । तेज प्रताप महा जग बन्दन ॥
विद्यावान गुनी अति चातुर । राम काज करिबे को आतुर ॥
प्रभु चरित्र सुनिबे को रसिया । राम लखन सीता मन बसिया ॥
सूक्ष्म रूप धरि सियहिं दिखावा । बिकट रूप धरि लंक जरावा ॥
भीम रूप धरि असुर सँहारे । रामचंद्र के काज सँवारे ॥
लाय सजीवन लखन जियाये । श्रीरघुबीर हरषि उर लाये ॥
रघुपति कीन्ही बहुत बड़ाई । तुम मम प्रिय भरतहि सम भाई ॥
सहस बदन तुम्हरो जस गावैं । अस कहि श्रीपति कंठ लगावैं ॥
सनकादिक ब्रह्मादि मुनीसा । नारद सारद सहित अहीसा ॥
जम कुबेर दिगपाल जहाँ ते । कबि कोबिद कहि सके कहाँ ते ॥
तुम उपकार सुग्रीवहिं कीन्हा । राम मिलाय राज पद दीन्हा ॥
तुम्हरो मंत्र बिभीषन माना । लंकेस्वर भए सब जग जाना ॥
जुग सहस्र जोजन पर भानू । लील्यो ताहि मधुर फल जानू ॥
प्रभु मुद्रिका मेलि मुख माहीं । जलधि लाँघि गये अचरज नाहीं ॥
दुर्गम काज जगत के जेते । सुगम अनुग्रह तुम्हरे तेते ॥
राम दुआरे तुम रखवारे । होत न आज्ञा बिनु पैसारे ॥
सब सुख लहै तुम्हारी सरना । तुम रक्षक काहू को डर ना ॥
आपन तेज सम्हारो आपै । तीनों लोक हाँक तें काँपै ॥
भूत पिसाच निकट नहिं आवै । महाबीर जब नाम सुनावै ॥
नासै रोग हरै सब पीरा । जपत निरंतर हनुमत बीरा ॥
संकट तें हनुमान छुड़ावै । मन क्रम बचन ध्यान जो लावै ॥
सब पर राम तपस्वी राजा । तिन के काज सकल तुम साजा ॥
और मनोरथ जो कोई लावै । सोइ अमित जीवन फल पावै ॥
चारों जुग परताप तुम्हारा । है परसिद्ध जगत उजियारा ॥
साधु-संत के तुम रखवारे । असुर निकंदन राम दुलारे ॥
अष्ट सिद्धि नौ निधि के दाता । अस बर दीन जानकी माता ॥
राम रसायन तुम्हरे पासा । सदा रहो रघुपति के दासा ॥
तुम्हरे भजन राम को पावै । जनम-जनम के दुख बिसरावै ॥
अन्तकाल रघुबर पुर जाई । जहाँ जन्म हरि-भक्त कहाई ॥
और देवता चित्त न धरई । हनुमत सेइ सर्ब सुख करई ॥
संकट कटै मिटै सब पीरा । जो सुमिरै हनुमत बलबीरा ॥
जै जै जै हनुमान गोसाईं । कृपा करहु गुरुदेव की नाईं ॥
जो सत बार पाठ कर कोई । छूटहि बंदि महा सुख होई ॥
जो यह पढ़ै हनुमान चालीसा । होय सिद्धि साखी गौरीसा ॥
तुलसीदास सदा हरि चेरा । कीजै नाथ हृदय मँह डेरा ॥

॥ दोहा ॥
पवनतनय संकट हरन, मंगल मूरति रूप ।
राम लखन सीता सहित, हृदय बसहु सुर भूप ॥''',
    bodyEn: '''Shri Hanuman Chalisa — 40 devotional verses in Awadhi composed by Goswami Tulsidas (16th century).

Opening Doha:
Shri Guru Charan Saroj Raj, Nij Manu Mukuru Sudhari,
Baranau Raghuvar Bimal Jasu, Jo Dayaku Phal Chari.
Buddhiheen Tanu Janike, Sumirau Pavan Kumar,
Bal Buddhi Vidya Dehu Mohin, Harahu Kalesh Bikaar.

Key Closing Prayer:
Sankat Kate Mite Sab Peera, Jo Sumirai Hanumat Balbeera.
Pavan Tanay Sankat Haran, Mangal Murti Roop,
Ram Lakhan Sita Sahit, Hridaya Basahu Sur Bhoop.

Summary: Reciting the Hanuman Chalisa reminds the mind of fearlessness, wisdom, selfless service, and steadfast devotion to Lord Rama.''',
  ),
  PujaBookEntry(
    id: 'chalisa-maruti',
    kind: PujaBookKind.chalisa,
    titleHi: 'भीमरूपी महारुद्र (मारुति स्तोत्र)',
    titleMr: 'भीमरूपी महारुद्र (श्री मारुती स्तोत्र)',
    titleEn: 'Bhimarupi Maharudra (Maruti Stotra)',
    subtitleHi: 'समर्थ रामदास स्वामी विरचित (१७वीं शताब्दी)',
    subtitleMr: 'समर्थ रामदासस्वामी रचित (१७वे शतक)',
    subtitleEn: 'By Samarth Ramdas Swami (17th Century)',
    timingHi: 'शनिवार व मंगलवार प्रातः व्यायाम या पूजा से पूर्व।',
    timingMr: 'शनिवार, मंगळवार किंवा दररोज सकाळी बल व धैर्यासाठी पठण.',
    timingEn: 'Recited on Saturdays, Tuesdays, or daily for strength and courage.',
    sankalpMantra: 'भीमरूपी महारुद्रा वज्र हनुमान मारुती । वनारी अंजनीसूता रामदूता प्रभंजना ॥',
    guidanceHi:
        'यह स्तोत्र बालकों और बड़ों सभी में शारीरिक स्फूर्ति, निर्भयता और कर्तव्यनिष्ठा जगाता है।',
    guidanceMr:
        'समर्थांनी रचलेले हे स्तोत्र मनोबल, आरोग्य आणि निर्भयता देणारे आहे.',
    guidanceEn:
        'Instills discipline, vitality, and fearless resolve in household practitioners.',
    bodyHi: '''भीमरूपी महारुद्रा वज्र हनुमान मारुती ।
वनारी अंजनीसूता रामदूता प्रभंजना ॥

महाबळी प्राणदाता सकळां उठवी बळें ।
सौख्यकारी दुःखहारी दूत वैष्णव गायका ॥

दीननाथा दयावंता सर्व संकटनिवारणा ।
रामचंद्रकृपापात्रा दास मारुति नम्र गा ॥

अतुलित बल धामा, स्वर्णशैलाभदेहा
दनुजवनकृशानुं ज्ञानिनामग्रगण्यम् ।
सकलगुणनिधानं वानराणामधीशं
रघुपतिप्रियभक्तं वातजातं नमामि ॥''',
    bodyMr: '''भीमरूपी महारुद्रा वज्र हनुमान मारुती ।
वनारी अंजनीसूता रामदूता प्रभंजना ॥

महाबळी प्राणदाता सकळां उठवी बळें ।
सौख्यकारी दुःखहारी दूत वैष्णव गायका ॥

दीननाथा दयावंता सर्व संकटनिवारणा ।
रामचंद्रकृपापात्रा दास मारुति नम्र गा ॥

अतुलित बल धामा, स्वर्णशैलाभदेहा
दनुजवनकृशानुं ज्ञानिनामग्रगण्यम् ।
सकलगुणनिधानं वानराणामधीशं
रघुपतिप्रियभक्तं वातजातं नमामि ॥''',
    bodyEn: '''Bheemaroopi Maharudra Vajra Hanuman Maruti,
Vanaari Anjanisuta Ramduta Prabhanjana.

Mahabali Pranadata Sakalan Uthavee Bale,
Saukhyakari Dukhhari Doot Vaishnav Gayaka.

Deenanatha Dayavanta Sarva Sankatanivarana,
Ramchandrakrupapatra Das Maruti Namra Ga.

Meaning: Salutations to Bajrangbali Maruti, messenger of Shri Rama and remover of fear and distress.''',
  ),
  PujaBookEntry(
    id: 'chalisa-ganesh',
    kind: PujaBookKind.chalisa,
    titleHi: 'श्री गणेश चालीसा',
    titleMr: 'श्री गणेश चालीसा',
    titleEn: 'Shri Ganesh Chalisa',
    subtitleHi: 'पारंपरिक विघ्ननाशक स्तुति • बुधवार व चतुर्थी',
    subtitleMr: 'पारंपरिक गणेश स्तुती • बुधवार व संकष्टी चतुर्थी',
    subtitleEn: 'Traditional Ganesha Hymn • Wednesdays & Chaturthi',
    timingHi: 'बुधवार, संकष्टी चतुर्थी व नवीन कार्य के शुभारंभ से पहले।',
    timingMr: 'बुधवार, संकष्टी चतुर्थी आणि नव्या कामाच्या आरंभापूर्वी.',
    timingEn: 'On Wednesdays, Sankashti Chaturthi, and before new studies or work.',
    sankalpMantra: 'जय गणपति सदगुण सदन, कविवर बदन कृपाल ।',
    guidanceHi:
        'चालीसा के पूर्व दूर्वा और शुद्ध जल अर्पित कर बुद्धि-विवेक की प्रार्थना करें।',
    guidanceMr:
        'पाठ करण्यापूर्वी गणपतीस दूर्वा अर्पण करून सद्बुद्धीची प्रार्थना करावी.',
    guidanceEn:
        'Offer durva grass and seek clarity before starting studies or work.',
    bodyHi: '''॥ दोहा ॥
जय गणपति सदगुण सदन, कविवर बदन कृपाल ।
विघ्न हरण मंगल करण, जय जय गिरिजालाल ॥

॥ चौपाई ॥
जय जय जय गणपति गणराजू । मंगल भरण करण शुभ काजू ॥
जै गजबदन सदन सुखदाता । विश्व विनायका बुद्धि विधाता ॥
वक्र तुण्ड शुची शुण्ड सुहावना । तिलक त्रिपुण्ड भाल मन भावन ॥
राजत मणि मुक्तन उर माला । स्वर्ण मुकुट शिर नयन विशाला ॥
पुस्तक पाणि कुठार त्रिशूलं । मोदक भोग सुगन्धित फूलं ॥
सुन्दर पीताम्बर तन साजित । चरण पादुका मुनि मन राजित ॥
धनि शिव सुवन षडानन भ्राता । गौरी लालन विश्व-विख्याता ॥
ऋद्धि-सिद्धि तव चंवर सुधारे । मूषक वाहन सोहत द्वारे ॥
कहौ जन्म शुभ कथा तुम्हारी । अति शुची पावन मंगलकारी ॥
गणनायक गुण ज्ञान निधाना । पूजित प्रथम रूप भगवाना ॥
तुम्हारे भजन सकल सुख पावै । संकट दुख सब दूर नसावै ॥

॥ दोहा ॥
विघ्न हरण मंगल करण, निज जन पर करुणामय ।
जय जय जय गणपति देव, सब विधि मंगलमय ॥''',
    bodyMr: '''॥ दोहा ॥
जय गणपति सदगुण सदन, कविवर बदन कृपाल ।
विघ्न हरण मंगल करण, जय जय गिरिजालाल ॥

॥ चौपाई ॥
जय जय जय गणपति गणराजू । मंगल भरण करण शुभ काजू ॥
जै गजबदन सदन सुखदाता । विश्व विनायका बुद्धि विधाता ॥
वक्र तुण्ड शुची शुण्ड सुहावना । तिलक त्रिपुण्ड भाल मन भावन ॥
राजत मणि मुक्तन उर माला । स्वर्ण मुकुट शिर नयन विशाला ॥
पुस्तक पाणि कुठार त्रिशूलं । मोदक भोग सुगन्धित फूलं ॥
सुन्दर पीताम्बर तन साजित । चरण पादुका मुनि मन राजित ॥
धनि शिव सुवन षडानन भ्राता । गौरी लालन विश्व-विख्याता ॥
ऋद्धि-सिद्धि तव चंवर सुधारे । मूषक वाहन सोहत द्वारे ॥
गणनायक गुण ज्ञान निधाना । पूजित प्रथम रूप भगवाना ॥
तुम्हारे भजन सकल सुख पावै । संकट दुख सब दूर नसावै ॥

भावार्थ: विघ्नहर्ता, ज्ञान-निधान आणि मंगलकारक श्री गणरायाची ही स्तुती सर्व शुभ कार्यांमध्ये सफलता आणि मानसिक शांती देणारी आहे.''',
    bodyEn: '''Jai Ganapati Sadguna Sadana, Kavivara Badana Kripala,
Vighna Harana Mangala Karana, Jaya Jaya Girijalala.

Jaya Jaya Jaya Ganapati Ganaraju, Mangala Bharana Karana Shubha Kaju.
Jai Gajabadana Sadana Sukhadata, Vishva Vinayaka Buddhi Vidhata.

Gananayaka Guna Gyana Nidhana, Pujita Prathama Rupa Bhagavana.
A traditional devotional hymn praising Lord Ganesha, worshipped first before all beginnings.''',
  ),
  PujaBookEntry(
    id: 'chalisa-sankat-nashan',
    kind: PujaBookKind.chalisa,
    titleHi: 'संकटनाशन गणेश स्तोत्र (नारद पुराण)',
    titleMr: 'संकटनाशन गणेश स्तोत्र (नारद पुराण)',
    titleEn: 'Sankata Nashana Ganesha Stotram',
    subtitleHi: 'नारद पुराण से उद्धृत द्वादश नाम स्तोत्र',
    subtitleMr: 'नारद पुराणातील श्री गणेशाची १२ पवित्र नावे',
    subtitleEn: 'From the Narada Purana • Twelve Sacred Names',
    timingHi: 'संकष्टी चतुर्थी व किसी भी कठिन परिस्थिति में त्रिकाल पठनीय।',
    timingMr: 'संकष्टी चतुर्थीला तसेच कोणत्याही अडचणीच्या वेळी त्रिकाळ पठण.',
    timingEn: 'Chanted morning, noon, or evening — especially on Sankashti Chaturthi.',
    sankalpMantra: 'प्रणम्य शिरसा देवं गौरीपुत्रं विनायकम् ।',
    guidanceHi:
        'इसमें गणेश जी के १२ प्रसिद्ध नाम हैं: वक्रतुंड, एकदंत, कृष्णपिंगाक्ष, गजवक्त्र, लंबोदर, विकट, विघ्नराजेंद्र, धूम्रवर्ण, भालचंद्र, विनायक, गणपति और गजानन।',
    guidanceMr:
        'या स्तोत्रात श्री गणेशाच्या वक्रतुंड, एकदंत ते गजानन अशा बारा नावांचे स्मरण केले आहे.',
    guidanceEn:
        'Recites the twelve classical names of Ganesha from Vakratunda to Gajanana.',
    bodyHi: '''प्रणम्य शिरसा देवं गौरीपुत्रं विनायकम् ।
भक्तावासं स्मरेन्नित्यमायुःकामार्थसिद्धये ॥ १ ॥

प्रथमं वक्रतुण्डं च एकदन्तं द्वितीयकम् ।
तृतीयं कृष्णपिङ्गाक्षं गजवक्त्रं चतुर्थकम् ॥ २ ॥

लम्बोदरं पञ्चमं च षष्ठं विकटमेव च ।
सप्तमं विघ्नराजं च धूम्रवर्णं तथाष्टमम् ॥ ३ ॥

नवमं भालचन्द्रं च दशमं तु विनायकम् ।
एकादशं गणपतिं द्वादशं तु गजाननम् ॥ ४ ॥

द्वादशैतानि नामानि त्रिसन्ध्यं यः पठेन्नरः ।
न च विघ्नभयं तस्य सर्वसिद्धिकरं प्रभो ॥ ५ ॥''',
    bodyMr: '''प्रणम्य शिरसा देवं गौरीपुत्रं विनायकम् ।
भक्तावासं स्मरेन्नित्यमायुःकामार्थसिद्धये ॥ १ ॥

प्रथमं वक्रतुण्डं च एकदन्तं द्वितीयकम् ।
तृतीयं कृष्णपिङ्गाक्षं गजवक्त्रं चतुर्थकम् ॥ २ ॥

लम्बोदरं पञ्चमं च षष्ठं विकटमेव च ।
सप्तमं विघ्नराजं च धूम्रवर्णं तथाष्टमम् ॥ ३ ॥

नवमं भालचन्द्रं च दशमं तु विनायकम् ।
एकादशं गणपतिं द्वादशं तु गजाननम् ॥ ४ ॥

द्वादशैतानि नामानि त्रिसन्ध्यं यः पठेन्नरः ।
न च विघ्नभयं तस्य सर्वसिद्धिकरं प्रभो ॥ ५ ॥''',
    bodyEn: '''Pranamya Shirasa Devam Gauriputram Vinayakam,
Bhaktavasam Smaren Nityam Ayuh Kamartha Siddhaye.

Prathamam Vakratundam Cha Ekadantam Dvitiyakam,
Tritiyam Krishna Pingaksham Gajavaktram Chaturthakam.

Lambodaram Panchamam Cha Shashtham Vikatameva Cha,
Saptamam Vighnarajam Cha Dhumravarnam Tathashtamam.

Navamam Bhalachandram Cha Dashamam Tu Vinayakam,
Ekadasham Ganapatim Dwadasham Tu Gajanana.

Dwadashaitani Namani Trisandhyam Yah Pathen Narah,
Na Cha Vighna Bhayam Tasya Sarva Siddhi Karam Prabhoh.''',
  ),
  PujaBookEntry(
    id: 'chalisa-atharvashirsha',
    kind: PujaBookKind.chalisa,
    titleHi: 'श्री गणपति अथर्वशीर्ष (मुख्य भाग)',
    titleMr: 'श्री गणपती अथर्वशीर्ष (प्रमुख श्लोक)',
    titleEn: 'Shri Ganapati Atharvashirsha (Core Verses)',
    subtitleHi: 'अथर्ववेदीय उपनिषद् परंपरा',
    subtitleMr: 'अथर्ववेदीय उपनिषद् परंपरा',
    subtitleEn: 'Atharvavedic Upanishad Tradition',
    timingHi: 'गणेशोत्सव, विनायक व संकष्टी चतुर्थी पर अभिषेक व पाठ के लिए।',
    timingMr: 'संकष्टी चतुर्थी, गणेशोत्सव व दूर्वा-अभिषेकाच्या वेळी पठणासाठी.',
    timingEn: 'Chanted during Sankashti, Ganeshotsav, and Durva archana.',
    sankalpMantra: 'ॐ नमस्ते गणपतये । त्वमेव प्रत्यक्षं तत्त्वमसि ॥',
    guidanceHi:
        'प्रत्येक आवर्तन के बाद श्री गणेश को एक-एक दूर्वा अथवा अक्षत अर्पित किए जाते हैं।',
    guidanceMr:
        'अथर्वशीर्षाच्या प्रत्येक आवर्तनासोबत गणपतीला दूर्वा व जल अर्पण करण्याची परंपरा आहे.',
    guidanceEn:
        'Offer one fresh blade of durva grass after each calm recitation.',
    bodyHi: '''ॐ भद्रं कर्णेभिः शृणुयाम देवाः ।
भद्रं पश्येमाक्षभिर्यजत्राः ।
स्थिरैरङ्गैस्तुष्टुवाꣳसस्तनूभिः ।
व्यशेम देवहितं यदायुः ॥

ॐ नमस्ते गणपतये ।
त्वमेव प्रत्यक्षं तत्त्वमसि ।
त्वमेव केवलं कर्ताऽसि ।
त्वमेव केवलं धर्ताऽसि ।
त्वमेव केवलं हर्ताऽसि ।
त्वमेव सर्वं खल्विदं ब्रह्मासि ।
त्वं साक्षादात्माऽसि नित्यम् ॥

ऋतं वच्मि । सत्यं वच्मि ॥

ॐ नमो व्रातपतये । नमो गणपतये । नमः प्रमथपतये ।
नमस्तेऽस्तु लम्बोदरायैकदन्ताय विघ्ननाशिने शिवसुताय
श्रीवरदमूर्तये नमः ॥

ॐ शान्तिः शान्तिः शान्तिः ॥''',
    bodyMr: '''ॐ भद्रं कर्णेभिः शृणुयाम देवाः ।
भद्रं पश्येमाक्षभिर्यजत्राः ।
स्थिरैरङ्गैस्तुष्टुवाꣳसस्तनूभिः ।
व्यशेम देवहितं यदायुः ॥

ॐ नमस्ते गणपतये ।
त्वमेव प्रत्यक्षं तत्त्वमसि ।
त्वमेव केवलं कर्ताऽसि ।
त्वमेव केवलं धर्ताऽसि ।
त्वमेव केवलं हर्ताऽसि ।
त्वमेव सर्वं खल्विदं ब्रह्मासि ।
त्वं साक्षादात्माऽसि नित्यम् ॥

ऋतं वच्मि । सत्यं वच्मि ॥

ॐ नमो व्रातपतये । नमो गणपतये । नमः प्रमथपतये ।
नमस्तेऽस्तु लम्बोदरायैकदन्ताय विघ्ननाशिने शिवसुताय
श्रीवरदमूर्तये नमः ॥

ॐ शान्तिः शान्तिः शान्तिः ॥''',
    bodyEn: '''Om Bhadram Karnebhih Shrinuyama Devah, Bhadram Pashyema Akshabhir Yajatrah.

Om Namaste Ganapataye,
Tvam Eva Pratyaksham Tattvam Asi.
Tvam Eva Kevalam Karta Asi,
Tvam Eva Kevalam Dharta Asi,
Tvam Eva Kevalam Harta Asi,
Tvam Eva Sarvam Khalvidam Brahmasi.
Ritam Vachmi, Satyam Vachmi.

Om Namo Vratapataye Namo Ganapataye. Om Shantih Shantih Shantih.''',
  ),
  PujaBookEntry(
    id: 'chalisa-mahalakshmi-ashtakam',
    kind: PujaBookKind.chalisa,
    titleHi: 'श्री महालक्ष्मी अष्टकम्',
    titleMr: 'श्री महालक्ष्मी अष्टकम्',
    titleEn: 'Shri Mahalakshmi Ashtakam',
    subtitleHi: 'पद्म पुराण • इंद्रकृत स्तुति',
    subtitleMr: 'पद्म पुराण • देवराज इंद्रकृत स्तोत्र',
    subtitleEn: 'Padma Purana • Composed by Indra',
    timingHi: 'शुक्रवार की संध्या, मार्गशीर्ष गुरुवार व दीपावली पूजन पर।',
    timingMr: 'शुक्रवारी सायंकाळी, मार्गशीर्ष गुरुवार व दिवाळी पूजनाच्या वेळी.',
    timingEn: 'On Friday evenings, Margashirsha Thursdays, and Diwali.',
    sankalpMantra: 'नमस्तेऽस्तु महामाये श्रीपीठे सुरपूजिते ।',
    guidanceHi:
        'यह अष्टक केवल भौतिक संपदा ही नहीं, बल्कि मानसिक शांति और सर्वपाप निवृत्ति की प्रार्थना है।',
    guidanceMr:
        'या स्तोत्रामध्ये सद्बुद्धी, शांती आणि सर्व प्रकारच्या समृद्धीची प्रार्थना केली आहे.',
    guidanceEn:
        'Prays for both inner clarity and righteous household prosperity.',
    bodyHi: '''नमस्तेऽस्तु महामाये श्रीपीठे सुरपूजिते ।
शङ्खचक्रगदाहस्ते महालक्ष्मि नमोऽस्तु ते ॥ १ ॥

नमस्ते गरुडारूढे कोलासुरभयङ्करि ।
सर्वपापहरे देवि महालक्ष्मि नमोऽस्तु ते ॥ २ ॥

सर्वज्ञे सर्ववरदे सर्वदुष्टभयङ्करि ।
सर्वदुःखहरे देवि महालक्ष्मि नमोऽस्तु ते ॥ ३ ॥

सिद्धिबुद्धिप्रदे देवि भुक्तिमुक्तिप्रदायिनि ।
मन्त्रमूर्ते सदा देवि महालक्ष्मि नमोऽस्तु ते ॥ ४ ॥

आद्यन्तरहिते देवि आद्यशक्ति महेश्वरि ।
योगजे योगसम्भूते महालक्ष्मि नमोऽस्तु ते ॥ ५ ॥''',
    bodyMr: '''नमस्तेऽस्तु महामाये श्रीपीठे सुरपूजिते ।
शङ्खचक्रगदाहस्ते महालक्ष्मि नमोऽस्तु ते ॥ १ ॥

नमस्ते गरुडारूढे कोलासुरभयङ्करि ।
सर्वपापहरे देवि महालक्ष्मि नमोऽस्तु ते ॥ २ ॥

सर्वज्ञे सर्ववरदे सर्वदुष्टभयङ्करि ।
सर्वदुःखहरे देवि महालक्ष्मि नमोऽस्तु ते ॥ ३ ॥

सिद्धिबुद्धिप्रदे देवि भुक्तिमुक्तिप्रदायिनि ।
मन्त्रमूर्ते सदा देवि महालक्ष्मि नमोऽस्तु ते ॥ ४ ॥

आद्यन्तरहिते देवि आद्यशक्ति महेश्वरि ।
योगजे योगसम्भूते महालक्ष्मि नमोऽस्तु ते ॥ ५ ॥''',
    bodyEn: '''Namastestu Mahamaye Shri Peethe Sura Poojite,
Shankha Chakra Gada Haste Mahalakshmi Namostu Te.

Namaste Garudarudhe Kolasura Bhayankari,
Sarva Papa Hare Devi Mahalakshmi Namostu Te.

Siddhi Buddhi Prade Devi Bhukti Mukti Pradayini,
Mantra Murte Sada Devi Mahalakshmi Namostu Te.

Meaning: Salutations to Goddess Mahalakshmi, bestower of intelligence, fulfillment, and liberation.''',
  ),
  PujaBookEntry(
    id: 'chalisa-ram-stuti',
    kind: PujaBookKind.chalisa,
    titleHi: 'श्री रामचन्द्र कृपालु भजु मन (राम स्तुति)',
    titleMr: 'श्री रामचंद्र कृपालु भजु मन (राम स्तुती)',
    titleEn: 'Shri Ramchandra Kripalu (Ram Stuti)',
    subtitleHi: 'गोस्वामी तुलसीदास रचित (१६वीं शताब्दी)',
    subtitleMr: 'गोस्वामी तुलसीदास रचित (१६वे शतक)',
    subtitleEn: 'By Goswami Tulsidas (16th Century)',
    timingHi: 'रामनवमी मध्याह्न आरती और नित्य संध्या वंदना में।',
    timingMr: 'रामनवमी मध्याह्न पूजेत आणि नित्य संध्याकाळच्या स्मरणात.',
    timingEn: 'On Ram Navami noon and daily evening prayer.',
    sankalpMantra: 'श्रीरामचन्द्र कृपालु भजु मन हरण भवभय दारुणम् ।',
    guidanceHi:
        'मन के भय, क्रोध और चंचलता को शांत करने के लिए इस स्तुति का मंद स्वर में गायन करें।',
    guidanceMr:
        'मनातील भीती व चंचलता दूर होण्यासाठी शांत व मधुर स्वरात ही स्तुती म्हणावी.',
    guidanceEn:
        'Sung gently to quiet restlessness and cultivate compassion and steadiness.',
    bodyHi: '''श्रीरामचन्द्र कृपालु भजु मन हरण भवभय दारुणम् ।
नवकंज लोचन कंज मुख कर कंज पद कंजारुणम् ॥

कन्दर्प अगणित अमित छवि नवनील नीरद सुन्दरम् ।
पट पीत मानहु तडित रुचि शुचि नौमि जनक सुतावरम् ॥

भजु दीनबन्धु दिनेश दानव दैत्यवंश निकन्दनम् ।
रघुनन्द आनन्दकन्द कोशलचन्द दशरथ नन्दनम् ॥

सिर मुकुट कुण्डल तिलक चारु उदार अंग विभूषणम् ।
आजानुभुज शर चाप धर संग्राम जित खर दूषणम् ॥

इति वदति तुलसीदास शंकर शेष मुनि मन रंजनम् ।
मम हृदय कंज निवास कुरु कामादि खल दल गंजनम् ॥''',
    bodyMr: '''श्रीरामचन्द्र कृपालु भजु मन हरण भवभय दारुणम् ।
नवकंज लोचन कंज मुख कर कंज पद कंजारुणम् ॥

कन्दर्प अगणित अमित छवि नवनील नीरद सुन्दरम् ।
पट पीत मानहु तडित रुचि शुचि नौमि जनक सुतावरम् ॥

भजु दीनबन्धु दिनेश दानव दैत्यवंश निकन्दनम् ।
रघुनन्द आनन्दकन्द कोशलचन्द दशरथ नन्दनम् ॥

सिर मुकुट कुण्डल तिलक चारु उदार अंग विभूषणम् ।
आजानुभुज शर चाप धर संग्राम जित खर दूषणम् ॥

इति वदति तुलसीदास शंकर शेष मुनि मन रंजनम् ।
मम हृदय कंज निवास कुरु कामादि खल दल गंजनम् ॥''',
    bodyEn: '''Shri Ramchandra Kripalu Bhaju Man Haran Bhavbhaya Darunam,
Navkanj Lochan Kanj Mukh Kar Kanj Pad Kanjarunam.

Kandarp Aganit Amit Chhavi Navneel Neerad Sundaram,
Pat Peet Maanhu Tadit Ruchi Shuchi Naumi Janak Sutavaram.

Iti Vadati Tulsidas Shankar Shesh Muni Man Ranjanam,
Mam Hridaya Kanj Nivaas Kuru Kaamadi Khal Dal Ganjanam.''',
  ),
];
