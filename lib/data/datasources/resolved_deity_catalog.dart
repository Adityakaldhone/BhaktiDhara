import '../../domain/entities/aarti_item.dart';
import '../../domain/entities/bhakti_deity.dart';
import '../../domain/entities/remote_devotional_catalog.dart';
import 'bhakti_deity_catalog.dart';
import 'bundled_aarti_catalog.dart';

final _snapshots = Expando<List<BhaktiDeity>>();
final _aartiSnapshots = Expando<List<AartiItem>>();

extension ResolvedDeityCatalog on RemoteDevotionalCatalog {
  List<BhaktiDeity> get allDeities => _snapshots[this] ??= List.unmodifiable(
    mergeDeityCatalogs(kBhaktiDeities, deities, deitySort: deitySort),
  );

  /// Complete bundled + remote devotional inventory, merged and sorted once per snapshot.
  List<AartiItem> get allAartis => _aartiSnapshots[this] ??= List.unmodifiable(
    mergeAartiCatalogs(bundledAartiCatalog, aartis, aartiSort: aartiSort),
  );
}
