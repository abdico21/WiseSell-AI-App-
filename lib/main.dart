import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'firebase_options.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'l10n/app_localizations.dart';
import 'features/products/product_catalog_screen.dart';
import 'features/marketplace/marketplace_screen.dart';
import 'features/cart/cart_screen.dart';
import 'features/orders/order_history_screen.dart';
import 'features/sellers/seller_application_screen.dart';
import 'features/ai/ai_assistant_screen.dart';
import 'features/admin/admin_order_issues_screen.dart';
import 'features/admin/admin_seller_applications_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: kIsWeb ? DefaultFirebaseOptions.web : null,
  );
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    await FirebaseAppCheck.instance.activate(
      androidProvider: AndroidProvider.playIntegrity,
    );
  }
  final preferences = await SharedPreferences.getInstance();
  final languageCode = preferences.getString('languageCode');
  runApp(WiseSellApp(initialLocale: _localeFor(languageCode)));
}

Locale _localeFor(String? code) {
  const supported = ['en', 'am', 'om', 'ti', 'so', 'aa'];
  return Locale(supported.contains(code) ? code! : 'en');
}

class WiseSellApp extends StatefulWidget {
  const WiseSellApp({super.key, this.initialLocale = const Locale('en')});
  final Locale initialLocale;

  @override
  State<WiseSellApp> createState() => _WiseSellAppState();
}

class _WiseSellAppState extends State<WiseSellApp> {
  late Locale _locale = widget.initialLocale;

  Future<void> _changeLocale(Locale locale) async {
    setState(() => _locale = locale);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('languageCode', locale.languageCode);
  }

  @override
  Widget build(BuildContext context) {
    const brand = Color(0xFF315CDE);
    return MaterialApp(
      title: 'WiseSell AI',
      locale: _locale,
      supportedLocales: const [Locale('en'), Locale('am'), Locale('om'), Locale('ti'), Locale('so'), Locale('aa')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        _FallbackMaterialLocalizationsDelegate(),
        _FallbackWidgetsLocalizationsDelegate(),
        _FallbackCupertinoLocalizationsDelegate(),
      ],
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: brand),
        scaffoldBackgroundColor: const Color(0xFFF6F7FB),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE8EAF1)),
          ),
        ),
      ),
      home: AuthGate(onLocaleChanged: _changeLocale, currentLocale: _locale),
    );
  }
}


class _FallbackMaterialLocalizationsDelegate
    extends LocalizationsDelegate<MaterialLocalizations> {
  const _FallbackMaterialLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) {
    final resolved = GlobalMaterialLocalizations.delegate.isSupported(locale)
        ? locale
        : const Locale('en');
    return GlobalMaterialLocalizations.delegate.load(resolved);
  }

  @override
  bool shouldReload(_FallbackMaterialLocalizationsDelegate old) => false;
}

class _FallbackWidgetsLocalizationsDelegate
    extends LocalizationsDelegate<WidgetsLocalizations> {
  const _FallbackWidgetsLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<WidgetsLocalizations> load(Locale locale) {
    final resolved = GlobalWidgetsLocalizations.delegate.isSupported(locale)
        ? locale
        : const Locale('en');
    return GlobalWidgetsLocalizations.delegate.load(resolved);
  }

  @override
  bool shouldReload(_FallbackWidgetsLocalizationsDelegate old) => false;
}

class _FallbackCupertinoLocalizationsDelegate
    extends LocalizationsDelegate<CupertinoLocalizations> {
  const _FallbackCupertinoLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) {
    final resolved = GlobalCupertinoLocalizations.delegate.isSupported(locale)
        ? locale
        : const Locale('en');
    return GlobalCupertinoLocalizations.delegate.load(resolved);
  }

  @override
  bool shouldReload(_FallbackCupertinoLocalizationsDelegate old) => false;
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key, required this.onLocaleChanged, required this.currentLocale});
  final ValueChanged<Locale> onLocaleChanged;
  final Locale currentLocale;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasData) return HomeScreen(onLocaleChanged: onLocaleChanged, currentLocale: currentLocale);
        return SignInScreen(onLocaleChanged: onLocaleChanged, currentLocale: currentLocale);
      },
    );
  }
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key, required this.onLocaleChanged, required this.currentLocale});
  final ValueChanged<Locale> onLocaleChanged;
  final Locale currentLocale;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _register = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    try {
      final auth = FirebaseAuth.instance;
      if (_register) {
        final email = _email.text.trim();
        final credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: _password.text,
        );
        final user = credential.user;
        if (user == null) {
          throw StateError('Firebase Authentication did not return a user.');
        }
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'email': email,
          'displayName': email.split('@').first,
          'accountType': 'buyer',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        await auth.signInWithEmailAndPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = e.message ?? l10n.authFailed);
    } catch (_) {
      if (mounted) setState(() => _error = l10n.genericError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final l10n = AppLocalizations.of(context);
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = l10n.enterEmailFirst);
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.resetSent)),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = e.message ?? l10n.resetFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        actions: [
          PopupMenuButton<String>(
            tooltip: l10n.language,
            icon: const Icon(Icons.language),
            onSelected: (code) => widget.onLocaleChanged(Locale(code)),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'en', child: Text('English')),
              PopupMenuItem(value: 'am', child: Text('አማርኛ')),
              PopupMenuItem(value: 'om', child: Text('Afaan Oromoo')),
              PopupMenuItem(value: 'ti', child: Text('ትግርኛ')),
              PopupMenuItem(value: 'so', child: Text('Soomaali')),
              PopupMenuItem(value: 'aa', child: Text('Qafar af')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const CircleAvatar(
                          radius: 30,
                          child: Icon(Icons.storefront_rounded, size: 30),
                        ),
                        const SizedBox(height: 18),
                        Text('WiseSell AI', textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 6),
                        Text(_register ? l10n.createAccountSubtitle : l10n.signInSubtitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54)),
                        const SizedBox(height: 28),
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          decoration: InputDecoration(labelText: l10n.emailAddress, prefixIcon: const Icon(Icons.email_outlined)),
                          validator: (v) => v == null || !v.contains('@') ? l10n.invalidEmail : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _password,
                          obscureText: true,
                          autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                          decoration: InputDecoration(labelText: l10n.password, prefixIcon: const Icon(Icons.lock_outline)),
                          validator: (v) => v == null || v.length < 6 ? l10n.shortPassword : null,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(_error!, style: const TextStyle(color: Colors.red)),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              : Text(_register ? l10n.createAccount : l10n.signIn),
                          ),
                        ),
                        if (!_register)
                          TextButton(onPressed: _resetPassword, child: Text(l10n.forgotPassword)),
                        TextButton(
                          onPressed: _busy ? null : () => setState(() { _register = !_register; _error = null; }),
                          child: Text(_register ? l10n.existingAccount : l10n.newAccount),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onLocaleChanged, required this.currentLocale});
  final ValueChanged<Locale> onLocaleChanged;
  final Locale currentLocale;

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email ?? AppLocalizations.of(context).defaultUser;
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('WiseSell AI'),
        actions: [
          PopupMenuButton<String>(
            tooltip: l10n.language,
            icon: const Icon(Icons.language),
            initialValue: currentLocale.languageCode,
            onSelected: (code) => onLocaleChanged(Locale(code)),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'en', child: Text('English')),
              PopupMenuItem(value: 'am', child: Text('አማርኛ')),
              PopupMenuItem(value: 'om', child: Text('Afaan Oromoo')),
              PopupMenuItem(value: 'ti', child: Text('ትግርኛ')),
              PopupMenuItem(value: 'so', child: Text('Soomaali')),
              PopupMenuItem(value: 'aa', child: Text('Qafar af')),
            ],
          ),
          IconButton(
            tooltip: l10n.signOut,
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(l10n.welcomeBack, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.black54)),
            const SizedBox(height: 4),
            Text(email, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Row(
                  children: [
                    const CircleAvatar(radius: 26, child: Icon(Icons.auto_awesome)),
                    const SizedBox(width: 14),
                    Expanded(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.commandCenter, style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(l10n.commandCenterDetail),
                      ],
                    )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(l10n.workspace, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            _FeatureTile(icon: Icons.verified_user_outlined, title: l10n.sellerVerification, detail: l10n.sellerVerificationDetail, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SellerApplicationScreen()))),
            _FeatureTile(icon: Icons.inventory_2_outlined, title: l10n.products, detail: l10n.productsDetail, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProductCatalogScreen()))),
            _FeatureTile(icon: Icons.storefront_outlined, title: l10n.marketplace, detail: l10n.marketplaceDetail, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MarketplaceScreen()))),
            _FeatureTile(icon: Icons.shopping_cart_outlined, title: l10n.cart, detail: l10n.cartDetail, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen()))),
            _FeatureTile(icon: Icons.receipt_long_outlined, title: l10n.orders, detail: l10n.ordersDetail, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrderHistoryScreen()))),
            FutureBuilder<IdTokenResult>(
              future: user!.getIdTokenResult(true),
              builder: (context, snapshot) {
                if (snapshot.data?.claims?['admin'] != true) return const SizedBox.shrink();
                return _FeatureTile(
                  icon: Icons.admin_panel_settings_outlined,
                  title: 'Administrator review',
                  detail: 'Review and resolve seller-reported order issues',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AdminOrderIssuesScreen()),
                  ),
                );
              },
            ),
            FutureBuilder<IdTokenResult>(
              future: user.getIdTokenResult(true),
              builder: (context, snapshot) {
                if (snapshot.data?.claims?['admin'] != true) return const SizedBox.shrink();
                return _FeatureTile(
                  icon: Icons.verified_user_outlined,
                  title: l10n.sellerReviewTitle,
                  detail: l10n.pendingSellerApplications,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AdminSellerApplicationsScreen()),
                  ),
                );
              },
            ),
            _FeatureTile(icon: Icons.campaign_outlined, title: l10n.socialCampaigns, detail: l10n.campaignsDetail),
            _FeatureTile(icon: Icons.insights_outlined, title: l10n.businessInsights, detail: l10n.insightsDetail),
            _FeatureTile(icon: Icons.smart_toy_outlined, title: l10n.aiAssistant, detail: l10n.assistantDetail, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AiAssistantScreen()))),
            const SizedBox(height: 12),
            Text(l10n.placeholderNotice,
              style: TextStyle(color: Colors.black54, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  const _FeatureTile({required this.icon, required this.title, required this.detail, this.onTap});
  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: CircleAvatar(child: Icon(icon)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(detail),
        trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 15),
        onTap: onTap,
      ),
    );
  }
}
