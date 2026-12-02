import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../orders/order_history_screen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});
  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  bool _checkingOut = false;
  String? _checkoutError;

  CollectionReference<Map<String, dynamic>> get _items => FirebaseFirestore.instance
      .collection('carts')
      .doc(FirebaseAuth.instance.currentUser!.uid)
      .collection('items');

  Future<void> _change(String id, int quantity) async {
    final ref = _items.doc(id);
    if (quantity <= 0) {
      await ref.delete();
    } else {
      await ref.update({'quantity': quantity, 'updatedAt': FieldValue.serverTimestamp()});
    }
  }

  String _idempotencyKey() {
    final random = Random.secure();
    final suffix = List.generate(24, (_) => random.nextInt(16).toRadixString(16)).join();
    return '${DateTime.now().microsecondsSinceEpoch}_$suffix';
  }

  Future<void> _checkout(List<QueryDocumentSnapshot<Map<String, dynamic>>> items) async {
    if (_checkingOut || items.isEmpty) return;
    setState(() { _checkingOut = true; _checkoutError = null; });
    try {
      final callable = FirebaseFunctions.instance.httpsCallable('createCheckoutOrders');
      final result = await callable.call({
        'items': items.map((item) => {
          'productId': item.id,
          'quantity': (item.data()['quantity'] as num?)?.toInt() ?? 1,
        }).toList(),
        'idempotencyKey': _idempotencyKey(),
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      final ids = (data['orderIds'] as List<dynamic>? ?? []).cast<String>();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Orders created'),
          content: Text('Your checkout created ${ids.length} seller order(s). Payment has not been collected yet.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Continue')),
            FilledButton(onPressed: () {
              Navigator.pop(dialogContext);
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrderHistoryScreen()));
            }, child: const Text('View orders')),
          ],
        ),
      );
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _checkoutError = error.message ?? 'Checkout could not be completed.');
    } catch (_) {
      if (mounted) setState(() => _checkoutError = 'Checkout could not be completed. Please refresh your cart and try again.');
    } finally {
      if (mounted) setState(() => _checkingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Shopping cart'),
      actions: [IconButton(
        tooltip: 'Order history',
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrderHistoryScreen())),
        icon: const Icon(Icons.receipt_long_outlined),
      )],
    ),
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
            if (_checkoutError != null) ...[
              const SizedBox(height: 8),
              Text(_checkoutError!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 12),
            const Card(child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Final prices are revalidated by WiseSell before orders are created. This step creates unpaid orders; payment is not collected yet.'),
            )),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _checkingOut ? null : () => _checkout(items),
              icon: _checkingOut
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.lock_outline),
              label: Text(_checkingOut ? 'Creating orders…' : 'Continue to checkout'),
            ),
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
