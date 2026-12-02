import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});
  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  bool _selling = false;
  String? _payingOrderId;
  final Map<String, String> _paymentKeys = {}; 

  Future<void> _payForOrder(String orderId) async {
    setState(() => _payingOrderId = orderId);
    final random = Random.secure();
    final key = _paymentKeys.putIfAbsent(orderId, () =>
      '${DateTime.now().microsecondsSinceEpoch}_${random.nextInt(1 << 32)}');
    try {
      final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('createChapaPaymentSession');
      final result = await callable.call({'orderId': orderId, 'idempotencyKey': key});
      final url = result.data is Map ? (result.data as Map)['checkoutUrl'] : null;
      final uri = url is String ? Uri.tryParse(url) : null;
      if (uri == null || uri.scheme != 'https' || uri.host != 'checkout.chapa.global') {
        throw StateError('The payment provider returned an invalid checkout link.');
      }
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Chapa checkout. Please try again.')),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Could not start payment.')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start payment: $e')),
      );
    } finally {
      if (mounted) setState(() => _payingOrderId = null);
    }
  }

  String _shortId(Object? value) {
    final text = value?.toString() ?? '';
    return text.length <= 8 ? text : text.substring(0, 8);
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final query = FirebaseFirestore.instance.collection('orders')
        .where(_selling ? 'sellerId' : 'buyerId', isEqualTo: uid)
        .orderBy('createdAt', descending: true);
    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Purchases'), icon: Icon(Icons.shopping_bag_outlined)),
              ButtonSegment(value: true, label: Text('Sales'), icon: Icon(Icons.storefront_outlined)),
            ],
            selected: {_selling},
            onSelectionChanged: (values) => setState(() => _selling = values.first),
          ),
        ),
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: query.snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Center(child: Text('Orders could not be loaded. Check Firestore indexes and rules.'));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snapshot.data!.docs;
            if (docs.isEmpty) return Center(child: Text(_selling ? 'No sales yet.' : 'No purchases yet.'));
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              itemCount: docs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final doc = docs[index];
                final data = doc.data();
                final items = (data['items'] as List<dynamic>? ?? []);
                final status = (data['status'] as String? ?? 'processing').replaceAll('_', ' ');
                final createdAt = data['createdAt'] as Timestamp?;
                final date = createdAt == null ? 'Date pending' : MaterialLocalizations.of(context).formatMediumDate(createdAt.toDate());
                final total = (data['total'] as num?)?.toStringAsFixed(2) ?? '0.00';
                final currency = data['currency'] as String? ?? '';
                return Card(child: ExpansionTile(
                  leading: CircleAvatar(child: Icon(_selling ? Icons.storefront : Icons.receipt_long)),
                  title: Text('Order ${_shortId(doc.id)}'),
                  subtitle: Text('${status.toUpperCase()} • $date'),
                  trailing: Text('$currency $total', textAlign: TextAlign.end),
                  children: [
                    for (final raw in items)
                      if (raw is Map)
                        ListTile(
                          dense: true,
                          title: Text(raw['name']?.toString() ?? 'Product'),
                          subtitle: Text('Qty: ${raw['quantity'] ?? 0}'),
                          trailing: Text('$currency ${(raw['lineTotal'] as num?)?.toStringAsFixed(2) ?? '0.00'}'),
                        ),
                    if (!_selling && data['status'] == 'pending_payment' && data['paymentStatus'] == 'unpaid')
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _payingOrderId == doc.id ? null : () => _payForOrder(doc.id),
                            icon: _payingOrderId == doc.id
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.payment),
                            label: Text(_payingOrderId == doc.id ? 'Opening secure checkout…' : 'Pay with Chapa'),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_selling
                          ? 'Buyer: ${_shortId(data['buyerId'])}'
                          : 'Seller: ${_shortId(data['sellerId'])}',
                          style: const TextStyle(color: Colors.black54)),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Text('Payment confirmation is processed securely by WiseSell after Chapa verifies the transaction.',
                        style: TextStyle(color: Colors.black54)),
                    ),
                  ],
                ));
              },
            );
          },
        )),
      ]),
    );
  }
}
