import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({super.key});
  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  final _search = TextEditingController();
  @override
  void dispose() { _search.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance.collection('products').where('status', isEqualTo: 'active').snapshots();
    return Scaffold(
      appBar: AppBar(title: const Text('Marketplace')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 8), child: TextField(
          controller: _search, onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: 'Search products', prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.text.isEmpty ? null : IconButton(onPressed: () { _search.clear(); setState(() {}); }, icon: const Icon(Icons.close))),
        )),
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Center(child: Text('Marketplace could not load. Check Firestore configuration.'));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final term = _search.text.trim().toLowerCase();
            final products = (snapshot.data?.docs ?? []).where((doc) {
              final d = doc.data();
              return term.isEmpty || (d['name'] as String? ?? '').toLowerCase().contains(term) ||
                (d['description'] as String? ?? '').toLowerCase().contains(term);
            }).toList()..sort((a, b) {
              final at = a.data()['createdAt'] as Timestamp?;
              final bt = b.data()['createdAt'] as Timestamp?;
              return (bt?.millisecondsSinceEpoch ?? 0).compareTo(at?.millisecondsSinceEpoch ?? 0);
            });
            if (products.isEmpty) return Center(child: Text(term.isEmpty ? 'No products available yet' : 'No matching products'));
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), itemCount: products.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final doc = products[index]; final d = doc.data();
                final price = (d['price'] as num?)?.toStringAsFixed(2) ?? '0.00';
                final currency = d['currency'] as String? ?? 'USD';
                final trackInventory = d['trackInventory'] == true;
                final stockQuantity = (d['stockQuantity'] as num?)?.toInt();
                return Card(child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: const CircleAvatar(child: Icon(Icons.shopping_bag_outlined)),
                  title: Text(d['name'] as String? ?? 'Product', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text((d['description'] as String? ?? '').trim().isEmpty ? 'Seller-listed product' : d['description'] as String),
                  trailing: Text('$currency\n$price', textAlign: TextAlign.end),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => MarketplaceProductDetail(
                    productId: doc.id, name: d['name'] as String? ?? 'Product',
                    description: d['description'] as String? ?? '', price: price, currency: currency,
                    trackInventory: trackInventory, stockQuantity: stockQuantity))),
                ));
              },
            );
          },
        )),
      ]),
    );
  }
}

class MarketplaceProductDetail extends StatefulWidget {
  const MarketplaceProductDetail({super.key, required this.productId, required this.name,
    required this.description, required this.price, required this.currency,
    required this.trackInventory, required this.stockQuantity});
  final String productId, name, description, price, currency;
  final bool trackInventory;
  final int? stockQuantity;
  @override
  State<MarketplaceProductDetail> createState() => _MarketplaceProductDetailState();
}

class _MarketplaceProductDetailState extends State<MarketplaceProductDetail> {
  bool _adding = false;
  Future<void> _addToCart() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    setState(() => _adding = true);
    try {
      final db = FirebaseFirestore.instance;
      final productRef = db.collection('products').doc(widget.productId);
      final cartRef = db.collection('carts').doc(user.uid).collection('items').doc(widget.productId);
      await db.runTransaction((tx) async {
        final product = await tx.get(productRef);
        if (!product.exists || product.data()?['status'] != 'active') throw StateError('This product is no longer available.');
        final existing = await tx.get(cartRef);
        final quantity = (existing.data()?['quantity'] as num?)?.toInt() ?? 0;
        if (quantity >= 99) throw StateError('Maximum quantity is 99.');
        if (product.data()?['trackInventory'] == true) {
          final available = (product.data()?['stockQuantity'] as num?)?.toInt() ?? 0;
          if (quantity >= available) throw StateError('Only $available units are currently available.');
        }
        tx.set(cartRef, {'productId': widget.productId, 'quantity': quantity + 1, 'updatedAt': FieldValue.serverTimestamp()});
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Added to your cart.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not add product: $error')));
    } finally { if (mounted) setState(() => _adding = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Product details')),
    body: ListView(padding: const EdgeInsets.all(20), children: [
      Container(height: 220, decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20)), child: const Icon(Icons.shopping_bag_outlined, size: 72)),
      const SizedBox(height: 20),
      Text(widget.name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Text('${widget.currency} ${widget.price}', style: Theme.of(context).textTheme.titleLarge),
      if (widget.trackInventory) ...[
        const SizedBox(height: 6),
        Text((widget.stockQuantity ?? 0) > 0 ? 'Available: ${widget.stockQuantity}' : 'Currently out of stock',
          style: TextStyle(color: (widget.stockQuantity ?? 0) > 0 ? Colors.green : Colors.red)),
      ],
      const SizedBox(height: 20),
      Text('Description', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 6),
      Text(widget.description.isEmpty ? 'No description provided.' : widget.description),
      const SizedBox(height: 24),
      FilledButton.icon(onPressed: _adding || (widget.trackInventory && (widget.stockQuantity ?? 0) <= 0) ? null : _addToCart,
        icon: _adding ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.add_shopping_cart),
        label: Text(_adding ? 'Adding…' : 'Add to cart')),
      const SizedBox(height: 12),
      const Text('Checkout and payment are not enabled. Prices will be revalidated by a trusted backend before an order is placed.',
        style: TextStyle(color: Colors.black54)),
    ]),
  );
}
