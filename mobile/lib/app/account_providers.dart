import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/account/account_api.dart';

/// Delete my account, the grace period and Keep my account. main() and tests override it.
final accountApiProvider = Provider<AccountApi>((ref) => throw UnimplementedError('accountApiProvider must be overridden'));
