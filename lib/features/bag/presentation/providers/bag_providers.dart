import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clock.dart';
import '../../data/bag_repository.dart';
import '../../data/mock_bag_repository.dart';
import '../../domain/bag.dart';

/// Paket verisinin kaynağı. Supabase'e geçişte yalnızca burası değişir.
final bagRepositoryProvider = Provider<BagRepository>(
  (ref) => MockBagRepository(clock: ref.watch(clockProvider)),
);

/// Detay ekranındaki paket; bulunamazsa `null`.
final bagByIdProvider = FutureProvider.family<Bag?, String>(
  (ref, id) => ref.watch(bagRepositoryProvider).getBagById(id),
);
