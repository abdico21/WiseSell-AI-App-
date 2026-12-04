import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';

class AdminSellerApplicationsScreen extends StatefulWidget {
  const AdminSellerApplicationsScreen({super.key});

  @override
  State<AdminSellerApplicationsScreen> createState() => _AdminSellerApplicationsScreenState();
}

class _AdminSellerApplicationsScreenState extends State<AdminSellerApplicationsScreen> {
  late final Future<bool> _adminAccess = _checkAdminAccess();
  String? _reviewingUserId;

  Future<bool> _checkAdminAccess() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    final token = await user.getIdTokenResult(true);
    return token.claims?['admin'] == true;
  }

  Future<void> _reviewApplication(
    String userId,
    String decision,
  ) async {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Seller application reviews require a backend, which is disabled in free mode.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<bool>(
      future: _adminAccess,
      builder: (context, access) {
        if (access.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (access.data != true) {
          return Scaffold(
            appBar: AppBar(title: Text(l10n.sellerReviewTitle)),
            body: Center(child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(l10n.adminAccessRequired),
            )),
          );
        }
        return Scaffold(
          appBar: AppBar(title: Text(l10n.sellerReviewTitle)),
          body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('sellerApplications')
                .where('status', isEqualTo: 'pending')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(child: Text(l10n.couldNotLoadSellerApplications));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final applications = snapshot.data!.docs;
              if (applications.isEmpty) {
                return Center(child: Text(l10n.noPendingSellerApplications));
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: applications.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final doc = applications[index];
                  final data = doc.data();
                  final busy = _reviewingUserId == doc.id;
                  return Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (data['businessName'] ?? '').toString(),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text('${l10n.applicantDetails}: ${data['contactName'] ?? '—'}'),
                          Text('${l10n.sellerPhoneLabel}: ${data['phone'] ?? '—'}'),
                          Text('${l10n.sellerCountryLabel}: ${data['country'] ?? '—'}'),
                          const SizedBox(height: 8),
                          Text(l10n.sellerDescriptionLabel),
                          Text((data['description'] ?? '—').toString()),
                          const SizedBox(height: 12),
                          if (busy) const LinearProgressIndicator(),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              FilledButton.icon(
                                onPressed: busy ? null : () => _reviewApplication(doc.id, 'approved'),
                                icon: const Icon(Icons.verified_outlined),
                                label: Text(l10n.approveSeller),
                              ),
                              OutlinedButton.icon(
                                onPressed: busy ? null : () => _reviewApplication(doc.id, 'rejected'),
                                icon: const Icon(Icons.close),
                                label: Text(l10n.rejectSeller),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }
}
