import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:wisesell_ai/l10n/app_localizations.dart';

/// Administrator queue for seller-reported order issues.
/// All writes go through the admin-claim-protected callable; Firestore rules
/// keep issue and event writes server-only.
class AdminOrderIssuesScreen extends StatefulWidget {
  const AdminOrderIssuesScreen({super.key});

  @override
  State<AdminOrderIssuesScreen> createState() => _AdminOrderIssuesScreenState();
}

class _AdminOrderIssuesScreenState extends State<AdminOrderIssuesScreen> {
  late final Future<bool> _adminAccess = _checkAdminAccess();
  String _filter = 'active';
  String? _updatingIssueId;

  Future<bool> _checkAdminAccess() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    final token = await user.getIdTokenResult(true);
    return token.claims?['admin'] == true;
  }

  Future<void> _reviewIssue(String issueId, String nextStatus) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Admin issue reviews require the backend, which is disabled in free mode.')),
    );
    return;
    // ignore: dead_code
    final l10n = AppLocalizations.of(context);
    final noteController = TextEditingController();
    final isResolution = nextStatus == 'resolved';
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(isResolution ? l10n.resolveOrderIssue : l10n.moveIssueUnderReview),
          content: TextField(
            controller: noteController,
            minLines: 3,
            maxLines: 6,
            maxLength: 1000,
            onChanged: (_) => setDialogState(() {}),
            decoration: InputDecoration(
              labelText: l10n.reviewNoteLabel,
              border: OutlineInputBorder(),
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
              child: Text(isResolution ? l10n.resolveIssue : l10n.startReview),
            ),
          ],
        ),
      ),
    );
    final trimmedNote = note?.trim();
    noteController.dispose();
    if (trimmedNote == null || trimmedNote.length < 10 || !mounted) return;

    setState(() => _updatingIssueId = issueId);
    try {
      await FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('updateOrderIssueReview')
          .call({'issueId': issueId, 'status': nextStatus, 'note': trimmedNote});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isResolution ? l10n.issueResolved : l10n.issueMovedToReview)),
        );
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? l10n.issueUpdateFailed)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.issueUpdateFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingIssueId = null);
    }
  }

  String _label(String value) => value.replaceAll('_', ' ').toUpperCase();

  String _categoryLabel(String category, AppLocalizations l10n) {
    switch (category) {
      case 'delivery_delay': return l10n.deliveryDelay;
      case 'damaged_item': return l10n.damagedItem;
      case 'missing_item': return l10n.missingItem;
      case 'wrong_item': return l10n.wrongItem;
      case 'buyer_unavailable': return l10n.buyerUnavailable;
      case 'address_problem': return l10n.addressProblem;
      case 'other': return l10n.otherIssue;
      default: return _label(category);
    }
  }

  String _statusLabel(String status, AppLocalizations l10n) {
    switch (status) {
      case 'open': return l10n.issueStatusOpen;
      case 'under_review': return l10n.issueStatusUnderReview;
      case 'resolved': return l10n.issueStatusResolved;
      default: return _label(status);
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
            appBar: AppBar(title: Text(l10n.adminReviewTitle)),
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(l10n.adminAccessRequired),
              ),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(title: Text(l10n.orderIssueReview)),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'active', label: Text(l10n.activeIssues)),
                    ButtonSegment(value: 'all', label: Text(l10n.allIssues)),
                  ],
                  selected: {_filter},
                  onSelectionChanged: (values) => setState(() => _filter = values.first),
                ),
              ),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance.collection('orderIssues')
                      .orderBy('createdAt', descending: true).snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Center(child: Text(l10n.couldNotLoadIssues));
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = snapshot.data!.docs.where((doc) {
                      final status = doc.data()['status'];
                      return _filter == 'all' || status == 'open' || status == 'under_review';
                    }).toList();
                    if (docs.isEmpty) {
                      return Center(child: Text(l10n.noIssues));
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: docs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final doc = docs[index];
                        final data = doc.data();
                        final status = data['status'] as String? ?? 'open';
                        final createdAt = data['createdAt'] as Timestamp?;
                        final date = createdAt == null
                            ? l10n.datePendingLabel
                            : MaterialLocalizations.of(context).formatMediumDate(createdAt.toDate());
                        return Card(
                          child: ExpansionTile(
                            leading: CircleAvatar(
                              child: Icon(status == 'resolved' ? Icons.check_circle_outline : Icons.flag_outlined),
                            ),
                            title: Text(_categoryLabel(data['category'] as String? ?? 'other', l10n)),
                            subtitle: Text('${_statusLabel(status, l10n)} • $date'),
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(data['message'] as String? ?? l10n.noDescription),
                                    const SizedBox(height: 10),
                                    SelectableText('${l10n.adminIssue}: ${doc.id}\n${l10n.adminOrder}: ${data['orderId'] ?? '—'}\n${l10n.adminSeller}: ${data['sellerId'] ?? '—'}\n${l10n.adminBuyer}: ${data['buyerId'] ?? '—'}'),
                                    if (data['latestReviewNote'] is String) ...[
                                      const SizedBox(height: 10),
                                      Text(l10n.latestReviewNote, style: Theme.of(context).textTheme.titleSmall),
                                      Text(data['latestReviewNote'] as String),
                                    ],
                                    const Divider(height: 24),
                                    Text(l10n.reviewHistory, style: Theme.of(context).textTheme.titleSmall),
                                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                                      stream: doc.reference.collection('events')
                                          .orderBy('createdAt').snapshots(),
                                      builder: (context, events) {
                                        if (events.hasError) return Text(l10n.couldNotLoadHistory);
                                        if (!events.hasData) return const LinearProgressIndicator();
                                        if (events.data!.docs.isEmpty) return Text(l10n.noReviewHistory);
                                        return Column(
                                          children: events.data!.docs.map((event) {
                                            final item = event.data();
                                            final timestamp = item['createdAt'] as Timestamp?;
                                            final when = timestamp == null ? '' : MaterialLocalizations.of(context).formatMediumDate(timestamp.toDate());
                                            return ListTile(
                                              dense: true,
                                              contentPadding: EdgeInsets.zero,
                                              leading: const Icon(Icons.history),
                                              title: Text(_label(item['action'] as String? ?? 'review')),
                                              subtitle: Text('${item['note'] ?? ''}\n${item['actorId'] ?? ''} • $when'),
                                            );
                                          }).toList(),
                                        );
                                      },
                                    ),
                                    if (status == 'open' || status == 'under_review') ...[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          if (status == 'open')
                                            OutlinedButton(
                                              onPressed: _updatingIssueId == doc.id ? null : () => _reviewIssue(doc.id, 'under_review'),
                                              child: Text(l10n.startReview),
                                            ),
                                          FilledButton(
                                            onPressed: _updatingIssueId == doc.id ? null : () => _reviewIssue(doc.id, 'resolved'),
                                            child: _updatingIssueId == doc.id
                                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                                : Text(l10n.resolveIssue),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        l10n.issueAdminBoundary,
                                        style: TextStyle(fontSize: 12, color: Colors.black54),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
