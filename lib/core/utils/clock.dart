import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Şu anki zaman. Testlerde sabit bir saatle ezilebilsin diye provider'dır.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
