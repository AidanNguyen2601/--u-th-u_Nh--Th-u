import 'package:flutter/foundation.dart';

/// App dien thoai (Android/iOS) chi phuc vu phe duyet; ban web co day du chuc nang.
/// Muon xem thu giao dien phe duyet tren web: build voi --dart-define=APPROVAL_ONLY=true
const bool kApprovalOnly = bool.fromEnvironment('APPROVAL_ONLY', defaultValue: !kIsWeb);

/// Cac nut hanh dong tren ho so duoc phep o app dien thoai (chi duyet / tra lai)
const Set<String> kMobileBidActions = {'approve', 'return'};
