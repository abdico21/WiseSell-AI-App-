import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';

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
    final noteController = TextEditingController();
    final isResolution = nextStatus == 'resolved';
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(isResolution ? 'Resolve order issue' : 'Move issue under review'),
          content: TextField(
            controller: noteController,
            minLines: 3,
            maxLines: 6,
            maxLength: 1000,
            onChanged: (_) => setDialogState(() {}),
            decoration: const InputDecoration(
              labelText: 'Review note (10–1000 characters)',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: noteController.text.trim().length < 10
                  ? null
                  : () => Navigator.pop(dialogContext, noteController.text.trim()),
              child: Text(isResolution ? 'Resolve' : 'Start review'),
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
          SnackBar(content: Text(isResolution ? 'Issue resolved.' : 'Issue moved under review.')),
        );
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? 'Could not update this issue.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not update this issue.')),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingIssueId = null);
    }
  }

  String _label(String value) => value.replaceAll('_', ' ').toUpperCase();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _adminAccess,
      builder: (context, access) {
        if (access.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (access.data != true) {
          return Scaffold(
            appBar: AppBar(title: const Text('Administrator review')),
            body: const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Administrator access is required. Sign in with an account provisioned with the admin claim.'),
              ),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Order issue review')),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'active', label: Text('Open & in review')),
                    ButtonSegment(value: 'all', label: Text('All issues')),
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
                      return const Center(child: Text('Could not load issues. Check administrator access and Firestore rules.'));
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = snapshot.data!.docs.where((doc) {
                      final status = doc.data()['status'];
                      return _filter == 'all' || status == 'open' || status == 'under_review';
                    }).toList();
                    if (docs.isEmpty) {
                      return const Center(child: Text('No order issues in this view.'));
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
                            ? 'Date pending'
                            : MaterialLocalizations.of(context).formatMediumDate(createdAt.toDate());
                        return Card(
                          child: ExpansionTile(
                            leading: CircleAvatar(
                              child: Icon(status == 'resolved' ? Icons.check_circle_outline : Icons.flag_outlined),
                            ),
                            title: Text(_label(data['category'] as String? ?? 'other')),
                            subtitle: Text('${_label(status)} • $date'),
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(data['message'] as String? ?? 'No description'),
                                    const SizedBox(height: 10),
                                    SelectableText('Issue: ${doc.id}\nOrder: ${data['orderId'] ?? '—'}\nSeller: ${data['sellerId'] ?? '—'}\nBuyer: ${data['buyerId'] ?? '—'}'),
                                    if (data['latestReviewNote'] is String) ...[
                                      const SizedBox(height: 10),
                                      Text('Latest review note', style: Theme.of(context).textTheme.titleSmall),
                                      Text(data['latestReviewNote'] as String),
                                    ],
                                    const Divider(height: 24),
                                    Text('Review history', style: Theme.of(context).textTheme.titleSmall),
                                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                                      stream: doc.reference.collection('events')
                                          .orderBy('createdAt').snapshots(),
                                      builder: (context, events) {
                                        if (events.hasError) return const Text('Could not load review history.');
                                        if (!events.hasData) return const LinearProgressIndicator();
                                        if (events.data!.docs.isEmpty) return const Text('No administrator actions recorded yet.');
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
                                              child: const Text('Start review'),
                                            ),
                                          FilledButton(
                                            onPressed: _updatingIssueId == doc.id ? null : () => _reviewIssue(doc.id, 'resolved'),
                                            child: _updatingIssueId == doc.id
                                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                                : const Text('Resolve issue'),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        'This records an administrative decision only. It does not refund, cancel, or change inventory.',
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
