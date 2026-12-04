import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../l10n/app_localizations.dart';

class OrderHistoryScreen extends StatefulWidget {
  const OrderHistoryScreen({super.key});
  @override
  State<OrderHistoryScreen> createState() => _OrderHistoryScreenState();
}

class _OrderHistoryScreenState extends State<OrderHistoryScreen> {
  bool _selling = false;
  String? _payingOrderId;
  String? _updatingOrderId;
  String? _reportingOrderId;
  final Map<String, String> _paymentKeys = {}; 

  Future<void> _payForOrder(String orderId) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Online payment is unavailable in the free Firebase Spark configuration.')),
    );
    return;
    // Paid payment-session backend intentionally disabled in Spark mode.
    // ignore: dead_code
    final l10n = AppLocalizations.of(context);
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
        throw StateError(l10n.paymentInvalidLink);
      }
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.chapaOpenFailed)),
        );
      }
    } on FirebaseFunctionsException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? l10n.paymentStartFailed)),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.paymentStartError(e.toString()))),
      );
    } finally {
      if (mounted) setState(() => _payingOrderId = null);
    }
  }

  String _shortId(Object? value) {
    final text = value?.toString() ?? '';
    return text.length <= 8 ? text : text.substring(0, 8);
  }

  Future<Map<String, String>?> _askShipmentDetails() async {
    final l10n = AppLocalizations.of(context);
    final carrier = TextEditingController();
    final tracking = TextEditingController();
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.shipmentDetailsTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.shipmentDetailsOptional),
            const SizedBox(height: 12),
            TextField(
              controller: carrier,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: l10n.shipmentCarrier),
            ),
            TextField(
              controller: tracking,
              maxLength: 100,
              decoration: InputDecoration(labelText: l10n.trackingNumber),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(l10n.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, {
              if (carrier.text.trim().isNotEmpty) 'carrier': carrier.text.trim(),
              if (tracking.text.trim().isNotEmpty) 'trackingNumber': tracking.text.trim(),
            }),
            child: Text(l10n.continueLabel),
          ),
        ],
      ),
    );
    carrier.dispose();
    tracking.dispose();
    return result;
  }

  Future<void> _reportOrderIssue(String orderId) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Order issue submission requires the backend, which is disabled in free mode.')),
    );
    return;
    // ignore: dead_code
    final l10n = AppLocalizations.of(context);
    final description = TextEditingController();
    var category = 'delivery_delay';
    final report = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.reportOrderIssue),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: InputDecoration(labelText: l10n.issueType),
                  items: [
                    DropdownMenuItem(value: 'delivery_delay', child: Text(l10n.deliveryDelay)),
                    DropdownMenuItem(value: 'damaged_item', child: Text(l10n.damagedItem)),
                    DropdownMenuItem(value: 'missing_item', child: Text(l10n.missingItem)),
                    DropdownMenuItem(value: 'wrong_item', child: Text(l10n.wrongItem)),
                    DropdownMenuItem(value: 'buyer_unavailable', child: Text(l10n.buyerUnavailable)),
                    DropdownMenuItem(value: 'address_problem', child: Text(l10n.addressProblem)),
                    DropdownMenuItem(value: 'other', child: Text(l10n.otherIssue)),
                  ],
                  onChanged: (value) {
                    if (value != null) setDialogState(() => category = value);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: description,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 1000,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: InputDecoration(
                    labelText: l10n.describeIssue,
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: description.text.trim().length < 10
                  ? null
                  : () => Navigator.pop(dialogContext, {
                      'category': category,
                      'message': description.text.trim(),
                    }),
              child: Text(l10n.submitReport),
            ),
          ],
        ),
      ),
    );
    description.dispose();
    if (report == null || !mounted) return;

    setState(() => _reportingOrderId = orderId);
    try {
      final random = Random.secure();
      final key = '${DateTime.now().microsecondsSinceEpoch}_${random.nextInt(1 << 32)}';
      await FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('reportSellerOrderIssue')
          .call({
            'orderId': orderId,
            'category': report['category'],
            'message': report['message'],
            'idempotencyKey': key,
          });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.issueReportSubmitted)),
        );
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? l10n.issueReportFailed)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.issueReportFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _reportingOrderId = null);
    }
  }

  Future<void> _advanceOrder(String orderId, String status) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Seller order updates require the backend, which is disabled in free mode.')),
    );
    return;
    // ignore: dead_code
    final l10n = AppLocalizations.of(context);
    Map<String, String> shipment = {};
    if (status == 'shipped') {
      final details = await _askShipmentDetails();
      if (details == null || !mounted) return;
      shipment = details;
    }
    setState(() => _updatingOrderId = orderId);
    try {
      await FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('updateSellerOrderStatus')
          .call({'orderId': orderId, 'status': status, ...shipment});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(status == 'shipped' ? l10n.markShipped : l10n.markDelivered)),
        );
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.message ?? l10n.fulfillmentUpdateFailed)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.fulfillmentUpdateFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _updatingOrderId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final query = FirebaseFirestore.instance.collection('orders')
        .where(_selling ? 'sellerId' : 'buyerId', isEqualTo: uid)
        .orderBy('createdAt', descending: true);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.orders)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: SegmentedButton<bool>(
            segments: [
              ButtonSegment(value: false, label: Text(l10n.purchases), icon: const Icon(Icons.shopping_bag_outlined)),
              ButtonSegment(value: true, label: Text(l10n.sales), icon: const Icon(Icons.storefront_outlined)),
            ],
            selected: {_selling},
            onSelectionChanged: (values) => setState(() => _selling = values.first),
          ),
        ),
        Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: query.snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return Center(child: Text(l10n.ordersLoadFailed));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snapshot.data!.docs;
            if (docs.isEmpty) return Center(child: Text(_selling ? l10n.noSales : l10n.noPurchases));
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
                final date = createdAt == null ? l10n.datePending : MaterialLocalizations.of(context).formatMediumDate(createdAt.toDate());
                final total = (data['total'] as num?)?.toStringAsFixed(2) ?? '0.00';
                final currency = data['currency'] as String? ?? '';
                return Card(child: ExpansionTile(
                  leading: CircleAvatar(child: Icon(_selling ? Icons.storefront : Icons.receipt_long)),
                  title: Text(l10n.orderNumber(_shortId(doc.id))),
                  subtitle: Text('${status.toUpperCase()} • $date'),
                  trailing: Text('$currency $total', textAlign: TextAlign.end),
                  children: [
                    for (final raw in items)
                      if (raw is Map)
                        ListTile(
                          dense: true,
                          title: Text(raw['name']?.toString() ?? l10n.product),
                          subtitle: Text(l10n.quantityLabel((raw['quantity'] as num?)?.toInt() ?? 0)),
                          trailing: Text('$currency ${(raw['lineTotal'] as num?)?.toStringAsFixed(2) ?? '0.00'}'),
                        ),
                    if (_selling && data['paymentStatus'] == 'paid' &&
                        (data['status'] == 'processing' || data['status'] == 'shipped'))
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _updatingOrderId == doc.id ? null : () => _advanceOrder(
                              doc.id, data['status'] == 'processing' ? 'shipped' : 'delivered',
                            ),
                            icon: _updatingOrderId == doc.id
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.local_shipping_outlined),
                            label: Text(_updatingOrderId == doc.id
                                ? l10n.updatingOrder
                                : data['status'] == 'processing' ? l10n.markShipped : l10n.markDelivered),
                          ),
                        ),
                      ),
                    if (_selling && data['paymentStatus'] == 'paid' &&
                        ['processing', 'shipped', 'delivered'].contains(data['status']))
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: _reportingOrderId == doc.id
                                ? null
                                : () => _reportOrderIssue(doc.id),
                            icon: _reportingOrderId == doc.id
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.flag_outlined),
                            label: Text(_reportingOrderId == doc.id
                                ? l10n.submittingReport
                                : l10n.reportOrderIssue),
                          ),
                        ),
                      ),
                    if (!_selling && (data['status'] == 'shipped' || data['status'] == 'delivered') &&
                        (data['shipmentCarrier'] is String || data['trackingNumber'] is String))
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (data['shipmentCarrier'] is String)
                              Text('${l10n.shipmentCarrier}: ${data['shipmentCarrier']}'),
                            if (data['trackingNumber'] is String)
                              SelectableText('${l10n.trackingNumber}: ${data['trackingNumber']}'),
                          ],
                        ),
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
                            label: Text(_payingOrderId == doc.id ? l10n.openingCheckout : l10n.payWithChapa),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_selling
                          ? l10n.buyerLabel(_shortId(data['buyerId']))
                          : l10n.sellerLabel(_shortId(data['sellerId'])),
                          style: const TextStyle(color: Colors.black54)),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Text(l10n.paymentConfirmation,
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
