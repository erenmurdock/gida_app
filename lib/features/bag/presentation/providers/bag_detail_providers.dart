import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../discover/domain/bag.dart';
import '../../../discover/presentation/providers/discover_providers.dart';

/// Detay ekranındaki paket; bulunamazsa `null`.
final bagByIdProvider = FutureProvider.family<Bag?, String>(
  (ref, id) => ref.watch(bagRepositoryProvider).getBagById(id),
);
