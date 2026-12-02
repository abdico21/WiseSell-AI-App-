import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({super.key});

  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance
        .collection('products')
        .where('status', isEqualTo: 'active')
        .snapshots();

    return Scaffold(
      appBar: AppBar(title: const Text('Marketplace')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search products',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _search.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close),
                      ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: stream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: Text('Marketplace could not load. Check Firestore configuration.'));
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final term = _search.text.trim().toLowerCase();
                final products = (snapshot.data?.docs ?? []).where((doc) {
                  final data = doc.data();
                  final name = (data['name'] as String? ?? '').toLowerCase();
                  final description = (data['description'] as String? ?? '').toLowerCase();
                  return term.isEmpty || name.contains(term) || description.contains(term);
                }).toList()
                  ..sort((a, b) {
                    final aTime = a.data()['createdAt'] as Timestamp?;
                    final bTime = b.data()['createdAt'] as Timestamp?;
                    return (bTime?.millisecondsSinceEpoch ?? 0)
                        .compareTo(aTime?.millisecondsSinceEpoch ?? 0);
                  });

                if (products.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.storefront_outlined, size: 56, color: Colors.black38),
                          const SizedBox(height: 12),
                          Text(term.isEmpty ? 'No products available yet' : 'No matching products',
                            style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 6),
                          const Text('Published seller products will appear here.', textAlign: TextAlign.center),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: products.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final doc = products[index];
                    final data = doc.data();
                    final price = (data['price'] as num?)?.toStringAsFixed(2) ?? '0.00';
                    final currency = data['currency'] as String? ?? 'USD';
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        leading: const CircleAvatar(radius: 25, child: Icon(Icons.shopping_bag_outlined)),
                        title: Text(data['name'] as String? ?? 'Product',
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text((data['description'] as String? ?? '').trim().isEmpty
                          ? 'Seller-listed product'
                          : data['description'] as String),
                        isThreeLine: true,
                        trailing: Text('$currency\n$price',
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => MarketplaceProductDetail(
                            name: data['name'] as String? ?? 'Product',
                            description: data['description'] as String? ?? '',
                            price: price,
                            currency: currency,
                          ),
                        )),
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
  }
}

class MarketplaceProductDetail extends StatelessWidget {
  const MarketplaceProductDetail({
    super.key,
    required this.name,
    required this.description,
    required this.price,
    required this.currency,
  });

  final String name;
  final String description;
  final String price;
  final String currency;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Product details')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            height: 220,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(Icons.shopping_bag_outlined, size: 72),
          ),
          const SizedBox(height: 20),
          Text(name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('$currency $price', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 20),
          Text('Description', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(description.isEmpty ? 'No description provided.' : description),
          const SizedBox(height: 24),
          const Text('Checkout and payment are not enabled yet.',
            style: TextStyle(color: Colors.black54)),
        ],
      ),
    );
  }
}
