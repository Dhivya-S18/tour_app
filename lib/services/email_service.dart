import 'package:flutter/foundation.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

/// EmailService uses standard free SMTP via the `mailer` Dart package.
/// This bypasses Firebase billing completely.
///
/// 🔧 SETUP: 
/// 1. Provide your Gmail address below.
/// 2. Provide an App Password generated from your Google Account Security Settings.
///
/// 🔧 SETUP (one-time): Install the "Trigger Email from Firestore" extension
/// in your Firebase Console → Extensions → and configure with your SMTP credentials.
class EmailService {
  // Removing old dependencies
  // static const String _apiKey = '...';
  // static const String _projectId = '...';

  // Shared REST token injected by AuthService before sending mail.
  // We keep this to prevent breaking existing calls in AuthService
  static void setRestToken(String? token) {}

  // ─────────────────────────────────────────────────────────────────────────
  // 🔐 SMTP CREDENTIALS (FREE)
  // Replace these with your actual Gmail details!
  // Generate an App Password via Google Account -> Security -> 2-Step Verification
  // ─────────────────────────────────────────────────────────────────────────
  static const String _gmailEmail = 'divya965517@gmail.com';
  static const String _gmailAppPassword = 'hniz ctbv grzk bavx'; 

  /// Core method: Send an email directly over SMTP.
  Future<void> _sendMail({
    required String toEmail,
    required String subject,
    required String htmlBody,
    String? plainText,
  }) async {
    // If placeholders aren't replaced, log and exit cleanly so the app doesn't crash during testing
    if (_gmailEmail.contains('YOUR_EMAIL')) {
      debugPrint('[EmailService] SMTP blocked: Please insert your Gmail credentials in email_service.dart');
      return;
    }

    final smtpServer = gmail(_gmailEmail, _gmailAppPassword.replaceAll(' ', ''));

    final message = Message()
      ..from = Address(_gmailEmail, 'Tour Explorer')
      ..recipients.add(toEmail)
      ..subject = subject
      ..text = plainText ?? subject
      ..html = htmlBody;

    try {
      final res = await send(message, smtpServer);
      debugPrint('[EmailService] Mail sent securely offline/online: ${res.mail.subject}');
    } catch (e) {
      debugPrint('[EmailService] Mail delivery failed: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────────────
  // PUBLIC EVENTS
  // ─────────────────────────────────────────────────────────────────────────

  /// Sent after the user completes payment and their trip is confirmed.
  Future<void> sendBookingConfirmation({
    required String toEmail,
    required String userName,
    required String destination,
    required String startDate,
    required String endDate,
    required List<String> guideNames,
    required int members,
    required double totalAmount,
    required String bookingId,
    String? hotel,
    String? transport,
    String? foodOptions,
    List<String> guidePhones = const [],
  }) async {
    await _sendMail(
      toEmail: toEmail,
      subject: '🎉 Booking Confirmed – Your trip to $destination is on!',
      htmlBody: _bookingConfirmationTemplate(
        userName: userName,
        destination: destination,
        startDate: startDate,
        endDate: endDate,
        guideNames: guideNames,
        guidePhones: guidePhones,
        members: members,
        totalAmount: totalAmount,
        bookingId: bookingId,
        hotel: hotel,
        transport: transport,
        foodOptions: foodOptions,
      ),
    );
  }

  /// Sent to the user when their tour request is approved by admin.
  Future<void> sendRequestApproval({
    required String toEmail,
    required String userName,
    required String destination,
    required String startDate,
    required String endDate,
    required List<String> guideNames,
    List<String> guidePhones = const [],
    required double pricePerPerson,
    required int members,
  }) async {
    await _sendMail(
      toEmail: toEmail,
      subject: '✅ Tour Request Approved – Proceed to Payment',
      htmlBody: _requestApprovalTemplate(
        userName: userName,
        destination: destination,
        startDate: startDate,
        endDate: endDate,
        guideNames: guideNames,
        guidePhones: guidePhones,
        pricePerPerson: pricePerPerson,
        members: members,
      ),
    );
  }

  /// Sent to user when a date change is approved.
  Future<void> sendDateChangeApproval({
    required String toEmail,
    required String userName,
    required String destination,
    required String newStartDate,
    required String newEndDate,
    required List<String> guideNames,
    List<String> guidePhones = const [],
  }) async {
    await _sendMail(
      toEmail: toEmail,
      subject: '📅 Date Change Approved – Your trip has been rescheduled!',
      htmlBody: _dateChangeTemplate(
        userName: userName,
        destination: destination,
        newStartDate: newStartDate,
        newEndDate: newEndDate,
        guideNames: guideNames,
        guidePhones: guidePhones,
      ),
    );
  }

  /// Sent to user when their trip is cancelled.
  Future<void> sendCancellationConfirmation({
    required String toEmail,
    required String userName,
    required String destination,
  }) async {
    await _sendMail(
      toEmail: toEmail,
      subject: '❌ Trip Cancelled – $destination',
      htmlBody: _cancellationTemplate(userName: userName, destination: destination),
    );
  }

  /// Sent when a tour request is rejected (e.g., guide unavailability).
  Future<void> sendRequestRejection({
    required String toEmail,
    required String userName,
    required String destination,
    required String suggestions,
  }) async {
    await _sendMail(
      toEmail: toEmail,
      subject: 'Update on Your Tour Request – $destination',
      htmlBody: _requestRejectionTemplate(
        userName: userName,
        destination: destination,
        suggestions: suggestions,
      ),
    );
  }

  // ─────────────────────────────────────────────────────────────────────────
  // HTML TEMPLATES
  // ─────────────────────────────────────────────────────────────────────────

  String _baseTemplate({required String title, required String body}) => '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="UTF-8">
  <style>
    body { font-family: "Segoe UI", Arial, sans-serif; background: #f0f4f8; margin: 0; padding: 0; }
    .wrapper { max-width: 600px; margin: 40px auto; }
    .header { background: linear-gradient(135deg, #1565C0, #0288D1); padding: 40px 32px; border-radius: 20px 20px 0 0; text-align: center; }
    .header h1 { color: white; font-size: 26px; margin: 12px 0 0; }
    .header p { color: rgba(255,255,255,0.85); font-size: 14px; margin: 6px 0 0; }
    .body { background: white; padding: 36px 32px; }
    .row { display: flex; justify-content: space-between; border-bottom: 1px solid #f0f4f8; padding: 14px 0; }
    .row .label { color: #78909C; font-size: 13px; font-weight: 600; }
    .row .value { color: #1A237E; font-size: 14px; font-weight: 700; text-align: right; }
    .badge { display: inline-block; background: #E3F2FD; color: #1565C0; padding: 4px 14px; border-radius: 20px; font-size: 12px; font-weight: 700; margin-top: 4px; }
    .footer { background: #F5F7FA; border-radius: 0 0 20px 20px; padding: 24px 32px; text-align: center; color: #90A4AE; font-size: 12px; }
    .btn { display: inline-block; background: #1565C0; color: white; padding: 14px 32px; border-radius: 12px; text-decoration: none; font-weight: 700; font-size: 15px; margin: 24px 0; }
  </style>
</head>
<body>
  <div class="wrapper">
    <div class="header">
      <img src="https://img.icons8.com/fluency/64/airplane-take-off.png" width="64" alt="✈">
      <h1>$title</h1>
    </div>
    <div class="body">
      $body
    </div>
    <div class="footer">
      <p>© ${DateTime.now().year} TourApp • Your adventure begins here</p>
      <p>If you didn't request this, please ignore this email.</p>
    </div>
  </div>
</body>
</html>
''';

  String _bookingConfirmationTemplate({
    required String userName,
    required String destination,
    required String startDate,
    required String endDate,
    required List<String> guideNames,
    required int members,
    required double totalAmount,
    required String bookingId,
    String? hotel,
    String? transport,
    String? foodOptions,
    List<String> guidePhones = const [],
  }) =>
      _baseTemplate(
        title: 'Trip Confirmed! 🎉',
        body: '''
<p style="font-size:16px;color:#1A237E;">Hi <strong>$userName</strong>,</p>
<p style="color:#455A64;line-height:1.7;">Your booking is confirmed and all set! Your expert guide(s) have been notified and are preparing for your adventure.</p>

<div class="row"><span class="label">📍 Destination</span><span class="value">$destination</span></div>
<div class="row"><span class="label">📅 Travel Dates</span><span class="value">$startDate → $endDate</span></div>
<div class="row"><span class="label">👥 Travelers</span><span class="value">$members Persons</span></div>
<div class="row"><span class="label">🧭 Assigned Guide(s)</span><span class="value">
  ${List.generate(guideNames.length, (i) {
    final name = guideNames[i];
    final phone = i < guidePhones.length ? guidePhones[i] : '';
    return name + (phone.isNotEmpty ? ' (📞 $phone)' : '');
  }).join('<br>')}
</span></div>

${hotel != null ? '<div class="row"><span class="label">🏨 Hotel</span><span class="value">$hotel</span></div>' : ''}
${transport != null ? '<div class="row"><span class="label">🚌 Transport</span><span class="value">$transport</span></div>' : ''}
${foodOptions != null ? '<div class="row"><span class="label">🍲 Food</span><span class="value">$foodOptions</span></div>' : ''}

<div class="row"><span class="label">💳 Amount Paid</span><span class="value" style="color:#2E7D32;">₹${totalAmount.toStringAsFixed(0)}</span></div>
<div class="row"><span class="label">🎫 Booking ID</span><span class="value"><span class="badge">$bookingId</span></span></div>

<p style="color:#455A64;margin-top:24px;line-height:1.7;">Pack your bags and get ready — your guide will be in touch with the full itinerary details soon.</p>
<p style="color:#90A4AE;font-size:12px;">For any queries, simply reply to this email.</p>
''',
      );

  String _requestApprovalTemplate({
    required String userName,
    required String destination,
    required String startDate,
    required String endDate,
    required List<String> guideNames,
    required double pricePerPerson,
    required int members,
    List<String> guidePhones = const [],
  }) =>
      _baseTemplate(
        title: 'Your Request is Approved! ✅',
        body: '''
<p style="font-size:16px;color:#1A237E;">Hi <strong>$userName</strong>,</p>
<p style="color:#455A64;line-height:1.7;">Great news! Your tour request has been reviewed and approved. Complete your payment to lock in your spot.</p>

<div class="row"><span class="label">📍 Destination</span><span class="value">$destination</span></div>
<div class="row"><span class="label">📅 Travel Dates</span><span class="value">$startDate → $endDate</span></div>
<div class="row"><span class="label">👥 Travelers</span><span class="value">$members Persons</span></div>
<div class="row"><span class="label">🧭 Assigned Guide(s)</span><span class="value">
  ${List.generate(guideNames.length, (i) {
    final name = guideNames[i];
    final phone = i < guidePhones.length ? guidePhones[i] : '';
    return name + (phone.isNotEmpty ? ' (📞 $phone)' : '');
  }).join('<br>')}
</span></div>
<div class="row"><span class="label">💰 Price Per Person</span><span class="value">₹${pricePerPerson.toStringAsFixed(0)}</span></div>
<div class="row"><span class="label">💳 Total Amount Due</span><span class="value" style="color:#E65100;">₹${(pricePerPerson * members).toStringAsFixed(0)}</span></div>

<p style="color:#455A64;margin-top:24px;line-height:1.7;">Open the TourApp and navigate to <strong>My Journeys → Upcoming</strong> to complete payment.</p>
''',
      );

  String _dateChangeTemplate({
    required String userName,
    required String destination,
    required String newStartDate,
    required String newEndDate,
    required List<String> guideNames,
    List<String> guidePhones = const [],
  }) =>
      _baseTemplate(
        title: 'Trip Rescheduled! 📅',
        body: '''
<p style="font-size:16px;color:#1A237E;">Hi <strong>$userName</strong>,</p>
<p style="color:#455A64;line-height:1.7;">Your date change request has been approved! Your trip has been successfully rescheduled to the new dates below.</p>

<div class="row"><span class="label">📍 Destination</span><span class="value">$destination</span></div>
<div class="row"><span class="label">📅 New Dates</span><span class="value" style="color:#1565C0;">$newStartDate → $newEndDate</span></div>
<div class="row"><span class="label">🧭 Assigned Guide(s)</span><span class="value">
  ${List.generate(guideNames.length, (i) {
    final name = guideNames[i];
    final phone = i < guidePhones.length ? guidePhones[i] : '';
    return name + (phone.isNotEmpty ? ' (📞 $phone)' : '');
  }).join('<br>')}
</span></div>

<p style="color:#455A64;margin-top:24px;line-height:1.7;">Your guide(s) have been updated and will be expecting you on the new dates. No further action is needed.</p>
''',
      );

  String _cancellationTemplate({
    required String userName,
    required String destination,
  }) =>
      _baseTemplate(
        title: 'Trip Cancellation Confirmed ❌',
        body: '''
<p style="font-size:16px;color:#1A237E;">Hi <strong>$userName</strong>,</p>
<p style="color:#455A64;line-height:1.7;">Your trip to <strong>$destination</strong> has been successfully cancelled as per your request.</p>
<p style="color:#455A64;line-height:1.7;">We're sorry to see your plans change. Whenever you're ready for your next adventure, we'll be here!</p>
<p style="color:#90A4AE;font-size:12px;margin-top:24px;">If this cancellation was unintentional, please contact our support team immediately.</p>
''',
      );

  String _requestRejectionTemplate({
    required String userName,
    required String destination,
    required String suggestions,
  }) =>
      _baseTemplate(
        title: 'Update on Your Request 📩',
        body: '''
<p style="font-size:16px;color:#1A237E;">Hi <strong>$userName</strong>,</p>
<p style="color:#455A64;line-height:1.7;">Thank you for your interest in a trip to <strong>$destination</strong>.</p>
<p style="color:#455A64;line-height:1.7;">We have carefully reviewed your request, but unfortunately, we are unable to fulfill it for the selected dates due to lead guide unavailability or seasonal restrictions.</p>

<div style="background:#FFF9C4; border-left:4px solid #FBC02D; padding:16px; margin:20px 0;">
  <p style="margin:0; font-weight:700; color:#F57F17; font-size:13px;">ADMIN SUGGESTIONS:</p>
  <p style="margin:8px 0 0; color:#5D4037; font-size:14px; line-height:1.5;">$suggestions</p>
</div>

<p style="color:#455A64;line-height:1.7;">We would love to help you plan this trip on alternative dates. Please submit a new request or reach out to us if the suggestions above work for you.</p>
''',
      );
}
