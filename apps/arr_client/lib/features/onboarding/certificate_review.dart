library;

import 'package:core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'certificate/show_certificate_review.dart';

final class CertificateTrust {
  const CertificateTrust.certificate(String this.certPin) : customCa = null;

  const CertificateTrust.authority(String this.customCa) : certPin = null;

  final String? certPin;

  final String? customCa;
}

typedef CertificateReview = Future<CertificateTrust?> Function(
  BuildContext context, {
  required Uri url,
  required ServiceFailure failure,
  required String? pinned,
  required bool hasCustomCa,
});

final certificateReviewProvider = Provider<CertificateReview>(
  (ref) => showCertificateReview,
);
