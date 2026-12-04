import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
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
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Seller application reviews require the backend, which is disabled in free mode.')),
    );
    return;
    // ignore: dead_code
    final l10n = AppLocalizations.of(context);
    final noteController = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(decision == 'approved' ? l10n.approveSeller : l10n.rejectSeller),
          content: TextField(
            controller: noteController,
            minLines: 3,
            maxLines: 6,
            maxLength: 1000,
            onChanged: (_) => setDialogState(() {}),
            decoration: InputDecoration(
              labelText: l10n.sellerReviewNote,
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: noteController.text.trim().length < 10
                  ? null
                  : () => Navigator.pop(dialogContext, noteController.text.trim()),
              child: Text(decision == 'approved' ? l10n.approveSeller : l10n.rejectSeller),
            ),
          ],
        ),
      ),
    );
    noteController.dispose();
    if (note == null || note.trim().length < 10 || !mounted) return;

    setState(() => _reviewingUserId = userId);
    try {
      await FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('reviewSellerApplication')
          .call({
        'userId': userId,
        'decision': decision,
        'reviewNote': note.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(
            decision == 'approved'
                ? l10n.sellerApplicationApproved
                : l10n.sellerApplicationRejected,
          )),
        );
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? l10n.sellerApplicationReviewFailed)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.sellerApplicationReviewFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _reviewingUserId = null);
    }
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
