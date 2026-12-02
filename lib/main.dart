import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/material.dart';
import 'features/products/product_catalog_screen.dart';
import 'features/marketplace/marketplace_screen.dart';
import 'features/cart/cart_screen.dart';
import 'features/orders/order_history_screen.dart';
import 'features/sellers/seller_application_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await FirebaseAppCheck.instance.activate(
    androidProvider: AndroidProvider.playIntegrity,
  );
  runApp(const WiseSellApp());
}

class WiseSellApp extends StatelessWidget {
  const WiseSellApp({super.key});

  @override
  Widget build(BuildContext context) {
    const brand = Color(0xFF315CDE);
    return MaterialApp(
      title: 'WiseSell AI',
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
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasData) return const HomeScreen();
        return const SignInScreen();
      },
    );
  }
}

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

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
    if (!_formKey.currentState!.validate()) return;
    setState(() { _busy = true; _error = null; });
    try {
      final auth = FirebaseAuth.instance;
      if (_register) {
        await auth.createUserWithEmailAndPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      } else {
        await auth.signInWithEmailAndPassword(
          email: _email.text.trim(),
          password: _password.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Authentication failed.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Enter your email address first.');
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password reset email sent if the account exists.')),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not send reset email.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                        Text(_register ? 'Create your commerce account' : 'Your intelligent social commerce workspace',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.black54)),
                        const SizedBox(height: 28),
                        TextFormField(
                          controller: _email,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.email],
                          decoration: const InputDecoration(labelText: 'Email address', prefixIcon: Icon(Icons.email_outlined)),
                          validator: (v) => v == null || !v.contains('@') ? 'Enter a valid email.' : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _password,
                          obscureText: true,
                          autofillHints: [_register ? AutofillHints.newPassword : AutofillHints.password],
                          decoration: const InputDecoration(labelText: 'Password', prefixIcon: Icon(Icons.lock_outline)),
                          validator: (v) => v == null || v.length < 6 ? 'Use at least 6 characters.' : null,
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
                              : Text(_register ? 'Create account' : 'Sign in'),
                          ),
                        ),
                        if (!_register)
                          TextButton(onPressed: _resetPassword, child: const Text('Forgot password?')),
                        TextButton(
                          onPressed: _busy ? null : () => setState(() { _register = !_register; _error = null; }),
                          child: Text(_register ? 'Already have an account? Sign in' : 'New to WiseSell? Create an account'),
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
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email ?? 'WiseSell user';
    return Scaffold(
      appBar: AppBar(
        title: const Text('WiseSell AI'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Welcome back', style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.black54)),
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
                        Text('Your commerce command center', style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 4),
                        const Text('Manage products, customer activity and growth from one workspace.'),
                      ],
                    )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text('Workspace', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 10),
            _FeatureTile(icon: Icons.verified_user_outlined, title: 'Seller verification', detail: 'Apply to publish products and receive orders', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SellerApplicationScreen()))),
            _FeatureTile(icon: Icons.inventory_2_outlined, title: 'Products', detail: 'Manage your product catalog', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProductCatalogScreen()))),
            _FeatureTile(icon: Icons.storefront_outlined, title: 'Browse marketplace', detail: 'Discover published products', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MarketplaceScreen()))),
            _FeatureTile(icon: Icons.shopping_cart_outlined, title: 'Shopping cart', detail: 'Review items you want to buy', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen()))),
            _FeatureTile(icon: Icons.receipt_long_outlined, title: 'Orders', detail: 'Track your purchases and sales', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrderHistoryScreen()))),
            const _FeatureTile(icon: Icons.campaign_outlined, title: 'Social campaigns', detail: 'Campaign planning foundation'),
            const _FeatureTile(icon: Icons.insights_outlined, title: 'Business insights', detail: 'Analytics foundation'),
            const _FeatureTile(icon: Icons.smart_toy_outlined, title: 'AI assistant', detail: 'Assistant integration foundation'),
            const SizedBox(height: 12),
            const Text('Campaigns, analytics and AI assistant are still UI placeholders. Checkout creates unpaid orders; payment processing is not connected.',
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
