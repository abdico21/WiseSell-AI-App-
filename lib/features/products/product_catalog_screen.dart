import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import 'package:image_picker/image_picker.dart';

class ProductCatalogScreen extends StatelessWidget {
  const ProductCatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return Scaffold(body: Center(child: Text(l10n.signInToManageProducts)));
    final products = FirebaseFirestore.instance.collection('products')
      .where('sellerId', isEqualTo: user.uid).orderBy('createdAt', descending: true).snapshots();

    return Scaffold(
      appBar: AppBar(title: Text(l10n.myProducts)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editProduct(context, user.uid),
        icon: const Icon(Icons.add), label: Text(l10n.addProduct)),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: products,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text(l10n.couldNotLoadProducts));
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) return Center(child: Text(l10n.catalogEmpty));
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final doc = docs[index];
              final data = doc.data();
              final urls = (data['imageUrls'] as List<dynamic>? ?? []).whereType<String>().toList();
              final status = data['status'] as String? ?? 'draft';
              final price = (data['price'] as num?)?.toStringAsFixed(2) ?? '0.00';
              final currency = data['currency'] as String? ?? 'USD';
              final tracked = data['trackInventory'] == true;
              final stock = (data['stockQuantity'] as num?)?.toInt();
              return Card(child: ListTile(
                leading: urls.isEmpty ? const CircleAvatar(child: Icon(Icons.inventory_2_outlined))
                  : CircleAvatar(backgroundImage: NetworkImage(urls.first)),
                title: Text(data['name'] as String? ?? l10n.untitledProduct),
                subtitle: Text('$currency $price • $status • ${tracked ? l10n.stockLabel(stock ?? 0) : l10n.stockNotTracked} • ${l10n.imageCount(urls.length)}'),
                trailing: PopupMenuButton<String>(
                  onSelected: (action) async {
                    if (action == 'edit') {
                      await _editProduct(context, user.uid, productId: doc.id, initial: data);
                    } else if (action == 'toggle') {
                      try {
                        await doc.reference.update({'status': status == 'active' ? 'draft' : 'active', 'updatedAt': FieldValue.serverTimestamp()});
                      } on FirebaseException catch (e) {
                        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? l10n.updateFailed)));
                      }
                    } else if (action == 'delete') {
                      final confirmed = await showDialog<bool>(context: context, builder: (d) => AlertDialog(
                        title: Text(l10n.deleteProductTitle),
                        content: Text(l10n.deleteProductMessage),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(l10n.cancel)),
                          FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(l10n.delete)),
                        ],
                      ));
                      if (confirmed == true) {
                        try {
                          final failedImageUrls = <String>[];
                          for (final url in urls) {
                            try {
                              await FirebaseStorage.instance.refFromURL(url).delete();
                            } on FirebaseException {
                              failedImageUrls.add(url);
                            }
                          }
                          if (failedImageUrls.isNotEmpty) {
                            await doc.reference.update({
                              'imageUrls': failedImageUrls,
                              'updatedAt': FieldValue.serverTimestamp(),
                            });
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.someImagesFailed)),
                              );
                            }
                          } else {
                            await doc.reference.delete();
                          }
                        } on FirebaseException catch (e) {
                          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? 'Delete failed.')));
                        }
                      }
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'edit', child: Text(l10n.edit)),
                    PopupMenuItem(value: 'toggle', child: Text(status == 'active' ? l10n.unpublish : l10n.publish)),
                    PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
                  ],
                ),
              ));
            },
          );
        },
      ),
    );
  }
}

Future<void> _editProduct(BuildContext context, String sellerId, {String? productId, Map<String, dynamic>? initial}) async {
  final l10n = AppLocalizations.of(context);
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController(text: initial?['name'] as String? ?? '');
  final description = TextEditingController(text: initial?['description'] as String? ?? '');
  final price = TextEditingController(text: initial?['price']?.toString() ?? '');
  final currency = TextEditingController(text: initial?['currency'] as String? ?? 'USD');
  final stock = TextEditingController(text: (initial?['stockQuantity'] ?? 0).toString());
  var trackInventory = initial?['trackInventory'] as bool? ?? false;
  final urls = (initial?['imageUrls'] as List<dynamic>? ?? []).whereType<String>().toList();
  final picked = <XFile>[];
  final picker = ImagePicker();
  var busy = false;
  var error = '';

  await showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(
    builder: (context, setState) => AlertDialog(
      title: Text(productId == null ? l10n.addProduct : l10n.edit),
      content: SizedBox(width: 440, child: SingleChildScrollView(child: Form(
        key: formKey,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextFormField(controller: name, maxLength: 120, decoration: InputDecoration(labelText: l10n.productName),
            validator: (v) => v == null || v.trim().isEmpty ? l10n.enterProductName : null),
          TextFormField(controller: description, maxLength: 3000, maxLines: 3, decoration: InputDecoration(labelText: l10n.description)),
          Row(children: [
            Expanded(flex: 2, child: TextFormField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: l10n.price), validator: (v) {
                final n = double.tryParse(v ?? '');
                return n == null || n < 0 ? l10n.validPrice : null;
              })),
            const SizedBox(width: 8),
            Expanded(child: TextFormField(controller: currency, maxLength: 3, textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: l10n.currency),
              validator: (v) => v == null || v.trim().length != 3 ? l10n.currencyLetters : null)),
          ]),
          StatefulBuilder(builder: (context, updateInventoryState) => Column(
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.trackInventory),
                subtitle: Text(l10n.inventoryHelp),
                value: trackInventory,
                onChanged: busy ? null : (value) => updateInventoryState(() => trackInventory = value),
              ),
              if (trackInventory)
                TextFormField(
                  controller: stock,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l10n.availableStock),
                  validator: (value) {
                    if (!trackInventory) return null;
                    final quantity = int.tryParse(value ?? '');
                    return quantity == null || quantity < 0 || quantity > 1000000
                        ? l10n.validStock : null;
                  },
                ),
            ],
          )),
          Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(
            onPressed: busy || urls.length + picked.length >= 8 ? null : () async {
              final files = await picker.pickMultiImage(imageQuality: 85);
              if (files.isNotEmpty && context.mounted) setState(() {
                final remaining = 8 - urls.length - picked.length;
                picked.addAll(files.take(remaining));
              });
            },
            icon: const Icon(Icons.add_photo_alternate_outlined), label: Text(l10n.addImages))),
          Wrap(spacing: 8, children: [
            ...urls.asMap().entries.map((e) => Stack(children: [
              ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(e.value, width: 58, height: 58, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox(width: 58, height: 58, child: Icon(Icons.broken_image)))),
              Positioned(right: 0, child: InkWell(onTap: busy ? null : () => setState(() => urls.removeAt(e.key)), child: const Icon(Icons.cancel, color: Colors.red))),
            ])),
            ...picked.asMap().entries.map((e) => Stack(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: FutureBuilder<Uint8List>(
                  future: e.value.readAsBytes(),
                  builder: (context, snapshot) => snapshot.hasData
                      ? Image.memory(snapshot.data!, width: 58, height: 58, fit: BoxFit.cover)
                      : const SizedBox(width: 58, height: 58, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                ),
              ),
              Positioned(right: 0, child: InkWell(onTap: busy ? null : () => setState(() => picked.removeAt(e.key)), child: const Icon(Icons.cancel, color: Colors.red))),
            ])),
          ]),
          if (error.isNotEmpty) Text(error, style: const TextStyle(color: Colors.red)),
        ]),
      ))),
      actions: [
        TextButton(onPressed: busy ? null : () => Navigator.pop(dialogContext), child: Text(l10n.cancel)),
        FilledButton(onPressed: busy ? null : () async {
          if (!formKey.currentState!.validate()) return;
          setState(() { busy = true; error = ''; });
          final id = productId ?? FirebaseFirestore.instance.collection('products').doc().id;
          final uploaded = <String>[];
          try {
            final productRef = FirebaseFirestore.instance.collection('products').doc(id);
            if (productId == null) {
              await productRef.set({
                'sellerId': sellerId, 'name': name.text.trim(), 'description': description.text.trim(),
                'price': double.parse(price.text.trim()), 'currency': currency.text.trim().toUpperCase(),
                'imageUrls': <String>[], 'status': 'draft',
                'trackInventory': trackInventory, 'stockQuantity': trackInventory ? int.parse(stock.text.trim()) : 0,
                'createdAt': FieldValue.serverTimestamp(), 'updatedAt': FieldValue.serverTimestamp(),
              });
            }
            for (var i = 0; i < picked.length; i++) {
              final extension = picked[i].name.split('.').last.toLowerCase();
              final mimeType = extension == 'png' ? 'image/png'
                  : extension == 'webp' ? 'image/webp' : 'image/jpeg';
              final safeExtension = extension == 'png' ? 'png'
                  : extension == 'webp' ? 'webp' : 'jpg';
              final ref = FirebaseStorage.instance.ref('product-images/$sellerId/$id/${DateTime.now().microsecondsSinceEpoch}_$i.$safeExtension');
              final task = await ref.putData(await picked[i].readAsBytes(), SettableMetadata(contentType: mimeType));
              uploaded.add(await task.ref.getDownloadURL());
            }
            await productRef.update({
              'sellerId': sellerId, 'name': name.text.trim(), 'description': description.text.trim(),
              'price': double.parse(price.text.trim()), 'currency': currency.text.trim().toUpperCase(),
              'imageUrls': [...urls, ...uploaded], 'trackInventory': trackInventory,
              'stockQuantity': trackInventory ? int.parse(stock.text.trim()) : 0,
              'updatedAt': FieldValue.serverTimestamp(),
            });
            final removedUrls = (initial?['imageUrls'] as List<dynamic>? ?? [])
                .whereType<String>().where((url) => !urls.contains(url)).toList();
            for (final url in removedUrls) {
              try {
                await FirebaseStorage.instance.refFromURL(url).delete();
              } on FirebaseException {
                // Product save succeeded; failed image cleanup can be retried later.
              }
            }
            if (dialogContext.mounted) Navigator.pop(dialogContext);
          } on FirebaseException catch (e) {
            for (final url in uploaded) {
              try { await FirebaseStorage.instance.refFromURL(url).delete(); } on FirebaseException { }
            }
            if (productId == null) {
              try { await FirebaseFirestore.instance.collection('products').doc(id).delete(); } on FirebaseException { }
            }
            setState(() { busy = false; error = e.message ?? l10n.firebaseFailed; });
          } catch (_) {
            for (final url in uploaded) {
              try { await FirebaseStorage.instance.refFromURL(url).delete(); } on FirebaseException { }
            }
            if (productId == null) {
              try { await FirebaseFirestore.instance.collection('products').doc(id).delete(); } on FirebaseException { }
            }
            setState(() { busy = false; error = l10n.saveProductFailed; });
          }
        }, child: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(productId == null ? 'Save draft' : 'Save changes')),
      ],
    ),
  ));
  name.dispose(); description.dispose(); price.dispose(); currency.dispose(); stock.dispose();
}
