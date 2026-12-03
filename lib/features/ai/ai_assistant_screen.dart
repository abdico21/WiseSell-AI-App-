import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  static const _tasks = <String, String>{
    'buyer_support': 'Buyer support',
    'seller_onboarding': 'Seller onboarding',
    'product_catalog': 'Product catalog',
    'social_campaign': 'Social campaign',
    'order_tracking': 'Order tracking',
    'business_insights': 'Business insights',
    'digital_marketing': 'Digital marketing',
    'social_media_marketing': 'Social media marketing',
    'content_marketing': 'Content marketing',
    'seo_optimization': 'SEO optimization',
    'video_marketing': 'Video marketing',
    'audio_marketing': 'Audio marketing',
  };

  final _message = TextEditingController();
  String _task = 'buyer_support';
  String _language = 'am';
  bool _busy = false;
  String? _answer;
  List<String> _handoffs = const [];
  String? _notice;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _ask() async {
    final text = _message.text.trim();
    if (text.isEmpty || text.length > 6000 || _busy) return;
    setState(() {
      _busy = true;
      _answer = null;
      _notice = null;
      _handoffs = const [];
    });
    try {
      final callable = FirebaseFunctions.instanceFor(region: 'us-central1')
          .httpsCallable('runWiseSellSupervisor');
      final result = await callable.call(<String, dynamic>{
        'task': _task,
        'language': _language,
        'message': text,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      if (!mounted) return;
      setState(() {
        _answer = data['answer'] as String? ?? '';
        _handoffs = (data['handoffSequence'] as List<dynamic>? ?? [])
            .map((item) => item.toString())
            .toList();
        _notice = data['capabilitiesNotice'] as String?;
      });
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        setState(() => _answer = '${error.message ?? error.code}');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _answer = AppLocalizations.of(context).genericError);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.aiAssistant)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Choose a specialist workflow',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _language,
                    decoration: const InputDecoration(labelText: 'Response language'),
                    items: const [
                      DropdownMenuItem(value: 'am', child: Text('አማርኛ')),
                      DropdownMenuItem(value: 'om', child: Text('Afaan Oromoo')),
                      DropdownMenuItem(value: 'ti', child: Text('ትግርኛ')),
                      DropdownMenuItem(value: 'so', child: Text('Soomaali')),
                      DropdownMenuItem(value: 'aa', child: Text('Qafar af')),
                    ],
                    onChanged: _busy ? null : (value) {
                      if (value != null) setState(() => _language = value);
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: _task,
                    isExpanded: true,
                    items: _tasks.entries.map((entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(entry.value),
                    )).toList(),
                    onChanged: _busy ? null : (value) {
                      if (value != null) setState(() => _task = value);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _message,
                    minLines: 4,
                    maxLines: 8,
                    maxLength: 6000,
                    decoration: const InputDecoration(
                      labelText: 'How can WiseSell help?',
                      alignLabelWithHint: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: _busy ? null : _ask,
                    icon: _busy
                        ? const SizedBox(
                            width: 18, height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.auto_awesome),
                    label: Text(_busy ? 'Working…' : 'Ask WiseSell AI'),
                  ),
                ],
              ),
            ),
          ),
          if (_answer != null) ...[
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('WiseSell response',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    SelectableText(_answer!),
                    if (_handoffs.isNotEmpty) ...[
                      const Divider(height: 24),
                      const Text('Specialist handoff sequence',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Text(_handoffs.join(' → ')),
                    ],
                    if (_notice != null) ...[
                      const SizedBox(height: 12),
                      Text(_notice!,
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
