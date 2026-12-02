import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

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
    if (!_formKey.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    try {
      await FirebaseFirestore.instance.collection('sellerApplications').doc(uid).create({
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
      if (mounted) setState(() => _error = e.message ?? 'Could not submit your application.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not submit your application.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(body: Center(child: Text('Sign in to apply as a seller.')));
    }
    final application = FirebaseFirestore.instance.collection('sellerApplications').doc(user.uid);
    return Scaffold(
      appBar: AppBar(title: const Text('Seller verification')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: application.snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Could not load your application status.'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.data?.exists == true) {
            final data = snapshot.data!.data() ?? {};
            final status = data['status'] as String? ?? 'pending';
            final approved = status == 'approved';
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
                          Icon(approved ? Icons.verified_outlined : Icons.hourglass_top_rounded,
                            size: 52, color: approved ? Colors.green : Colors.orange),
                          const SizedBox(height: 14),
                          Text(approved ? 'Seller account approved' : 'Application under review',
                            style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 8),
                          Text(approved
                            ? 'Your seller profile has been approved. You can now publish products and receive orders.'
                            : 'Your application has been received. Product publishing and seller checkout remain locked until an administrator approves your account.',
                            textAlign: TextAlign.center),
                          const SizedBox(height: 14),
                          Text('Business: ${data['businessName'] ?? 'Not provided'}'),
                          Text('Status: $status'),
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
                          Text('Apply to sell on WiseSell', style: Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 8),
                          const Text('Submit your business details for administrator review. Approval is required before publishing products.'),
                          const SizedBox(height: 20),
                          TextFormField(controller: _businessName, maxLength: 120,
                            decoration: const InputDecoration(labelText: 'Business name'),
                            validator: (v) => v == null || v.trim().length < 2 ? 'Enter your business name.' : null),
                          const SizedBox(height: 12),
                          TextFormField(controller: _contactName, maxLength: 120,
                            decoration: const InputDecoration(labelText: 'Contact person'),
                            validator: (v) => v == null || v.trim().length < 2 ? 'Enter a contact name.' : null),
                          const SizedBox(height: 12),
                          TextFormField(controller: _phone, maxLength: 30, keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(labelText: 'Business phone'),
                            validator: (v) => v == null || v.trim().length < 5 ? 'Enter a valid phone number.' : null),
                          const SizedBox(height: 12),
                          TextFormField(controller: _country, maxLength: 80,
                            decoration: const InputDecoration(labelText: 'Country'),
                            validator: (v) => v == null || v.trim().length < 2 ? 'Enter your country.' : null),
                          const SizedBox(height: 12),
                          TextFormField(controller: _description, maxLength: 2000, maxLines: 4,
                            decoration: const InputDecoration(labelText: 'What do you sell? Describe your business.')),
                          if (_error != null) ...[
                            const SizedBox(height: 12),
                            Text(_error!, style: const TextStyle(color: Colors.red)),
                          ],
                          const SizedBox(height: 18),
                          FilledButton(
                            onPressed: _busy ? null : () => _submit(user.uid),
                            child: _busy
                              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : const Text('Submit application'),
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
