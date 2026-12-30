import 'package:rextra_app/features/akses/plan_access.dart';

class _Open extends PlanAccessRepository {
  @override
  bool isOpen(PlanFeature f) => true;
}

/// Untuk tes yang tidak menguji hak akses paket: semua fitur terbuka.
final openPlansOverride = planAccessProvider.overrideWithValue(_Open());
