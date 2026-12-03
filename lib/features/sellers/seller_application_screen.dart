import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';

class SellerApplicationScreen extends StatefulWidget {
  const SellerApplicationScreen({super.key});

  @override
  State<SellerApplicationScreen> createState() => _SellerApplicationScreenState();
}

class _SellerApplicationScreenState extends State<SellerApplicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _businessName = TextEditingController();
  final _contactName = TextEditingController();
  final _phone = TextEditingController();
  final _country = TextEditingController();
  final _description = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _businessName.dispose();
    _contactName.dispose();
    _phone.dispose();
    _country.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit(String uid) async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    try {
      await FirebaseFirestore.instance.collection('sellerApplications').doc(uid).set({
        'userId': uid,
        'businessName': _businessName.text.trim(),
        'contactName': _contactName.text.trim(),
        'phone': _phone.text.trim(),
        'country': _country.text.trim(),
        'description': _description.text.trim(),
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      if (mounted) setState(() => _error = e.message ?? l10n.applicationSubmitFailed);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.applicationSubmitFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return Scaffold(body: Center(child: Text(l10n.signInToApplySeller)));
    }
    final application = FirebaseFirestore.instance.collection('sellerApplications').doc(user.uid);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.sellerVerificationTitle)),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: application.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text(l10n.couldNotLoadApplicationStatus));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data?.exists == true) {
            final data = snapshot.data!.data() ?? {};
            final status = data['status'] as String? ?? 'pending';
            final approved = status == 'approved';
            final rejected = status == 'rejected';
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(approved ? Icons.verified_outlined : rejected ? Icons.cancel_outlined : Icons.hourglass_top_rounded,
                            size: 52, color: approved ? Colors.green : rejected ? Colors.red : Colors.orange),
                          const SizedBox(height: 14),
                          Text(approved ? l10n.sellerApprovedTitle : rejected ? l10n.sellerRejectedTitle : l10n.applicationReviewTitle,
                            style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 8),
                          Text(approved
                            ? l10n.sellerApprovedBody
                            : rejected ? l10n.sellerRejectedBody : l10n.applicationPendingBody,
                            textAlign: TextAlign.center),
                          const SizedBox(height: 14),
                          Text(l10n.businessLabel((data['businessName'] ?? 'Not provided').toString())),
                          Text(l10n.statusLabel(status)),
                          if (rejected && data['reviewNote'] is String) ...[
                            const SizedBox(height: 12),
                            Text(data['reviewNote'] as String, textAlign: TextAlign.center),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(l10n.applyToSellTitle, style: Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 8),
                          Text(l10n.applicationIntro),
                          const SizedBox(height: 20),
                          TextFormField(controller: _businessName, maxLength: 120,
                            decoration: InputDecoration(labelText: l10n.businessName),
                            validator: (v) => v == null || v.trim().length < 2 ? l10n.enterBusinessName : null),
                          const SizedBox(height: 12),
                          TextFormField(controller: _contactName, maxLength: 120,
                            decoration: InputDecoration(labelText: l10n.contactPerson),
                            validator: (v) => v == null || v.trim().length < 2 ? l10n.enterContactName : null),
                          const SizedBox(height: 12),
                          TextFormField(controller: _phone, maxLength: 30, keyboardType: TextInputType.phone,
                            decoration: InputDecoration(labelText: l10n.businessPhone),
                            validator: (v) => v == null || v.trim().length < 5 ? l10n.enterValidPhone : null),
                          const SizedBox(height: 12),
                          TextFormField(controller: _country, maxLength: 80,
                            decoration: InputDecoration(labelText: l10n.country),
                            validator: (v) => v == null || v.trim().length < 2 ? l10n.enterCountry : null),
                          const SizedBox(height: 12),
                          TextFormField(controller: _description, maxLength: 2000, maxLines: 4,
                            decoration: InputDecoration(labelText: l10n.sellDescribe)),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(_error!, style: const TextStyle(color: Colors.red)),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _busy ? null : () => _submit(user.uid),
                            child: _busy
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : Text(l10n.submitApplication),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
