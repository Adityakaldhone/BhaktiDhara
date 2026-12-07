import '../../../domain/entities/puja_book_entry.dart';
import 'puja_book_hymns.dart';
import 'puja_book_observances.dart';
import 'puja_book_readings.dart';

/// Complete Pooja Book catalog compiled cleanly for BhaktiDhara.
const pujaBookCatalog = <PujaBookEntry>[
  ...pujaBookObservances,
  ...pujaBookHymns,
  ...pujaBookReadings,
];

/// Display order for filter chips & default sorting (Paddhati & Vrats first).
const pujaBookKindOrder = <PujaBookKind>[
  PujaBookKind.vrat,
  PujaBookKind.tyohar,
  PujaBookKind.aarti,
  PujaBookKind.chalisa,
  PujaBookKind.mantra,
  PujaBookKind.katha,
];
