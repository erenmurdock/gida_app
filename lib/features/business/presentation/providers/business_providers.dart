import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/business_repository.dart';
import '../../data/mock_business_repository.dart';
import '../../domain/business.dart';

/// İşletme verisinin kaynağı. Supabase'e geçişte yalnızca burası değişir.
final businessRepositoryProvider = Provider<BusinessRepository>(
  (ref) => MockBusinessRepository(),
);

/// Tek işletme (önbellekte kalır; favoriden çıkarıp geri alınca beklenmez).
final businessByIdProvider = FutureProvider.family<Business?, String>(
  (ref, id) => ref.watch(businessRepositoryProvider).getBusinessById(id),
);
