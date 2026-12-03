import '../../domain/entities/aarti_item.dart';
import '../../domain/entities/remote_devotional_catalog.dart';
import '../../domain/repositories/aarti_repository.dart';
import '../../services/backend_service.dart';
import '../datasources/resolved_deity_catalog.dart';

/// Offline-first devotional catalog: complete bundled inventory plus enabled server additions.
class AartiRepositoryImpl implements AartiRepository {
  const AartiRepositoryImpl({this.remoteCatalog});

  final RemoteDevotionalCatalog? remoteCatalog;

  @override
  Future<List<AartiItem>> fetchCatalog() async {
    final catalog = remoteCatalog ?? BackendService.remoteCatalog;
    return catalog.allAartis;
  }
}
