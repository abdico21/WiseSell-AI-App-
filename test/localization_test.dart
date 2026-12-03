import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wisesell_ai/l10n/app_localizations.dart';

void main() {
  const locales = [
    Locale('en'),
    Locale('am'),
    Locale('om'),
    Locale('ti'),
    Locale('so'),
    Locale('aa'),
  ];

  test('all supported WiseSell locales load core commerce copy', () async {
    for (final locale in locales) {
      final strings = await AppLocalizations.delegate.load(locale);
      expect(strings.languageName, isNotEmpty, reason: locale.languageCode);
      expect(strings.signInSubtitle, isNotEmpty, reason: locale.languageCode);
      expect(strings.emailAddress, isNotEmpty, reason: locale.languageCode);
      expect(strings.createAccount, isNotEmpty, reason: locale.languageCode);
      expect(strings.commandCenter, isNotEmpty, reason: locale.languageCode);
      expect(strings.assistantDetail, isNotEmpty, reason: locale.languageCode);
      expect(strings.placeholderNotice, isNotEmpty, reason: locale.languageCode);
      expect(strings.myProducts, isNotEmpty, reason: locale.languageCode);
      expect(strings.sellerVerificationTitle, isNotEmpty, reason: locale.languageCode);
      expect(strings.submitApplication, isNotEmpty, reason: locale.languageCode);
      expect(strings.searchProducts, isNotEmpty, reason: locale.languageCode);
      expect(strings.shoppingCart, isNotEmpty, reason: locale.languageCode);
      expect(strings.orders, isNotEmpty, reason: locale.languageCode);
      expect(strings.paymentConfirmation, isNotEmpty, reason: locale.languageCode);
      expect(strings.aiChooseWorkflow, isNotEmpty, reason: locale.languageCode);
      expect(strings.aiResponseLanguage, isNotEmpty, reason: locale.languageCode);
      expect(strings.aiMessageHint, isNotEmpty, reason: locale.languageCode);
      expect(strings.aiAskButton, isNotEmpty, reason: locale.languageCode);
      expect(strings.aiResponseTitle, isNotEmpty, reason: locale.languageCode);
      expect(strings.aiHandoffTitle, isNotEmpty, reason: locale.languageCode);
      expect(strings.aiTaskBuyer, isNotEmpty, reason: locale.languageCode);
      expect(strings.aiTaskAudio, isNotEmpty, reason: locale.languageCode);
      expect(strings.markShipped, isNotEmpty, reason: locale.languageCode);
      expect(strings.markDelivered, isNotEmpty, reason: locale.languageCode);
      expect(strings.updatingOrder, isNotEmpty, reason: locale.languageCode);
      expect(strings.fulfillmentUpdateFailed, isNotEmpty, reason: locale.languageCode);
      expect(strings.shipmentCarrier, isNotEmpty, reason: locale.languageCode);
      expect(strings.trackingNumber, isNotEmpty, reason: locale.languageCode);
      expect(strings.shipmentDetailsTitle, isNotEmpty, reason: locale.languageCode);
      expect(strings.shipmentDetailsOptional, isNotEmpty, reason: locale.languageCode);
      expect(strings.reportOrderIssue, isNotEmpty, reason: locale.languageCode);
      expect(strings.issueType, isNotEmpty, reason: locale.languageCode);
      expect(strings.deliveryDelay, isNotEmpty, reason: locale.languageCode);
      expect(strings.damagedItem, isNotEmpty, reason: locale.languageCode);
      expect(strings.missingItem, isNotEmpty, reason: locale.languageCode);
      expect(strings.wrongItem, isNotEmpty, reason: locale.languageCode);
      expect(strings.buyerUnavailable, isNotEmpty, reason: locale.languageCode);
      expect(strings.addressProblem, isNotEmpty, reason: locale.languageCode);
      expect(strings.otherIssue, isNotEmpty, reason: locale.languageCode);
      expect(strings.describeIssue, isNotEmpty, reason: locale.languageCode);
      expect(strings.submitReport, isNotEmpty, reason: locale.languageCode);
      expect(strings.submittingReport, isNotEmpty, reason: locale.languageCode);
      expect(strings.issueReportSubmitted, isNotEmpty, reason: locale.languageCode);
      expect(strings.issueReportFailed, isNotEmpty, reason: locale.languageCode);
      expect(strings.adminReviewTitle, isNotEmpty, reason: locale.languageCode);
      expect(strings.adminAccessRequired, isNotEmpty, reason: locale.languageCode);
      expect(strings.noIssues, isNotEmpty, reason: locale.languageCode);
      expect(strings.couldNotLoadIssues, isNotEmpty, reason: locale.languageCode);
      expect(strings.datePendingLabel, isNotEmpty, reason: locale.languageCode);
      expect(strings.latestReviewNote, isNotEmpty, reason: locale.languageCode);
      expect(strings.noReviewHistory, isNotEmpty, reason: locale.languageCode);
      expect(strings.couldNotLoadHistory, isNotEmpty, reason: locale.languageCode);
      expect(strings.issueStatusOpen, isNotEmpty, reason: locale.languageCode);
      expect(strings.issueStatusUnderReview, isNotEmpty, reason: locale.languageCode);
      expect(strings.issueStatusResolved, isNotEmpty, reason: locale.languageCode);
      expect(strings.adminIssue, isNotEmpty, reason: locale.languageCode);
      expect(strings.adminOrder, isNotEmpty, reason: locale.languageCode);
      expect(strings.adminSeller, isNotEmpty, reason: locale.languageCode);
      expect(strings.adminBuyer, isNotEmpty, reason: locale.languageCode);
      expect(strings.issueUpdateFailed, isNotEmpty, reason: locale.languageCode);
      expect(strings.adminReviewTitle, isNotEmpty, reason: locale.languageCode);
      expect(strings.adminAccessRequired, isNotEmpty, reason: locale.languageCode);
      expect(strings.orderIssueReview, isNotEmpty, reason: locale.languageCode);
      expect(strings.activeIssues, isNotEmpty, reason: locale.languageCode);
      expect(strings.allIssues, isNotEmpty, reason: locale.languageCode);
      expect(strings.resolveOrderIssue, isNotEmpty, reason: locale.languageCode);
      expect(strings.moveIssueUnderReview, isNotEmpty, reason: locale.languageCode);
      expect(strings.reviewNoteLabel, isNotEmpty, reason: locale.languageCode);
      expect(strings.startReview, isNotEmpty, reason: locale.languageCode);
      expect(strings.resolveIssue, isNotEmpty, reason: locale.languageCode);
      expect(strings.issueResolved, isNotEmpty, reason: locale.languageCode);
      expect(strings.issueMovedToReview, isNotEmpty, reason: locale.languageCode);
      expect(strings.reviewHistory, isNotEmpty, reason: locale.languageCode);
      expect(strings.issueAdminBoundary, isNotEmpty, reason: locale.languageCode);
      expect(strings.sellerReviewTitle, isNotEmpty, reason: locale.languageCode);
      expect(strings.pendingSellerApplications, isNotEmpty, reason: locale.languageCode);
      expect(strings.noPendingSellerApplications, isNotEmpty, reason: locale.languageCode);
      expect(strings.couldNotLoadSellerApplications, isNotEmpty, reason: locale.languageCode);
      expect(strings.approveSeller, isNotEmpty, reason: locale.languageCode);
      expect(strings.rejectSeller, isNotEmpty, reason: locale.languageCode);
      expect(strings.sellerReviewNote, isNotEmpty, reason: locale.languageCode);
      expect(strings.sellerApplicationApproved, isNotEmpty, reason: locale.languageCode);
      expect(strings.sellerApplicationRejected, isNotEmpty, reason: locale.languageCode);
      expect(strings.sellerApplicationReviewFailed, isNotEmpty, reason: locale.languageCode);
      expect(strings.applicantDetails, isNotEmpty, reason: locale.languageCode);
      expect(strings.sellerPhoneLabel, isNotEmpty, reason: locale.languageCode);
      expect(strings.sellerCountryLabel, isNotEmpty, reason: locale.languageCode);
      expect(strings.sellerDescriptionLabel, isNotEmpty, reason: locale.languageCode);
      expect(strings.sellerRejectedTitle, isNotEmpty, reason: locale.languageCode);
      expect(strings.sellerRejectedBody, isNotEmpty, reason: locale.languageCode);
      expect(strings.stockLabel(5), contains('5'), reason: locale.languageCode);
      expect(strings.checkoutSuccess(1), isNotEmpty, reason: locale.languageCode);
      expect(strings.paymentStartError('network'), contains('network'), reason: locale.languageCode);
    }
  });
}
