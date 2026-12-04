
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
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
    if (items.isEmpty || !mounted) return;
    setState(() {
      _checkoutError = 'Checkout is unavailable in the free Firebase Spark configuration. No order was created.';
      _checkingOut = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
    appBar: AppBar(
      title: Text(l10n.shoppingCart),
      actions: [IconButton(
        tooltip: l10n.orderHistory,
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrderHistoryScreen())),
        icon: const Icon(Icons.receipt_long_outlined),
      )],
    ),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _items.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text(l10n.cartLoadFailed));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final items = snapshot.data!.docs;
        if (items.isEmpty) return Center(child: Text(l10n.cartEmpty));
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
            Card(child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(l10n.cartPriceNotice),
            )),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: null,
              icon: _checkingOut
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.lock_outline),
              label: const Text('Checkout unavailable in free mode'),
            ),
          ],
        );
      },
    ),
  );
  }
}

class _CartLine extends StatelessWidget {
  const _CartLine({required this.productId, required this.quantity, required this.onChanged});
  final String productId;
  final int quantity;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    future: FirebaseFirestore.instance.collection('products').doc(productId).get(),
    builder: (context, snapshot) {
      final data = snapshot.data?.data();
      final unavailable = data == null || data['status'] != 'active';
      final name = unavailable ? l10n.productUnavailableCart : (data['name'] as String? ?? l10n.product);
      final price = unavailable ? '' : '${data['currency'] ?? 'USD'} ${(data['price'] as num?)?.toStringAsFixed(2) ?? '0.00'} each';
      return Card(child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          const CircleAvatar(child: Icon(Icons.shopping_bag_outlined)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (!unavailable) Text(price),
            if (unavailable) Text(l10n.removeItemNotice, style: TextStyle(color: Colors.red)),
            Row(children: [
              IconButton(tooltip: l10n.decreaseQuantity, onPressed: () => onChanged(quantity - 1), icon: const Icon(Icons.remove_circle_outline)),
              Text('$quantity'),
              IconButton(tooltip: l10n.increaseQuantity, onPressed: quantity >= 99 ? null : () => onChanged(quantity + 1), icon: const Icon(Icons.add_circle_outline)),
              const Spacer(),
              TextButton(onPressed: () => onChanged(0), child: Text(l10n.remove)),
            ]),
          ])),
        ]),
      ));
    },
  );
  }
}
