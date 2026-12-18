import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

const apiBase = String.fromEnvironment('API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8080');
const forest = Color(0xFF173D2E);
const green = Color(0xFF176C4C);
const appBackground = Color(0xFF090B25);
const panelBackground = Color(0xFF111535);
const panelBorder = Color(0xFF262B58);
const accentPurple = Color(0xFF9D63FF);
const accentPink = Color(0xFFEE63A7);
final currency =
    NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);

void main() => runApp(const FinSightApp());

class FinSightApp extends StatelessWidget {
  const FinSightApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'FinSight AI',
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          scaffoldBackgroundColor: appBackground,
          colorScheme: const ColorScheme.dark(
            primary: accentPurple,
            secondary: accentPink,
            surface: panelBackground,
            onSurface: Colors.white,
          ),
          fontFamily: 'Roboto',
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: const Color(0xFF0C102E),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: panelBorder)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: panelBorder)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: accentPurple, width: 1.5)),
            labelStyle: const TextStyle(color: Color(0xFFAAB1CB)),
          ),
          appBarTheme: const AppBarTheme(
              backgroundColor: appBackground,
              foregroundColor: Colors.white,
              elevation: 0),
        ),
        home: const RootPage(),
      );
}

class ApiService {
  static Future<Map<String, dynamic>> request(String path,
      {String method = 'GET', Map<String, dynamic>? body}) async {
    final uri = Uri.parse('$apiBase$path');
    late http.Response response;
    final headers = {'Content-Type': 'application/json'};
    if (method == 'POST')
      response = await http
          .post(uri, headers: headers, body: jsonEncode(body ?? {}))
          .timeout(const Duration(seconds: 15));
    else if (method == 'PUT')
      response = await http
          .put(uri, headers: headers, body: jsonEncode(body ?? {}))
          .timeout(const Duration(seconds: 15));
    else if (method == 'DELETE')
      response = await http
          .delete(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
    else
      response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 15));
    final data = jsonDecode(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(data is Map
          ? (data['message'] ?? 'Server error').toString()
          : 'Server error');
    }
    return Map<String, dynamic>.from(data as Map);
  }
}

class RootPage extends StatefulWidget {
  const RootPage({super.key});
  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> {
  Map<String, dynamic>? user;
  int tab = 0;
  bool loading = true;
  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('user');
    if (raw != null) {
      try {
        user = Map<String, dynamic>.from(jsonDecode(raw));
        await _refreshUser();
      } catch (_) {
        user = null;
        await prefs.remove('user');
      }
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> _refreshUser() async {
    if (user == null) return;
    final d = await ApiService.request(
        '/user/${Uri.encodeComponent(user!['email'].toString())}');
    user = Map<String, dynamic>.from(d['user']);
    final p = await SharedPreferences.getInstance();
    await p.setString('user', jsonEncode(user));
  }

  Future<void> _signedIn(Map<String, dynamic> value) async {
    user = value;
    final p = await SharedPreferences.getInstance();
    await p.setString('user', jsonEncode(value));
    if (mounted)
      setState(() {
        tab = 0;
      });
  }

  Future<void> _logout() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('user');
    if (mounted)
      setState(() {
        user = null;
        tab = 0;
      });
  }

  @override
  Widget build(BuildContext context) {
    if (loading)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (user == null) return AuthPage(onSuccess: _signedIn);
    final pages = [
      DashboardPage(
          user: user!,
          onAdd: () => _addTransaction(),
          onTransactionsChanged: () => setState(() {})),
      TransactionsPage(user: user!),
      InsightsPage(user: user!),
      ProfilePage(user: user!, onLogout: _logout)
    ];
    return Scaffold(
      body: SafeArea(child: pages[tab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.grid_view_rounded), label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.swap_horiz_rounded), label: 'Activity'),
          NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined), label: 'Insights'),
          NavigationDestination(
              icon: Icon(Icons.person_outline), label: 'Profile'),
        ],
      ),
    );
  }

  Future<void> _addTransaction() async {
    final result = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => AddTransactionSheet(email: user!['email'].toString()));
    if (result == true && mounted) setState(() {});
  }
}

class AuthPage extends StatefulWidget {
  final ValueChanged<Map<String, dynamic>> onSuccess;
  const AuthPage({super.key, required this.onSuccess});
  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final income = TextEditingController();
  bool signup = false, busy = false, obscure = true;
  String error = '';
  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final data = await ApiService.request(signup ? '/signup' : '/login',
          method: 'POST',
          body: {
            'name': name.text.trim(),
            'email': email.text.trim().toLowerCase(),
            'password': password.text,
            'income': double.tryParse(income.text) ?? 0
          });
      widget.onSuccess(Map<String, dynamic>.from(data['user']));
    } catch (e) {
      setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: appBackground,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                              colors: [accentPink, accentPurple]),
                          borderRadius: BorderRadius.circular(17),
                        ),
                        child: const Center(
                            child: Text('₹',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 25,
                                    fontWeight: FontWeight.w900))),
                      ),
                      const SizedBox(height: 22),
                      const Text('FinSight AI',
                          style: TextStyle(
                              fontSize: 31,
                              fontWeight: FontWeight.w900,
                              color: Colors.white)),
                      const SizedBox(height: 7),
                      Text(
                          signup
                              ? 'Create your account and start with clarity.'
                              : 'Your money, in focus. Welcome back.',
                          style: const TextStyle(color: Color(0xFF858DAC))),
                      const SizedBox(height: 28),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                            color: const Color(0xFF0B0F2B),
                            borderRadius: BorderRadius.circular(12)),
                        child: Row(children: [
                          Expanded(child: _authTab(false, 'Sign in')),
                          Expanded(child: _authTab(true, 'Create account')),
                        ]),
                      ),
                      const SizedBox(height: 18),
                      if (signup)
                        _field(name, 'Full name',
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Enter your name'
                                : null),
                      _field(email, 'Email address',
                          type: TextInputType.emailAddress,
                          validator: (v) => (v == null || !v.contains('@'))
                              ? 'Enter a valid email'
                              : null),
                      TextFormField(
                        controller: password,
                        obscureText: obscure,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          suffixIcon: IconButton(
                              icon: Icon(
                                  obscure
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  color: const Color(0xFF858DAC)),
                              onPressed: () =>
                                  setState(() => obscure = !obscure)),
                        ),
                        validator: (v) => (v == null || v.length < 6)
                            ? 'Use at least 6 characters'
                            : null,
                      ),
                      if (signup)
                        _field(income, 'Monthly income (₹)',
                            type: TextInputType.number),
                      if (error.isNotEmpty)
                        Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(error,
                                style:
                                    const TextStyle(color: Color(0xFFFA72AE)))),
                      const SizedBox(height: 22),
                      Container(
                        width: double.infinity,
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                              colors: [accentPurple, Color(0xFF7354ED)]),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10))),
                          onPressed: busy ? null : submit,
                          child: busy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white))
                              : Text(signup ? 'Create account →' : 'Sign in →'),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          onPressed: () => widget.onSuccess({
                            'name': 'Kishore',
                            'email': 'demo@finsight.ai',
                            'income': 65000
                          }),
                          child: const Text('Explore demo dashboard →',
                              style: TextStyle(
                                  color: Color(0xFFB89AFF),
                                  fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Center(
                          child: Text(
                              'Connected to your shared FinSight AI account',
                              style: TextStyle(
                                  color: Color(0xFF737D9F), fontSize: 11))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _authTab(bool value, String label) => GestureDetector(
        onTap: () => setState(() {
          signup = value;
          error = '';
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          height: 42,
          decoration: BoxDecoration(
              color: signup == value
                  ? const Color(0xFF1A1E47)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(9)),
          child: Text(label,
              style: TextStyle(
                  color: signup == value
                      ? const Color(0xFFC3A6FF)
                      : const Color(0xFF858DAC),
                  fontWeight: FontWeight.w700)),
        ),
      );

  Widget _field(TextEditingController c, String label,
          {TextInputType type = TextInputType.text,
          String? Function(String?)? validator}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextFormField(
            controller: c,
            keyboardType: type,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(labelText: label),
            validator: validator),
      );
}

class DashboardPage extends StatefulWidget {
  final Map<String, dynamic> user;
  final Future<void> Function() onAdd;
  final VoidCallback onTransactionsChanged;
  const DashboardPage(
      {super.key,
      required this.user,
      required this.onAdd,
      required this.onTransactionsChanged});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  Map<String, dynamic>? data;
  String error = '';
  bool loading = true;
  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    if (widget.user['email'] == 'demo@finsight.ai') {
      if (mounted) {
        setState(() {
          data = {
            'financial_summary': {
              'current_savings': 68651,
              'monthly_income': 65000,
              'total_expenses': 8349,
              'transaction_income': 12000,
              'savings_rate': 105.6,
            },
            'recent_transactions': [
              {
                'description': 'Monthly groceries',
                'category': 'Food & Dining',
                'amount': 4850,
                'transaction_type': 'expense',
                'transaction_date': DateTime.now().toIso8601String()
              },
              {
                'description': 'Metro and cab',
                'category': 'Transportation',
                'amount': 1850,
                'transaction_type': 'expense',
                'transaction_date': DateTime.now()
                    .subtract(const Duration(days: 1))
                    .toIso8601String()
              },
              {
                'description': 'Freelance project',
                'category': 'Salary',
                'amount': 12000,
                'transaction_type': 'income',
                'transaction_date': DateTime.now()
                    .subtract(const Duration(days: 2))
                    .toIso8601String()
              },
              {
                'description': 'Internet bill',
                'category': 'Bills & Utilities',
                'amount': 999,
                'transaction_type': 'expense',
                'transaction_date': DateTime.now()
                    .subtract(const Duration(days: 3))
                    .toIso8601String()
              },
            ],
          };
          loading = false;
          error = '';
        });
      }
      return;
    }
    try {
      final d = await ApiService.request(
          '/user_dashboard/${Uri.encodeComponent(widget.user['email'].toString())}');
      if (mounted)
        setState(() {
          data = d;
          error = '';
          loading = false;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          error = e.toString();
          loading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = Map<String, dynamic>.from(data?['financial_summary'] ?? {});
    final recent =
        List<Map<String, dynamic>>.from(data?['recent_transactions'] ?? []);
    return RefreshIndicator(
      onRefresh: refresh,
      color: accentPurple,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          const Row(children: [
            Expanded(
                child: Text('FinSight AI',
                    style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w900,
                        color: Colors.white))),
            Icon(Icons.notifications_none_rounded, color: Color(0xFF858DAC))
          ]),
          const SizedBox(height: 18),
          Text('Hello, ${widget.user['name'] ?? 'there'} 👋',
              style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  color: Colors.white)),
          const Text('Here is your financial snapshot.',
              style: TextStyle(color: Color(0xFF858DAC))),
          const SizedBox(height: 20),
          if (error.isNotEmpty) _errorCard(error),
          if (loading) const LinearProgressIndicator(color: accentPurple),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [Color(0xFF171A41), Color(0xFF15183D)]),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: panelBorder)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('AVAILABLE BALANCE',
                  style: TextStyle(
                      color: Color(0xFF969EBD),
                      letterSpacing: 1,
                      fontSize: 10)),
              const SizedBox(height: 8),
              Text(currency.format(summary['current_savings'] ?? 0),
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 29,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 12),
              Text('Savings rate  ${summary['savings_rate'] ?? 0}% ',
                  style: const TextStyle(
                      color: Color(0xFF68D7A7), fontWeight: FontWeight.w600)),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
                child: _metric(
                    'Income',
                    summary['monthly_income'] ?? widget.user['income'] ?? 0,
                    Icons.south_west,
                    accentPurple)),
            const SizedBox(width: 10),
            Expanded(
                child: _metric('Expenses', summary['total_expenses'] ?? 0,
                    Icons.north_east, accentPink)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
                child: _metric(
                    'Other income',
                    summary['transaction_income'] ?? 0,
                    Icons.add_circle_outline,
                    const Color(0xFF8B67EF))),
            const SizedBox(width: 10),
            Expanded(
                child: _metric('Transactions', recent.length,
                    Icons.receipt_long, const Color(0xFF67D6A7),
                    isMoney: false)),
          ]),
          const SizedBox(height: 22),
          const Text('Recent activity',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.white)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
                color: panelBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: panelBorder)),
            child: recent.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('No transactions yet. Add your first one.',
                        style: TextStyle(color: Color(0xFF858DAC))))
                : Column(
                    children: recent.take(5).map(_transactionTile).toList()),
          ),
          const SizedBox(height: 14),
          Container(
            height: 52,
            decoration: BoxDecoration(
                gradient: const LinearGradient(
                    colors: [accentPurple, Color(0xFF7354ED)]),
                borderRadius: BorderRadius.circular(10)),
            child: FilledButton.icon(
                style:
                    FilledButton.styleFrom(backgroundColor: Colors.transparent),
                onPressed: () async {
                  await widget.onAdd();
                  await refresh();
                },
                icon: const Icon(Icons.add),
                label: const Text('Add transaction')),
          ),
        ],
      ),
    );
  }

  Widget _metric(String title, dynamic value, IconData icon, Color color,
          {bool isMoney = true}) =>
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: panelBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: panelBorder)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: color, size: 19),
          const SizedBox(height: 10),
          Text(isMoney ? currency.format(value) : '$value',
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Colors.white)),
          Text(title,
              style: const TextStyle(color: Color(0xFF858DAC), fontSize: 11)),
        ]),
      );
}

Widget _transactionTile(Map<String, dynamic> tx) {
  final income = tx['transaction_type'] == 'income';
  return Container(
    margin: const EdgeInsets.symmetric(horizontal: 10),
    decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0x142B315B)))),
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
              color: const Color(0xFF1D2148),
              borderRadius: BorderRadius.circular(10)),
          child: Icon(income ? Icons.south_west : Icons.north_east,
              color: income ? const Color(0xFF67D6A7) : accentPink, size: 18)),
      title: Text(tx['description']?.toString() ?? '',
          style: const TextStyle(
              fontWeight: FontWeight.w700, fontSize: 13, color: Colors.white)),
      subtitle: Text(
          '${tx['category'] ?? 'Others'} · ${_date(tx['transaction_date'])}',
          style: const TextStyle(fontSize: 10, color: Color(0xFF737C9B))),
      trailing: Text(
          '${income ? '+' : '−'}${currency.format(tx['amount'] ?? 0)}',
          style: TextStyle(
              fontWeight: FontWeight.w800,
              color: income ? const Color(0xFF67D6A7) : accentPink)),
    ),
  );
}

String _date(dynamic raw) {
  try {
    return DateFormat('d MMM').format(DateTime.parse(raw.toString()));
  } catch (_) {
    return '';
  }
}

Widget _errorCard(String error) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
        color: Colors.orange.shade50, borderRadius: BorderRadius.circular(10)),
    child: Text(
        'Could not load live data: $error\nCheck that the Flask API is running and API_BASE_URL is correct.',
        style: const TextStyle(fontSize: 11)));

class TransactionsPage extends StatefulWidget {
  final Map<String, dynamic> user;
  const TransactionsPage({super.key, required this.user});
  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  List<Map<String, dynamic>> rows = [];
  bool loading = true;
  String error = '';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final d = await ApiService.request(
          '/user_transactions/${Uri.encodeComponent(widget.user['email'].toString())}');
      if (mounted)
        setState(() {
          rows = List<Map<String, dynamic>>.from(d['transactions']);
          loading = false;
          error = '';
        });
    } catch (e) {
      if (mounted)
        setState(() {
          error = e.toString();
          loading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xFFF7F9F7),
      body: RefreshIndicator(
          onRefresh: load,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            const Text('Transactions',
                style: TextStyle(
                    fontSize: 25, fontWeight: FontWeight.w900, color: forest)),
            const Text('Your complete money activity',
                style: TextStyle(color: Colors.black54)),
            const SizedBox(height: 18),
            if (loading) const LinearProgressIndicator(),
            if (error.isNotEmpty) Text(error),
            ...rows.map(_transactionTile),
            if (!loading && rows.isEmpty) const Text('No transactions found.')
          ])));
}

class InsightsPage extends StatefulWidget {
  final Map<String, dynamic> user;
  const InsightsPage({super.key, required this.user});
  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

class _InsightsPageState extends State<InsightsPage> {
  Map<String, dynamic>? data;
  String error = '';
  @override
  void initState() {
    super.initState();
    ApiService.request(
            '/ai_suggestions/${Uri.encodeComponent(widget.user['email'].toString())}')
        .then((v) {
      if (mounted) setState(() => data = v);
    }).catchError((e) {
      if (mounted) setState(() => error = e.toString());
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = List<Map<String, dynamic>>.from(data?['suggestions'] ?? []);
    return ListView(padding: const EdgeInsets.all(20), children: [
      const Text('AI Insights',
          style: TextStyle(
              fontSize: 25, fontWeight: FontWeight.w900, color: forest)),
      const Text('Understand your habits. Make smarter decisions.',
          style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 18),
      Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
              color: forest, borderRadius: BorderRadius.circular(16)),
          child: const Text(
              'A clearer view of your money starts with consistent tracking.',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700))),
      const SizedBox(height: 15),
      if (error.isNotEmpty) Text(error),
      ...items.map((x) => Card(
          color: Colors.white,
          child: ListTile(
              leading: const Icon(Icons.auto_awesome, color: green),
              title: Text(x['title'] ?? ''),
              subtitle: Text(x['description'] ?? ''))))
    ]);
  }
}

class ProfilePage extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback onLogout;
  const ProfilePage({super.key, required this.user, required this.onLogout});
  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.all(20), children: [
        const Text('Profile',
            style: TextStyle(
                fontSize: 25, fontWeight: FontWeight.w900, color: forest)),
        const SizedBox(height: 20),
        CircleAvatar(
            radius: 35,
            backgroundColor: const Color(0xFFE5F1E9),
            child: Text(
                (user['name'] ?? 'F').toString().substring(0, 1).toUpperCase(),
                style: const TextStyle(
                    fontSize: 25, color: green, fontWeight: FontWeight.w800))),
        const SizedBox(height: 12),
        Center(
            child: Text(user['name'] ?? '',
                style: const TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w800))),
        Center(
            child: Text(user['email'] ?? '',
                style: const TextStyle(color: Colors.black54))),
        const SizedBox(height: 25),
        _profileRow('Occupation', user['occupation'] ?? 'Not set'),
        _profileRow('Monthly income', currency.format(user['income'] ?? 0)),
        _profileRow('Financial goal', user['financial_goal'] ?? 'Not set'),
        _profileRow('Risk profile', user['risk'] ?? 'Not set'),
        const SizedBox(height: 20),
        OutlinedButton.icon(
            onPressed: onLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'))
      ]);
}

Widget _profileRow(String title, dynamic value) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title,
        style: const TextStyle(color: Colors.black54, fontSize: 11)),
    subtitle: Text(value.toString(),
        style: const TextStyle(fontWeight: FontWeight.w700)));

class AddTransactionSheet extends StatefulWidget {
  final String email;
  const AddTransactionSheet({super.key, required this.email});
  @override
  State<AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<AddTransactionSheet> {
  final form = GlobalKey<FormState>();
  final amount = TextEditingController();
  final description = TextEditingController();
  final location = TextEditingController();
  String type = 'expense',
      category = 'Food & Dining',
      mood = 'Neutral',
      error = '';
  bool busy = false;
  final categories = [
    'Food & Dining',
    'Transportation',
    'Shopping',
    'Bills & Utilities',
    'Healthcare',
    'Entertainment',
    'Investment',
    'Travel',
    'Salary',
    'Others'
  ];
  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      await ApiService.request('/add_transaction', method: 'POST', body: {
        'user_email': widget.email,
        'amount': double.parse(amount.text),
        'description': description.text.trim(),
        'category': category,
        'mood': mood,
        'location': location.text.trim(),
        'transaction_type': type
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 25),
          decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
          child: Form(
              key: form,
              child: SingleChildScrollView(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                    const Text('Add transaction',
                        style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            color: forest)),
                    const SizedBox(height: 15),
                    SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(
                              value: 'expense', label: Text('Expense')),
                          ButtonSegment(value: 'income', label: Text('Income'))
                        ],
                        selected: {
                          type
                        },
                        onSelectionChanged: (v) =>
                            setState(() => type = v.first)),
                    const SizedBox(height: 12),
                    TextFormField(
                        controller: amount,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration:
                            const InputDecoration(labelText: 'Amount (₹)'),
                        validator: (v) => (double.tryParse(v ?? '') ?? 0) <= 0
                            ? 'Enter a valid amount'
                            : null),
                    TextFormField(
                        controller: description,
                        decoration:
                            const InputDecoration(labelText: 'Description'),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Description is required'
                            : null),
                    DropdownButtonFormField<String>(
                        value: category,
                        decoration:
                            const InputDecoration(labelText: 'Category'),
                        items: categories
                            .map((x) =>
                                DropdownMenuItem(value: x, child: Text(x)))
                            .toList(),
                        onChanged: (v) =>
                            setState(() => category = v ?? category)),
                    DropdownButtonFormField<String>(
                        value: mood,
                        decoration: const InputDecoration(labelText: 'Mood'),
                        items: [
                          'Neutral',
                          'Happy',
                          'Sad',
                          'Stressed',
                          'Excited'
                        ]
                            .map((x) =>
                                DropdownMenuItem(value: x, child: Text(x)))
                            .toList(),
                        onChanged: (v) => setState(() => mood = v ?? mood)),
                    TextFormField(
                        controller: location,
                        decoration: const InputDecoration(
                            labelText: 'Location (optional)')),
                    if (error.isNotEmpty)
                      Text(error, style: const TextStyle(color: Colors.red)),
                    const SizedBox(height: 15),
                    SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                            onPressed: busy ? null : save,
                            child: busy
                                ? const CircularProgressIndicator()
                                : const Text('Save transaction')))
                  ])))));
}
