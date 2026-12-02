import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});
  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  bool _selling = false;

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
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_selling
                          ? 'Buyer: ${_shortId(data['buyerId'])}'
                          : 'Seller: ${_shortId(data['sellerId'])}',
                          style: const TextStyle(color: Colors.black54)),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Text('Payment and fulfillment updates will appear here when those workflows are connected.',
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
