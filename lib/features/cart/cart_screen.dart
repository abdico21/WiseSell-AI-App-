import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});
  CollectionReference<Map<String, dynamic>> get _items => FirebaseFirestore.instance
      .collection('carts').doc(FirebaseAuth.instance.currentUser!.uid).collection('items');

  Future<void> _change(String id, int quantity) async {
    final ref = _items.doc(id);
    if (quantity <= 0) {
      await ref.delete();
    } else {
      await ref.update({'quantity': quantity, 'updatedAt': FieldValue.serverTimestamp()});
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Shopping cart')),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _items.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Your cart could not be loaded.'));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final items = snapshot.data!.docs;
        if (items.isEmpty) return const Center(child: Text('Your cart is empty. Browse the marketplace to add products.'));
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final item in items)
              _CartLine(productId: item.id,
                quantity: (item.data()['quantity'] as num?)?.toInt() ?? 1,
                onChanged: (value) => _change(item.id, value)),
            const SizedBox(height: 12),
            const Card(child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Order totals and checkout will be calculated by a trusted backend. Prices shown here are informational and may change.'),
            )),
          ],
        );
      },
    ),
  );
}

class _CartLine extends StatelessWidget {
  const _CartLine({required this.productId, required this.quantity, required this.onChanged});
  final String productId;
  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    future: FirebaseFirestore.instance.collection('products').doc(productId).get(),
    builder: (context, snapshot) {
      final data = snapshot.data?.data();
      final unavailable = data == null || data['status'] != 'active';
      final name = unavailable ? 'Product unavailable' : (data['name'] as String? ?? 'Product');
      final price = unavailable ? '' : '${data['currency'] ?? 'USD'} ${(data['price'] as num?)?.toStringAsFixed(2) ?? '0.00'} each';
      return Card(child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          const CircleAvatar(child: Icon(Icons.shopping_bag_outlined)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (!unavailable) Text(price),
            if (unavailable) const Text('Remove this item to continue.', style: TextStyle(color: Colors.red)),
            Row(children: [
              IconButton(tooltip: 'Decrease quantity', onPressed: () => onChanged(quantity - 1), icon: const Icon(Icons.remove_circle_outline)),
              Text('$quantity'),
              IconButton(tooltip: 'Increase quantity', onPressed: quantity >= 99 ? null : () => onChanged(quantity + 1), icon: const Icon(Icons.add_circle_outline)),
              const Spacer(),
              TextButton(onPressed: () => onChanged(0), child: const Text('Remove')),
            ]),
          ])),
        ]),
      ));
    },
  );
}
