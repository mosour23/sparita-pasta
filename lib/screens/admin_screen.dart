import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/admin_repository.dart';
import '../data/supabase_config.dart';
import '../l10n/app_localizations.dart';
import '../models/order_offers.dart';
import '../models/reservation.dart';
import '../models/delivery_app_link.dart';
import '../models/dish_rating.dart';
import '../models/restaurant_info.dart';
import '../models/restaurant_table.dart';
import '../printing/kitchen_printer_service.dart';
import '../providers/branch_provider.dart';
import '../providers/catalog_provider.dart';
import '../providers/restaurant_info_provider.dart';
import '../theme/app_colors.dart';
import '../utils/saudi_formatters.dart';
import '../utils/vat.dart';
import '../models/branch_hours.dart';
import '../widgets/admin_dashboard_tab.dart';
import '../widgets/branch_hours_dialog.dart';
import '../widgets/food_item_image.dart';
import '../widgets/kitchen_printer_panel.dart';
import '../widgets/table_map.dart';
import 'rate_dishes_screen.dart' show StarRow;

void _disposeAfterDialog(Iterable<TextEditingController> controllers) {
  Future<void>.delayed(const Duration(milliseconds: 500), () {
    for (final controller in controllers) {
      controller.dispose();
    }
  });
}

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final SupabaseClient? _client = SupabaseConfig.client;
  String? _role;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (_staffUser != null) _loadRole();
  }

  /// The signed-in user, ignoring anonymous customer sessions: those are not
  /// staff accounts, so staff still see the login form on a customer's phone.
  User? get _staffUser => staffLoginUser(_client?.auth.currentUser);

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_client == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _client.auth.signInWithPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
      await _loadRole();
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadRole() async {
    final user = _staffUser;
    if (user == null || _client == null) {
      if (mounted) setState(() => _role = null);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final role = await AdminRepository(_client).userRole(user.id);
      if (mounted) setState(() => _role = role);
    } catch (error) {
      if (mounted) setState(() => _error = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    await _client?.auth.signOut();
    // Hand the device back to an anonymous customer session.
    unawaited(SupabaseConfig.ensureCustomerSignedIn());
    if (mounted) setState(() => _role = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_client == null) {
      return _AdminDashboard(
        repository: AdminRepository.demo(),
        isAdmin: true,
        email: '',
        demo: true,
        onSignOut: () => Navigator.of(context).maybePop(),
      );
    }
    final user = _staffUser;
    if (user == null) {
      return _AdminLoginPage(
        email: _email,
        password: _password,
        busy: _busy,
        error: _error,
        onSubmit: _signIn,
      );
    }
    if (_busy && _role == null && _error == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_role != 'admin' && _role != 'staff') {
      return _UnauthorizedPage(
        error: _error,
        onSignOut: _signOut,
        onRetry: _loadRole,
      );
    }
    return _AdminDashboard(
      repository: AdminRepository(_client),
      isAdmin: _role == 'admin',
      email: user.email ?? '',
      demo: false,
      onSignOut: _signOut,
    );
  }
}

/// Returns [user] when it is an email login that may hold a staff role, or
/// null for no user and for anonymous customer sessions.
User? staffLoginUser(User? user) {
  if (user == null || user.isAnonymous) return null;
  return user;
}

String _friendlyError(Object error) {
  if (error is AuthException) return error.message;
  if (error is PostgrestException) return error.message;
  return error.toString();
}

class _SupabaseSetupPage extends StatelessWidget {
  const _SupabaseSetupPage();

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    return Scaffold(
      appBar: AppBar(title: Text(ar ? 'إعداد إدارة المطعم' : 'Admin setup')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(24),
            shrinkWrap: true,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 54),
              const SizedBox(height: 16),
              Text(
                ar ? 'قاعدة البيانات غير مهيأة' : 'Database not configured',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                ar
                    ? 'أنشئ مشروع Supabase، شغّل ملف التهيئة الموجود في مجلد supabase، ثم أعد تشغيل التطبيق بمفتاح المشروع العام. لا تضع مفتاح service_role في التطبيق.'
                    : 'Create a Supabase project, run the SQL setup in the supabase folder, then restart with the project URL and publishable key. Never put a service_role key in the app.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 18),
              const SelectableText(
                'flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY',
                textAlign: TextAlign.center,
              ),
              if (SupabaseConfig.initializationError != null) ...[
                const SizedBox(height: 16),
                Text(
                  SupabaseConfig.initializationError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminLoginPage extends StatelessWidget {
  const _AdminLoginPage({
    required this.email,
    required this.password,
    required this.busy,
    required this.error,
    required this.onSubmit,
  });

  final TextEditingController email;
  final TextEditingController password;
  final bool busy;
  final String? error;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    return Scaffold(
      appBar: AppBar(title: Text(ar ? 'دخول الموظفين' : 'Staff sign in')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.admin_panel_settings_rounded,
                      size: 48,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      ar ? 'إدارة المطعم' : 'Restaurant admin',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      autofillHints: const [AutofillHints.username],
                      decoration: InputDecoration(
                        labelText: ar ? 'البريد الإلكتروني' : 'Email',
                        prefixIcon: const Icon(Icons.email_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: password,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => onSubmit(),
                      decoration: InputDecoration(
                        labelText: ar ? 'كلمة المرور' : 'Password',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: busy ? null : onSubmit,
                      child: busy
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(ar ? 'دخول' : 'Sign in'),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ar
                          ? 'يجب إنشاء حساب الموظف وإسناد صلاحية له من لوحة Supabase.'
                          : 'Staff accounts and roles are created by the owner in Supabase.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UnauthorizedPage extends StatelessWidget {
  const _UnauthorizedPage({
    required this.error,
    required this.onSignOut,
    required this.onRetry,
  });

  final String? error;
  final VoidCallback onSignOut;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    return Scaffold(
      appBar: AppBar(
        title: Text(ar ? 'صلاحية غير كافية' : 'Access not granted'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_accounts_rounded, size: 52),
              const SizedBox(height: 12),
              Text(
                error ??
                    (ar
                        ? 'هذا الحساب ليس ضمن فريق المطعم. اطلب من المسؤول إضافته.'
                        : 'This account is not assigned a restaurant staff role. Ask the owner to provision it.'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: onRetry,
                    child: Text(ar ? 'إعادة المحاولة' : 'Retry'),
                  ),
                  FilledButton(
                    onPressed: onSignOut,
                    child: Text(ar ? 'تسجيل الخروج' : 'Sign out'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdminDashboard extends StatelessWidget {
  const _AdminDashboard({
    required this.repository,
    required this.isAdmin,
    required this.email,
    required this.demo,
    required this.onSignOut,
  });

  final AdminRepository repository;
  final bool isAdmin;
  final String email;
  final bool demo;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    // Tests and previews can provide their own printer service.
    final existingPrinter = Provider.of<KitchenPrinterService?>(
      context,
      listen: false,
    );
    final dashboard = KitchenAutoPrintWatcher(
      repository: repository,
      child: _tabs(context, ar),
    );
    if (existingPrinter != null) return dashboard;
    return ChangeNotifierProvider<KitchenPrinterService>(
      create: (_) => KitchenPrinterService()..load(),
      child: dashboard,
    );
  }

  Widget _tabs(BuildContext context, bool ar) {
    // Orders open first. The dashboard sits next to it for admins; staff
    // don't see it.
    return DefaultTabController(
      length: isAdmin ? 10 : 9,
      child: Scaffold(
        appBar: AppBar(
          title: Text(ar ? 'إدارة المطعم' : 'Restaurant admin'),
          actions: [
            if (demo)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Center(
                  child: Chip(
                    avatar: const Icon(Icons.visibility_outlined, size: 16),
                    label: Text(ar ? 'عرض تجريبي' : 'Demo'),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            if (email.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Center(
                  child: Tooltip(
                    message: email,
                    child: const Icon(Icons.account_circle_outlined),
                  ),
                ),
              ),
            IconButton(
              tooltip: ar ? 'تسجيل الخروج' : 'Sign out',
              onPressed: onSignOut,
              icon: const Icon(Icons.logout_rounded),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              Tab(
                icon: const Icon(Icons.receipt_long_rounded),
                text: ar ? 'الطلبات' : 'Orders',
              ),
              if (isAdmin)
                Tab(
                  icon: const Icon(Icons.insights_rounded),
                  text: context.l10n.text('Dashboard'),
                ),
              Tab(
                icon: const Icon(Icons.restaurant_menu_rounded),
                text: ar ? 'القائمة' : 'Menu',
              ),
              Tab(
                icon: const Icon(Icons.storefront_rounded),
                text: ar ? 'الفروع' : 'Branches',
              ),
              const Tab(
                icon: Icon(Icons.event_available_rounded),
                text: 'Reservations',
              ),
              Tab(
                icon: const Icon(Icons.table_restaurant_rounded),
                text: ar ? 'الطاولات' : 'Tables',
              ),
              Tab(
                icon: const Icon(Icons.contact_phone_outlined),
                text: ar ? 'التواصل والضريبة' : 'Contact & VAT',
              ),
              Tab(
                icon: const Icon(Icons.local_offer_outlined),
                text: ar ? 'العروض' : 'Offers',
              ),
              Tab(
                icon: const Icon(Icons.star_rate_rounded),
                text: ar ? 'التقييمات' : 'Ratings',
              ),
              Tab(
                icon: const Icon(Icons.print_rounded),
                text: context.l10n.text('Printer'),
              ),
            ],
          ),
        ),
        body: Column(
          children: [
            if (demo) _DemoPreviewBanner(isArabic: ar),
            KitchenPrinterAlert(repository: repository),
            Expanded(
              child: TabBarView(
                children: [
                  _OrdersTab(repository: repository),
                  if (isAdmin) AdminDashboardTab(repository: repository),
                  isAdmin
                      ? _MenuTab(repository: repository)
                      : _AdminOnlyMessage(isArabic: ar),
                  isAdmin
                      ? _BranchesTab(repository: repository)
                      : _AdminOnlyMessage(isArabic: ar),
                  isAdmin
                      ? _ReservationsTab(repository: repository)
                      : _AdminOnlyMessage(isArabic: ar),
                  isAdmin
                      ? _TablesTab(repository: repository)
                      : _AdminOnlyMessage(isArabic: ar),
                  isAdmin
                      ? _ContactSettingsTab(repository: repository)
                      : _AdminOnlyMessage(isArabic: ar),
                  isAdmin
                      ? _OffersTab(repository: repository)
                      : _AdminOnlyMessage(isArabic: ar),
                  isAdmin
                      ? _RatingsTab(repository: repository)
                      : _AdminOnlyMessage(isArabic: ar),
                  // Staff can set up the printer too: it belongs to the
                  // kitchen device, not to the restaurant's settings.
                  KitchenPrinterPanel(repository: repository),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoPreviewBanner extends StatelessWidget {
  const _DemoPreviewBanner({required this.isArabic});

  final bool isArabic;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    color: Theme.of(context).colorScheme.secondaryContainer,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline_rounded,
          color: Theme.of(context).colorScheme.onSecondaryContainer,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isArabic
                    ? 'وضع العرض التجريبي: بيانات القائمة والفروع للمعاينة فقط. التعديلات مؤقتة وتُحذف عند إعادة التحميل. لا يستقبل هذا الوضع طلبات حقيقية.'
                    : 'Demo preview: menu and branch data are for review only. Changes are temporary and reset on reload. This mode cannot receive real orders.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSecondaryContainer,
                ),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const _SupabaseSetupPage(),
                    ),
                  ),
                  icon: const Icon(Icons.cloud_outlined, size: 18),
                  label: Text(
                    isArabic ? 'إعداد قاعدة البيانات' : 'Database setup',
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _AdminOnlyMessage extends StatelessWidget {
  const _AdminOnlyMessage({required this.isArabic});
  final bool isArabic;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        isArabic
            ? 'هذه الصفحة متاحة لحسابات المسؤول فقط.'
            : 'This section is available to admin accounts only.',
      ),
    ),
  );
}

class _OrdersTab extends StatefulWidget {
  const _OrdersTab({required this.repository});
  final AdminRepository repository;

  @override
  State<_OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<_OrdersTab> {
  late Future<List<Map<String, dynamic>>> _future;
  final Map<String, String> _statusOverrides = {};

  @override
  void initState() {
    super.initState();
    _future = widget.repository.orders();
  }

  void _reload() => setState(() {
    _future = widget.repository.orders();
  });

  Future<void> _changeStatus(String id, String status) async {
    try {
      await widget.repository.setOrderStatus(id, status);
      if (!mounted) return;
      setState(() => _statusOverrides[id] = status);
      _reload();
    } catch (error) {
      if (mounted) _showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ErrorPanel(error: snapshot.error!, onRetry: _reload);
        }
        final orders = snapshot.data ?? [];
        if (orders.isEmpty) {
          final isDemo = widget.repository.isDemo;
          return _EmptyPanel(
            icon: Icons.receipt_long_outlined,
            title: isDemo
                ? 'No demo orders yet'
                : ar
                ? 'لا توجد طلبات محفوظة'
                : 'No saved orders yet',
            message: isDemo
                ? 'Place an order in customer checkout to see it here.'
                : ar
                ? 'إتمام الطلب في تطبيق العملاء ما زال تجريبيًا ولا يرسل الطلبات إلى قاعدة البيانات.'
                : 'Customer checkout is still a demo and does not submit orders to this database.',
            onRefresh: _reload,
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];
              final id = order['id'] as String;
              final status =
                  _statusOverrides[id] ??
                  (order['status'] as String?) ??
                  'pending';
              return Card(
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                  tilePadding: const EdgeInsetsDirectional.fromSTEB(
                    16,
                    8,
                    8,
                    8,
                  ),
                  title: Text(
                    '${order['order_number'] ?? id.substring(0, 8)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${order['customer_name'] ?? (ar ? 'عميل' : 'Customer')} · ${_orderTypeText(order, ar)}\n${_dateLabel(order['created_at'])} · ${SaudiFormatters.formatSar((order['total_sar'] as num?)?.toDouble() ?? 0, arabic: ar)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  trailing: DropdownButton<String>(
                    value: _statusesFor(order).contains(status)
                        ? status
                        : 'pending',
                    underline: const SizedBox.shrink(),
                    isDense: true,
                    borderRadius: BorderRadius.circular(16),
                    icon: const Icon(Icons.expand_more_rounded, size: 18),
                    selectedItemBuilder: (context) => _statusesFor(
                      order,
                    ).map((value) => _OrderStatusPill(status: value)).toList(),
                    items: _statusesFor(order)
                        .map(
                          (value) => DropdownMenuItem(
                            value: value,
                            child: Text(_statusLabel(value)),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null && value != status) {
                        _changeStatus(id, value);
                      }
                    },
                  ),
                  children: [
                    KitchenPrintButton(
                      order: order,
                      repository: widget.repository,
                    ),
                    FutureBuilder<List<Map<String, dynamic>>>(
                      future: widget.repository.orderItems(id),
                      builder: (context, itemSnapshot) {
                        if (itemSnapshot.hasError) {
                          return ListTile(
                            title: Text(_friendlyError(itemSnapshot.error!)),
                          );
                        }
                        if (!itemSnapshot.hasData) {
                          return const Padding(
                            padding: EdgeInsets.all(18),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        return Column(
                          children: [
                            if (order['branch_name'] != null)
                              ListTile(
                                dense: true,
                                leading: const Icon(Icons.storefront_outlined),
                                title: Text('Branch: ${order['branch_name']}'),
                                subtitle: order['branch_address'] == null
                                    ? null
                                    : Text('${order['branch_address']}'),
                              ),
                            if (order['delivery_details'] is Map)
                              _orderDetailsTile(order['delivery_details']),
                            if (order['payment_method'] != null)
                              ListTile(
                                dense: true,
                                leading: const Icon(Icons.payments_outlined),
                                title: const Text('Payment Method'),
                                subtitle: Text(
                                  order['payment_method'] as String,
                                ),
                              ),
                            if ((order['order_notes'] as String?)
                                    ?.trim()
                                    .isNotEmpty ==
                                true)
                              ListTile(
                                dense: true,
                                leading: const Icon(Icons.notes_rounded),
                                title: const Text('Order notes'),
                                subtitle: Text(order['order_notes'] as String),
                              ),
                            for (final item in itemSnapshot.data!)
                              ListTile(
                                dense: true,
                                title: Text(
                                  '${item['quantity']} × ${item['item_name_snapshot']}',
                                ),
                                subtitle: Text(
                                  '${item['selected_options'] ?? ''} ${item['instructions'] ?? ''}'
                                      .trim(),
                                ),
                                trailing: Text(
                                  SaudiFormatters.formatSar(
                                    (item['line_total_sar'] as num?)
                                            ?.toDouble() ??
                                        ((item['unit_price_sar'] as num?)
                                                    ?.toDouble() ??
                                                0) *
                                            ((item['quantity'] as num?) ?? 1),
                                    arabic: ar,
                                  ),
                                ),
                              ),
                            if (order['delivery_address'] != null &&
                                order['delivery_details'] is! Map)
                              ListTile(
                                dense: true,
                                leading: const Icon(Icons.location_on_outlined),
                                title: Text(
                                  '${ar ? 'العنوان' : 'Address'}: ${order['delivery_address']}',
                                ),
                              ),
                            ListTile(
                              dense: true,
                              title: Text(
                                ar
                                    ? 'ضريبة القيمة المضافة 15%'
                                    : 'VAT 15% (included)',
                              ),
                              trailing: Text(
                                SaudiFormatters.formatSar(
                                  (order['vat_sar'] as num?)?.toDouble() ??
                                      VatBreakdown.fromInclusiveTotal(
                                        (order['total_sar'] as num?)
                                                ?.toDouble() ??
                                            0,
                                      ).vat,
                                  arabic: ar,
                                ),
                              ),
                            ),
                            ListTile(
                              title: Text(
                                ar
                                    ? 'الإجمالي شامل الضريبة'
                                    : 'Total incl. VAT',
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              trailing: Text(
                                SaudiFormatters.formatSar(
                                  (order['total_sar'] as num?)?.toDouble() ?? 0,
                                  arabic: ar,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ReservationsTab extends StatefulWidget {
  const _ReservationsTab({required this.repository});
  final AdminRepository repository;

  @override
  State<_ReservationsTab> createState() => _ReservationsTabState();
}

class _ReservationsTabState extends State<_ReservationsTab> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.reservations();
  }

  void _reload() => setState(() {
    _future = widget.repository.reservations();
  });

  Future<void> _setStatus(String id, String status) async {
    try {
      await widget.repository.setReservationStatus(id, status);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not update the reservation: ${_friendlyError(error)}',
            ),
          ),
        );
      }
    }
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final branches = context.watch<BranchProvider>().branches;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ErrorPanel(error: snapshot.error!, onRetry: _reload);
        }
        final reservations = snapshot.data ?? const [];
        if (reservations.isEmpty) {
          return _EmptyPanel(
            icon: Icons.event_busy_rounded,
            title: 'No reservations yet',
            message: widget.repository.isDemo
                ? 'Customer bookings will appear here for this app session.'
                : 'Upcoming customer bookings will appear here.',
            onRefresh: _reload,
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: reservations.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final reservation = Reservation.fromMap(reservations[index]);
              final id = reservation.id;
              final status = reservation.status;
              final guests = reservation.guests.toString();
              final date = _reservationDate(
                reservations[index]['date'] ??
                    reservations[index]['reservation_date'],
              );
              final time = _reservationTime(reservation.time);
              final familySection = reservation.isFamilySection;
              final branchName = branches
                  .where((branch) => branch.id == reservation.branchId)
                  .map((branch) => branch.localizedName(false))
                  .firstOrNull;
              final details = [
                if (reservation.customerName.isNotEmpty)
                  reservation.customerName,
                if (reservation.customerPhone.isNotEmpty)
                  reservation.customerPhone,
                if (branchName != null) branchName,
                if (reservation.reservationNumber.isNotEmpty)
                  reservation.reservationNumber,
              ];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            backgroundColor: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            foregroundColor: Theme.of(
                              context,
                            ).colorScheme.primary,
                            child: const Icon(Icons.event_seat_rounded),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$guests guests',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '$date · $time',
                                  style: Theme.of(context).textTheme.bodyMedium,
                                ),
                                for (final detail in details) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    detail,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          _ReservationStatusBadge(status: status),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Chip(
                            avatar: Icon(
                              familySection
                                  ? Icons.family_restroom_rounded
                                  : Icons.table_restaurant_rounded,
                              size: 17,
                            ),
                            label: Text(
                              familySection
                                  ? 'Family Section · Privacy'
                                  : 'Standard seating',
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          Chip(
                            avatar: const Icon(
                              Icons.event_seat_outlined,
                              size: 17,
                            ),
                            label: Text(
                              reservation.tableNumber == null
                                  ? 'Restaurant picks the table'
                                  : 'Table ${reservation.tableNumber}',
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: _reservationStatuses.contains(status)
                            ? status
                            : 'pending',
                        decoration: const InputDecoration(
                          labelText: 'Update reservation status',
                          prefixIcon: Icon(Icons.sync_rounded),
                        ),
                        items: _reservationStatuses
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: Text(_statusLabel(value)),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null && value != status) {
                            _setStatus(id, value);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

const _reservationStatuses = [
  'pending',
  'confirmed',
  'completed',
  'no_show',
  'cancelled',
];

class _OrderStatusPill extends StatelessWidget {
  const _OrderStatusPill({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final Color color = switch (status) {
      'completed' || 'ready' || 'out_for_delivery' => AppColors.success,
      'cancelled' => Theme.of(context).colorScheme.error,
      'confirmed' || 'preparing' => AppColors.primary,
      _ => AppColors.warning,
    };
    return Container(
      alignment: AlignmentDirectional.center,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _ReservationStatusBadge extends StatelessWidget {
  const _ReservationStatusBadge({required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final color = status == 'confirmed'
        ? AppColors.success
        : status == 'cancelled'
        ? Theme.of(context).colorScheme.error
        : AppColors.secondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

String _reservationDate(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (date == null) return 'Date not set';
  return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}

String _reservationTime(dynamic value) {
  final parts = (value?.toString() ?? '').split(':');
  if (parts.length < 2) return 'Time not set';
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null) return value.toString();
  final suffix = hour >= 12 ? 'PM' : 'AM';
  final hour12 = hour % 12 == 0 ? 12 : hour % 12;
  return '$hour12:${minute.toString().padLeft(2, '0')} $suffix';
}

const _statuses = [
  'pending',
  'confirmed',
  'preparing',
  'ready',
  'out_for_delivery',
  'completed',
  'cancelled',
];

/// The statuses staff can pick for an order. "Out for delivery" is only for
/// delivery orders.
List<String> _statusesFor(Map<String, dynamic> order) => [
  for (final status in _statuses)
    if (status != 'out_for_delivery' || order['fulfillment_type'] == 'Delivery')
      status,
];

/// The order type for the Orders list, with the table for dine-in orders,
/// such as "Dine-in · Table 5".
String _orderTypeText(Map<String, dynamic> order, bool arabic) {
  final type = order['fulfillment_type']?.toString() ?? '';
  final details = order['delivery_details'];
  final table = int.tryParse(
    (details is Map ? details['table_number'] : null)?.toString() ??
        order['table_number']?.toString() ??
        '',
  );
  if (table == null) return type;
  return [
    if (type.isNotEmpty) type,
    arabic ? 'طاولة $table' : 'Table $table',
  ].join(' · ');
}

Widget _orderDetailsTile(dynamic rawDetails) {
  final details = Map<String, dynamic>.from(rawDetails as Map)
    ..remove('table_id');
  final labels = <String, String>{
    'method': 'Order type',
    'address': 'Address',
    'area': 'Area',
    'car_type': 'Car type',
    'car_color': 'Car color',
    'license_plate': 'License plate',
    'pickup_location': 'Pickup location',
    'table_number': 'Table',
  };
  final summary = details.entries
      .where((entry) => entry.value?.toString().trim().isNotEmpty == true)
      .map((entry) => '${labels[entry.key] ?? entry.key}: ${entry.value}')
      .join(' · ');
  if (summary.isEmpty) return const SizedBox.shrink();
  return ListTile(
    dense: true,
    leading: const Icon(Icons.local_shipping_outlined),
    title: Text(
      details['method'] == 'Dine-in'
          ? 'Dine-in details'
          : 'Delivery / pickup details',
    ),
    subtitle: Text(summary),
  );
}

String _statusLabel(String status) {
  if (status.isEmpty) return status;
  if (status == 'no_show') return 'No-show';
  if (status == 'out_for_delivery') return 'Out for delivery';
  return status[0].toUpperCase() + status.substring(1);
}

String _dateLabel(dynamic value) {
  final parsed = DateTime.tryParse(value?.toString() ?? '');
  return parsed?.toLocal().toString().substring(0, 16) ?? '';
}

class _MenuTab extends StatefulWidget {
  const _MenuTab({required this.repository});
  final AdminRepository repository;

  @override
  State<_MenuTab> createState() => _MenuTabState();
}

class _MenuTabState extends State<_MenuTab> {
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _categories = [];
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.repository.menuItems(),
        widget.repository.categories(),
      ]);
      if (mounted) {
        setState(() {
          _items = results[0];
          _categories = results[1];
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error;
          _loading = false;
        });
      }
    }
  }

  Future<void> _edit({Map<String, dynamic>? item}) async {
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _MenuItemDialog(
        item: item,
        categories: _categories,
        isDemo: widget.repository.isDemo,
      ),
    );
    if (values == null) return;
    if (!mounted) return;
    final selectedImageBytes =
        values.remove('_selected_image_bytes') as Uint8List?;
    if (selectedImageBytes != null) {
      if (widget.repository.isDemo) {
        values['_image_bytes'] = selectedImageBytes;
      } else {
        // This project has no Storage bucket configured yet, so a picked file
        // must not be saved as a local path that other customers cannot read.
        values['image_url'] = item?['image_url'];
      }
    }
    final catalog = context.read<CatalogProvider>();
    try {
      await widget.repository.saveMenuItem(values, id: item?['id'] as String?);
      await catalog.load();
      await _load();
      if (selectedImageBytes != null && !widget.repository.isDemo && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'The menu item was saved, but gallery images need Supabase Storage before they can be shared with customers.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) _showError(context, error);
    }
  }

  Future<void> _options(Map<String, dynamic> item) async {
    await showDialog<void>(
      context: context,
      builder: (_) =>
          _ItemOptionsDialog(repository: widget.repository, item: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return _ErrorPanel(error: _error!, onRetry: _load);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  ar ? 'أصناف القائمة' : 'Menu items',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              FilledButton.icon(
                onPressed: () => _edit(),
                icon: const Icon(Icons.add_rounded),
                label: Text(ar ? 'إضافة' : 'Add'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _items.isEmpty
              ? _EmptyPanel(
                  icon: Icons.restaurant_menu_rounded,
                  title: ar ? 'القائمة فارغة' : 'Menu is empty',
                  message: ar
                      ? 'أضف أول صنف أو شغّل بيانات الفئات من ملف SQL.'
                      : 'Add your first item or seed the categories using the SQL setup.',
                  onRefresh: _load,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final item = _items[index];
                      final category = _categoryById(
                        _categories,
                        item['category_id'],
                      );
                      final name = _localized(item, 'name', ar);
                      final available = item['is_available'] == true;
                      return Card(
                        child: ListTile(
                          leading: _MenuThumb(
                            url: item['image_url'] as String?,
                            bytes: item['_image_bytes'] as Uint8List?,
                          ),
                          title: Text(name),
                          subtitle: Text(
                            '${category == null ? '' : _localized(category, 'name', ar)} · ${SaudiFormatters.formatSarSigned((item['price_sar'] as num?)?.toDouble() ?? 0, arabic: ar)}',
                          ),
                          isThreeLine:
                              item['allergen_codes'] is List &&
                              (item['allergen_codes'] as List).isNotEmpty,
                          trailing: Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Switch(
                                value: available,
                                onChanged: (value) async {
                                  final catalog = context
                                      .read<CatalogProvider>();
                                  try {
                                    await widget.repository.setMenuAvailability(
                                      item['id'] as String,
                                      value,
                                    );
                                    await catalog.load();
                                    await _load();
                                  } catch (error) {
                                    if (context.mounted) {
                                      _showError(context, error);
                                    }
                                  }
                                },
                              ),
                              PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'edit') _edit(item: item);
                                  if (value == 'options') _options(item);
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text(ar ? 'تعديل' : 'Edit'),
                                  ),
                                  PopupMenuItem(
                                    value: 'options',
                                    child: Text(
                                      ar ? 'خيارات الصنف' : 'Item options',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          onTap: () => _edit(item: item),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

String _localized(Map<String, dynamic> row, String field, bool ar) {
  final languageSuffix = ar ? 'ar' : 'en';
  final localized = row['${field}_$languageSuffix']?.toString();
  return localized?.isNotEmpty == true
      ? localized!
      : (row['${field}_en']?.toString() ?? '');
}

Map<String, dynamic>? _categoryById(
  List<Map<String, dynamic>> categories,
  dynamic id,
) {
  for (final category in categories) {
    if (category['id'] == id) return category;
  }
  return null;
}

class _MenuThumb extends StatelessWidget {
  const _MenuThumb({required this.url, this.bytes});
  final String? url;
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    if (bytes != null && bytes!.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.memory(bytes!, width: 52, height: 52, fit: BoxFit.cover),
      );
    }
    if (url == null || url!.isEmpty) {
      return const CircleAvatar(child: Icon(Icons.restaurant_rounded));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: FoodItemImage(
        assetPath: url!.startsWith('assets/') ? url! : '',
        networkUrl: url!.startsWith('assets/') ? null : url,
        width: 52,
        height: 52,
        fit: BoxFit.cover,
      ),
    );
  }
}

class _MenuItemDialog extends StatefulWidget {
  const _MenuItemDialog({
    required this.item,
    required this.categories,
    required this.isDemo,
  });
  final Map<String, dynamic>? item;
  final List<Map<String, dynamic>> categories;
  final bool isDemo;

  @override
  State<_MenuItemDialog> createState() => _MenuItemDialogState();
}

class _MenuItemDialogState extends State<_MenuItemDialog> {
  final ImagePicker _imagePicker = ImagePicker();
  late final _nameEn = TextEditingController(
    text: widget.item?['name_en']?.toString(),
  );
  late final _nameAr = TextEditingController(
    text: widget.item?['name_ar']?.toString(),
  );
  late final _descriptionEn = TextEditingController(
    text: widget.item?['description_en']?.toString(),
  );
  late final _descriptionAr = TextEditingController(
    text: widget.item?['description_ar']?.toString(),
  );
  late final _price = TextEditingController(
    text: widget.item?['price_sar']?.toString(),
  );
  late final _originalPrice = TextEditingController(
    text: widget.item?['original_price_sar']?.toString(),
  );
  late final _allergens = TextEditingController(
    text: (widget.item?['allergen_codes'] as List?)?.join(', '),
  );
  String? _existingImageUrl;
  Uint8List? _selectedImageBytes;
  String? _categoryId;
  bool _available = true;
  bool _featured = false;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.item?['category_id'] as String?;
    _available = widget.item?['is_available'] as bool? ?? true;
    _featured = widget.item?['is_featured'] as bool? ?? false;
    _existingImageUrl = widget.item?['image_url']?.toString();
    _selectedImageBytes = widget.item?['_image_bytes'] as Uint8List?;
  }

  Future<void> _pickImage() async {
    try {
      final selected = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
      if (selected == null) return;
      final bytes = await selected.readAsBytes();
      if (!mounted) return;
      setState(() {
        _selectedImageBytes = bytes;
        _existingImageUrl = null;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the photo library.')),
      );
    }
  }

  Widget _imagePickerTile() {
    final imageUrl = _existingImageUrl;
    final imageBytes = _selectedImageBytes;
    final isBundledAsset = imageUrl?.startsWith('assets/') ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _pickImage,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 76,
                    height: 76,
                    child: imageBytes != null && imageBytes.isNotEmpty
                        ? Image.memory(imageBytes, fit: BoxFit.cover)
                        : imageUrl?.isNotEmpty == true
                        ? FoodItemImage(
                            assetPath: isBundledAsset ? imageUrl! : '',
                            networkUrl: isBundledAsset ? null : imageUrl,
                            width: 76,
                            height: 76,
                            fit: BoxFit.cover,
                          )
                        : Container(
                            color: Theme.of(
                              context,
                            ).colorScheme.primaryContainer,
                            child: Icon(
                              Icons.add_photo_alternate_outlined,
                              color: Theme.of(
                                context,
                              ).colorScheme.onPrimaryContainer,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        imageBytes != null ? 'Image selected' : 'Menu image',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        imageBytes != null
                            ? 'Tap to choose a different image.'
                            : 'Tap to choose a photo from your gallery.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (!widget.isDemo) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Gallery photos need Supabase Storage to be shared with customers.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.photo_library_outlined),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    for (final c in [
      _nameEn,
      _nameAr,
      _descriptionEn,
      _descriptionAr,
      _price,
      _originalPrice,
      _allergens,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    return AlertDialog(
      title: Text(
        widget.item == null
            ? (ar ? 'إضافة صنف' : 'Add menu item')
            : (ar ? 'تعديل الصنف' : 'Edit menu item'),
      ),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _formField(_nameEn, 'Name (English)', 'الاسم بالإنجليزية'),
              _formField(_nameAr, 'Name (Arabic)', 'الاسم بالعربية'),
              _formField(
                _descriptionEn,
                'Description (English)',
                'الوصف بالإنجليزية',
                maxLines: 2,
              ),
              _formField(
                _descriptionAr,
                'Description (Arabic)',
                'الوصف بالعربية',
                maxLines: 2,
              ),
              DropdownButtonFormField<String>(
                initialValue:
                    widget.categories.any((row) => row['id'] == _categoryId)
                    ? _categoryId
                    : null,
                decoration: InputDecoration(
                  labelText: ar ? 'الفئة' : 'Category',
                ),
                items: widget.categories
                    .map(
                      (row) => DropdownMenuItem<String>(
                        value: row['id'] as String,
                        child: Text(_localized(row, 'name', ar)),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _categoryId = value),
              ),
              _formField(
                _price,
                'Price incl. VAT (SAR)',
                'السعر شامل الضريبة (ر.س)',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              _formField(
                _originalPrice,
                'Price before deal (SAR, optional)',
                'السعر قبل العرض (ر.س، اختياري)',
                helperText: ar
                    ? 'أدخل سعرًا أعلى ليظهر الطبق في العروض السريعة.'
                    : 'Enter a higher price to show the dish in Flash Deals.',
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              _imagePickerTile(),
              _formField(
                _allergens,
                'Allergens (comma separated)',
                'مسببات الحساسية (افصل بفواصل)',
              ),
              SwitchListTile(
                title: Text(ar ? 'متاح للطلب' : 'Available to order'),
                value: _available,
                onChanged: (v) => setState(() => _available = v),
              ),
              SwitchListTile(
                title: Text(ar ? 'طبق مميز' : 'Featured dish'),
                value: _featured,
                onChanged: (v) => setState(() => _featured = v),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(ar ? 'إلغاء' : 'Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final parsedPrice = double.tryParse(_price.text.trim());
            final originalText = _originalPrice.text.trim();
            final parsedOriginal = originalText.isEmpty
                ? null
                : double.tryParse(originalText);
            if (_nameEn.text.trim().isEmpty ||
                parsedPrice == null ||
                _categoryId == null ||
                (originalText.isNotEmpty && parsedOriginal == null)) {
              return;
            }
            // A price before the deal only counts when it is higher.
            final originalPrice =
                parsedOriginal != null && parsedOriginal > parsedPrice
                ? parsedOriginal
                : null;
            Navigator.pop(context, {
              'category_id': _categoryId,
              'name_en': _nameEn.text.trim(),
              'name_ar': _nameAr.text.trim(),
              'description_en': _descriptionEn.text.trim(),
              'description_ar': _descriptionAr.text.trim(),
              'price_sar': parsedPrice,
              // Sent only when the database has the column (see
              // AdminRepository.menuItems) or a deal price is set.
              if (originalPrice != null ||
                  (widget.item?.containsKey('original_price_sar') ?? false))
                'original_price_sar': originalPrice,
              'image_url': _existingImageUrl,
              '_selected_image_bytes': _selectedImageBytes,
              'allergen_codes': _allergens.text
                  .split(',')
                  .map((v) => v.trim())
                  .where((v) => v.isNotEmpty)
                  .toList(),
              'is_available': _available,
              'is_featured': _featured,
            });
          },
          child: Text(ar ? 'حفظ' : 'Save'),
        ),
      ],
    );
  }

  Widget _formField(
    TextEditingController c,
    String en,
    String arabic, {
    int maxLines = 1,
    TextInputType? keyboardType,
    String? helperText,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: context.l10n.isArabic ? arabic : en,
        helperText: helperText,
        helperMaxLines: 3,
      ),
    ),
  );
}

class _ItemOptionsDialog extends StatefulWidget {
  const _ItemOptionsDialog({required this.repository, required this.item});
  final AdminRepository repository;
  final Map<String, dynamic> item;

  @override
  State<_ItemOptionsDialog> createState() => _ItemOptionsDialogState();
}

class _ItemOptionsDialogState extends State<_ItemOptionsDialog> {
  late Future<List<Map<String, dynamic>>> _future = widget.repository
      .optionGroups(widget.item['id'] as String);

  Future<void> _reload() async {
    setState(() {
      _future = widget.repository.optionGroups(widget.item['id'] as String);
    });
    await _future;
  }

  Future<void> _addGroup() async {
    final nameEn = TextEditingController();
    final nameAr = TextEditingController();
    var required = false;
    var selectionType = 'single';
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            context.l10n.isArabic ? 'مجموعة خيارات جديدة' : 'New option group',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameEn,
                decoration: const InputDecoration(labelText: 'Name (English)'),
              ),
              TextField(
                controller: nameAr,
                decoration: const InputDecoration(labelText: 'Name (Arabic)'),
              ),
              DropdownButtonFormField<String>(
                initialValue: selectionType,
                decoration: InputDecoration(
                  labelText: context.l10n.isArabic
                      ? 'نوع الاختيار'
                      : 'Selection type',
                ),
                items: [
                  DropdownMenuItem(
                    value: 'single',
                    child: Text(
                      context.l10n.isArabic ? 'اختيار واحد' : 'Choose one',
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'multiple',
                    child: Text(
                      context.l10n.isArabic
                          ? 'اختيارات متعددة'
                          : 'Choose multiple',
                    ),
                  ),
                ],
                onChanged: (value) =>
                    setDialogState(() => selectionType = value ?? 'single'),
              ),
              SwitchListTile(
                title: Text(context.l10n.isArabic ? 'إلزامي' : 'Required'),
                value: required,
                onChanged: (v) => setDialogState(() => required = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.isArabic ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, {
                'name_en': nameEn.text.trim(),
                'name_ar': nameAr.text.trim(),
                'selection_type': selectionType,
                'min_selections': required ? 1 : 0,
                'max_selections': selectionType == 'single' ? 1 : 5,
                'is_required': required,
                'is_active': true,
              }),
              child: Text(context.l10n.isArabic ? 'إنشاء' : 'Create'),
            ),
          ],
        ),
      ),
    );
    _disposeAfterDialog([nameEn, nameAr]);
    if (result == null || (result['name_en'] as String).isEmpty) return;
    try {
      await widget.repository.addOptionGroup(
        widget.item['id'] as String,
        result,
      );
      await _reload();
    } catch (error) {
      if (mounted) _showError(context, error);
    }
  }

  Future<void> _addChoice(String groupId) async {
    final en = TextEditingController();
    final ar = TextEditingController();
    final price = TextEditingController(text: '0');
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          context.l10n.isArabic ? 'إضافة اختيار' : 'Add option choice',
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: en,
              decoration: const InputDecoration(labelText: 'Label (English)'),
            ),
            TextField(
              controller: ar,
              decoration: const InputDecoration(labelText: 'Label (Arabic)'),
            ),
            TextField(
              controller: price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Extra price (SAR)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.isArabic ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              'label_en': en.text.trim(),
              'label_ar': ar.text.trim(),
              'price_delta_sar': double.tryParse(price.text) ?? 0,
              'is_available': true,
            }),
            child: Text(context.l10n.isArabic ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    );
    _disposeAfterDialog([en, ar, price]);
    if (values == null || (values['label_en'] as String).isEmpty) return;
    try {
      await widget.repository.addOptionChoice(groupId, values);
      await _reload();
    } catch (error) {
      if (mounted) _showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    return AlertDialog(
      title: Text(
        '${ar ? 'خيارات' : 'Options'} · ${_localized(widget.item, 'name', ar)}',
      ),
      content: SizedBox(
        width: 520,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.hasError) return Text(_friendlyError(snapshot.error!));
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.data!.isEmpty) {
              return Text(
                ar
                    ? 'لا توجد مجموعات خيارات بعد.'
                    : 'No option groups yet. Add pasta types, sauces, or extras.',
              );
            }
            return ListView(
              shrinkWrap: true,
              children: [
                for (final group in snapshot.data!)
                  ExpansionTile(
                    title: Text(_localized(group, 'name', ar)),
                    subtitle: Text(
                      group['is_required'] == true
                          ? (ar ? 'مطلوب' : 'Required')
                          : (ar ? 'اختياري' : 'Optional'),
                    ),
                    trailing: IconButton(
                      onPressed: () => _addChoice(group['id'] as String),
                      icon: const Icon(Icons.add_circle_outline),
                      tooltip: ar ? 'إضافة اختيار' : 'Add choice',
                    ),
                    children: [
                      for (final raw
                          in (group['option_choices'] as List? ?? []))
                        ListTile(
                          dense: true,
                          title: Text(
                            _localized(
                              Map<String, dynamic>.from(raw as Map),
                              'label',
                              ar,
                            ),
                          ),
                          trailing: Text(
                            SaudiFormatters.formatSarSigned(
                              (raw['price_delta_sar'] as num?)?.toDouble() ?? 0,
                              arabic: ar,
                            ),
                          ),
                        ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _addGroup,
          icon: const Icon(Icons.add),
          label: Text(ar ? 'مجموعة' : 'Add group'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(ar ? 'إغلاق' : 'Close'),
        ),
      ],
    );
  }
}

class _BranchesTab extends StatefulWidget {
  const _BranchesTab({required this.repository});
  final AdminRepository repository;

  @override
  State<_BranchesTab> createState() => _BranchesTabState();
}

class _BranchesTabState extends State<_BranchesTab> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.repository.branches();
  }

  void _reload() => setState(() {
    _future = widget.repository.branches();
  });

  Future<void> _edit(Map<String, dynamic> branch) async {
    final fields = <String, TextEditingController>{
      'name_en': TextEditingController(text: branch['name_en']?.toString()),
      'name_ar': TextEditingController(text: branch['name_ar']?.toString()),
      'address_en': TextEditingController(
        text: branch['address_en']?.toString(),
      ),
      'address_ar': TextEditingController(
        text: branch['address_ar']?.toString(),
      ),
      'phone': TextEditingController(text: branch['phone']?.toString()),
      'whatsapp_number': TextEditingController(
        text: branch['whatsapp_number']?.toString(),
      ),
      'map_query': TextEditingController(text: branch['map_query']?.toString()),
      'opening_hours_en': TextEditingController(
        text: branch['opening_hours_en']?.toString(),
      ),
      'opening_hours_ar': TextEditingController(
        text: branch['opening_hours_ar']?.toString(),
      ),
    };
    var active = branch['is_active'] == true;
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(context.l10n.isArabic ? 'تعديل الفرع' : 'Edit branch'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final entry in fields.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TextField(
                        controller: entry.value,
                        decoration: InputDecoration(
                          labelText: _branchFieldLabel(
                            entry.key,
                            context.l10n.isArabic,
                          ),
                        ),
                      ),
                    ),
                  SwitchListTile(
                    title: Text(
                      context.l10n.isArabic ? 'فرع نشط' : 'Branch active',
                    ),
                    value: active,
                    onChanged: (v) => setDialogState(() => active = v),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.isArabic ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, {
                ...fields.map((key, value) => MapEntry(key, value.text.trim())),
                'is_active': active,
              }),
              child: Text(context.l10n.isArabic ? 'حفظ' : 'Save'),
            ),
          ],
        ),
      ),
    );
    _disposeAfterDialog(fields.values);
    if (values == null) return;
    if (!mounted) return;
    final branchProvider = context.read<BranchProvider>();
    try {
      await widget.repository.updateBranch(branch['id'] as String, values);
      await branchProvider.load();
      _reload();
    } catch (error) {
      if (mounted) _showError(context, error);
    }
  }

  Future<void> _editHours(Map<String, dynamic> branch) async {
    final ar = context.l10n.isArabic;
    final choice = await BranchHoursDialog.show(
      context,
      branchName: _localized(branch, 'name', ar),
      weeklyHours: WeeklyHours.fromJson(branch['weekly_hours']),
      ordersPaused: branch['orders_paused'] == true,
    );
    if (choice == null || !mounted) return;
    final branchProvider = context.read<BranchProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final saved = context.l10n.text('Ordering hours saved.');
    try {
      await widget.repository.updateBranch(
        branch['id'] as String,
        choice.toUpdate(),
      );
      if (widget.repository.isDemo) {
        final id = branch['id'] as String;
        final current = branchProvider.branches
            .where((candidate) => candidate.id == id)
            .firstOrNull;
        if (current != null) {
          branchProvider.replaceBranch(
            current.withOrderingHours(
              weeklyHours: choice.weeklyHours,
              ordersPaused: choice.ordersPaused,
            ),
          );
        }
      } else {
        await branchProvider.load();
      }
      messenger.showSnackBar(SnackBar(content: Text(saved)));
      _reload();
    } catch (error) {
      if (mounted) _showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ErrorPanel(error: snapshot.error!, onRetry: _reload);
        }
        final branches = snapshot.data ?? [];
        if (branches.isEmpty) {
          return _EmptyPanel(
            icon: Icons.storefront_outlined,
            title: ar ? 'لا توجد فروع' : 'No branches',
            message: ar
                ? 'أضف الفروع في قاعدة البيانات أولاً.'
                : 'Add branches to the database first.',
            onRefresh: _reload,
          );
        }
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: branches.length,
            itemBuilder: (context, index) {
              final branch = branches[index];
              final hours =
                  branch[ar ? 'opening_hours_ar' : 'opening_hours_en'] ?? '';
              return Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: CircleAvatar(
                        child: Icon(
                          branch['is_active'] == true
                              ? Icons.storefront_rounded
                              : Icons.store_outlined,
                        ),
                      ),
                      title: Text(_localized(branch, 'name', ar)),
                      subtitle: Text(
                        '${_localized(branch, 'address', ar)}\n${branch['phone'] ?? ''} · $hours',
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        onPressed: () => _edit(branch),
                        icon: const Icon(Icons.edit_outlined),
                        tooltip: ar ? 'تعديل' : 'Edit',
                      ),
                      onTap: () => _edit(branch),
                    ),
                    BranchOrderingHoursTile(
                      branch: branch,
                      onTap: () => _editHours(branch),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}

String _branchFieldLabel(String key, bool ar) {
  final en =
      const {
        'name_en': 'Name (English)',
        'name_ar': 'Name (Arabic)',
        'address_en': 'Address (English)',
        'address_ar': 'Address (Arabic)',
        'phone': 'Phone',
        'whatsapp_number': 'WhatsApp number',
        'map_query': 'Google Maps link or address',
        'opening_hours_en': 'Hours (English)',
        'opening_hours_ar': 'Hours (Arabic)',
      }[key] ??
      key;
  final arabic =
      const {
        'name_en': 'الاسم بالإنجليزية',
        'name_ar': 'الاسم بالعربية',
        'address_en': 'العنوان بالإنجليزية',
        'address_ar': 'العنوان بالعربية',
        'phone': 'الهاتف',
        'whatsapp_number': 'رقم واتساب',
        'map_query': 'رابط خرائط جوجل أو العنوان',
        'opening_hours_en': 'ساعات العمل بالإنجليزية',
        'opening_hours_ar': 'ساعات العمل بالعربية',
      }[key] ??
      en;
  return ar ? arabic : en;
}

/// Admin -> Contact & VAT: the WhatsApp number, social links and VAT
/// registration number customers see on the Profile tab and at checkout.
class _ContactSettingsTab extends StatefulWidget {
  const _ContactSettingsTab({required this.repository});
  final AdminRepository repository;

  @override
  State<_ContactSettingsTab> createState() => _ContactSettingsTabState();
}

class _DeliveryAppRow {
  _DeliveryAppRow(DeliveryAppLink app)
    : name = TextEditingController(text: app.name),
      url = TextEditingController(text: app.url),
      enabled = app.enabled;

  final TextEditingController name;
  final TextEditingController url;
  bool enabled;

  DeliveryAppLink toLink() =>
      DeliveryAppLink(name: name.text, url: url.text, enabled: enabled);

  void dispose() {
    name.dispose();
    url.dispose();
  }
}

class _ContactSettingsTabState extends State<_ContactSettingsTab> {
  final _formKey = GlobalKey<FormState>();
  final List<_DeliveryAppRow> _apps = [];
  bool _deliveryAppsSupported = true;
  final _whatsapp = TextEditingController();
  final _instagram = TextEditingController();
  final _snapchat = TextEditingController();
  final _tiktok = TextEditingController();
  final _vatNumber = TextEditingController();
  late Future<Map<String, dynamic>?> _future;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = widget.repository.restaurantInfo().then((row) {
      if (row != null) _fill(RestaurantInfo.fromMap(row));
      return row;
    });
  }

  void _reload() => setState(() {
    _load();
  });

  void _fill(RestaurantInfo info) {
    _whatsapp.text = info.whatsappNumber.isEmpty
        ? ''
        : '+${info.whatsappNumber}';
    _instagram.text = info.instagramUrl;
    _snapchat.text = info.snapchatUrl;
    _tiktok.text = info.tiktokUrl;
    _vatNumber.text = info.vatNumber;
    _disposeLater(List.of(_apps));
    _apps
      ..clear()
      ..addAll(info.deliveryApps.map(_DeliveryAppRow.new));
    _deliveryAppsSupported = info.deliveryAppsSupported;
  }

  /// Fields may still use these controllers until the next frame.
  void _disposeLater(List<_DeliveryAppRow> rows) {
    if (rows.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final row in rows) {
        row.dispose();
      }
    });
  }

  @override
  void dispose() {
    for (final controller in [
      _whatsapp,
      _instagram,
      _snapchat,
      _tiktok,
      _vatNumber,
    ]) {
      controller.dispose();
    }
    for (final row in _apps) {
      row.dispose();
    }
    super.dispose();
  }

  String? _validateAppName(String? value, bool ar) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return ar ? 'مطلوب' : 'Required';
    if (text.length > DeliveryAppLink.maxNameLength) {
      return ar
          ? 'الاسم أطول من ${DeliveryAppLink.maxNameLength} حرفًا.'
          : 'Keep the name under ${DeliveryAppLink.maxNameLength} letters.';
    }
    return null;
  }

  String? _validateAppLink(String? value, bool ar) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return ar ? 'مطلوب' : 'Required';
    return _validateLink(text, ar);
  }

  List<Widget> _deliveryAppFields(BuildContext context, bool ar) {
    final textTheme = Theme.of(context).textTheme;
    return [
      const SizedBox(height: 8),
      Text(
        ar ? 'تطبيقات التوصيل' : 'Delivery apps',
        style: textTheme.titleSmall,
      ),
      const SizedBox(height: 4),
      Text(
        _deliveryAppsSupported
            ? (ar
                  ? 'تظهر في الصفحة الرئيسية زر لكل تطبيق مفعّل. ضع الرابط الكامل لصفحة المطعم داخل التطبيق.'
                  : 'Home shows a button for each app that is on. Use the full link to the restaurant\'s page in the app.')
            : (ar
                  ? 'شغّل ملف الطاولات وتطبيقات التوصيل في قاعدة البيانات لإضافة تطبيقات التوصيل (راجع supabase/README.md).'
                  : 'Run the tables and delivery apps migration on the database to add delivery apps (see supabase/README.md).'),
        style: textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      if (_deliveryAppsSupported) ...[
        for (final (index, app) in _apps.indexed)
          Card(
            key: ObjectKey(app),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 4, 4),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: app.name,
                          autovalidateMode: AutovalidateMode.onUserInteraction,
                          decoration: InputDecoration(
                            labelText: ar ? 'اسم التطبيق' : 'App name',
                            hintText: ar ? 'مثل جاهز' : 'Such as Jahez',
                          ),
                          validator: (v) => _validateAppName(v, ar),
                        ),
                      ),
                      IconButton(
                        tooltip: ar ? 'إزالة التطبيق' : 'Remove app',
                        onPressed: () => setState(() {
                          _disposeLater([_apps.removeAt(index)]);
                        }),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: TextFormField(
                      controller: app.url,
                      keyboardType: TextInputType.url,
                      textDirection: TextDirection.ltr,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      decoration: InputDecoration(
                        labelText: ar
                            ? 'رابط المطعم في التطبيق'
                            : 'Restaurant link in the app',
                        hintText: 'https://...',
                        hintTextDirection: TextDirection.ltr,
                      ),
                      validator: (v) => _validateAppLink(v, ar),
                    ),
                  ),
                  SwitchListTile.adaptive(
                    contentPadding: const EdgeInsetsDirectional.only(end: 8),
                    value: app.enabled,
                    onChanged: (value) => setState(() => app.enabled = value),
                    title: Text(ar ? 'يظهر في الرئيسية' : 'Shown on Home'),
                  ),
                ],
              ),
            ),
          ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: _apps.length >= DeliveryAppLink.maxApps
                ? null
                : () => setState(() {
                    _apps.add(
                      _DeliveryAppRow(const DeliveryAppLink(name: '', url: '')),
                    );
                  }),
            icon: const Icon(Icons.add_rounded),
            label: Text(ar ? 'إضافة تطبيق توصيل' : 'Add a delivery app'),
          ),
        ),
      ],
      const SizedBox(height: 8),
    ];
  }

  String? _validateWhatsapp(String? value, bool ar) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    return RestaurantInfo.normalizeWhatsappNumber(text) == null
        ? (ar
              ? 'أدخل رقم جوال سعودي مثل ‎+966 5X XXX XXXX'
              : 'Enter a Saudi mobile number like +966 5X XXX XXXX.')
        : null;
  }

  String? _validateLink(String? value, bool ar) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    return RestaurantInfo.httpsLink(text) == null
        ? (ar
              ? 'أدخل رابطًا كاملًا يبدأ بـ https://'
              : 'Enter a full link that starts with https://')
        : null;
  }

  String? _validateVat(String? value, bool ar) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    return RestaurantInfo.isValidVatNumber(text)
        ? null
        : (ar
              ? 'الرقم الضريبي 15 رقمًا يبدأ وينتهي بالرقم 3.'
              : 'The VAT number is 15 digits that start and end with 3.');
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final info = RestaurantInfo(
      whatsappNumber:
          RestaurantInfo.normalizeWhatsappNumber(_whatsapp.text.trim()) ?? '',
      instagramUrl: _instagram.text.trim(),
      snapchatUrl: _snapchat.text.trim(),
      tiktokUrl: _tiktok.text.trim(),
      vatNumber: _vatNumber.text.trim(),
      deliveryApps: [for (final app in _apps) app.toLink()],
      deliveryAppsSupported: _deliveryAppsSupported,
    );
    final infoProvider = context.read<RestaurantInfoProvider?>();
    final messenger = ScaffoldMessenger.of(context);
    final ar = context.l10n.isArabic;
    setState(() => _saving = true);
    try {
      await widget.repository.saveRestaurantInfo(info);
      await infoProvider?.load();
      _fill(info);
      messenger.showSnackBar(
        SnackBar(content: Text(ar ? 'تم حفظ بيانات التواصل.' : 'Saved.')),
      );
    } catch (error) {
      if (mounted) _showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    return FutureBuilder<Map<String, dynamic>?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ErrorPanel(error: snapshot.error!, onRetry: _reload);
        }
        if (snapshot.data == null) {
          return _EmptyPanel(
            icon: Icons.contact_phone_outlined,
            title: ar ? 'الإعدادات غير موجودة' : 'Settings not found',
            message: ar
                ? 'شغّل ملف ضريبة القيمة المضافة في قاعدة البيانات أولًا (راجع supabase/README.md).'
                : 'Run the VAT migration on the database first (see supabase/README.md).',
            onRefresh: _reload,
          );
        }
        return Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                ar
                    ? 'تظهر هذه الروابط في صفحة المطعم، ويظهر الرقم الضريبي عند الدفع وفي تأكيد الطلب. اترك الحقل فارغًا لإخفائه.'
                    : 'These links appear on the restaurant profile. The VAT number appears at checkout and on the order confirmation. Leave a field empty to hide it.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              _settingsField(
                _whatsapp,
                ar ? 'رقم واتساب' : 'WhatsApp number',
                hint: '+966 50 000 0000',
                keyboardType: TextInputType.phone,
                validator: (v) => _validateWhatsapp(v, ar),
              ),
              _settingsField(
                _instagram,
                ar ? 'رابط إنستغرام' : 'Instagram link',
                hint: 'https://instagram.com/...',
                validator: (v) => _validateLink(v, ar),
              ),
              _settingsField(
                _snapchat,
                ar ? 'رابط سناب شات' : 'Snapchat link',
                hint: 'https://snapchat.com/...',
                validator: (v) => _validateLink(v, ar),
              ),
              _settingsField(
                _tiktok,
                ar ? 'رابط تيك توك' : 'TikTok link',
                hint: 'https://www.tiktok.com/@...',
                validator: (v) => _validateLink(v, ar),
              ),
              _settingsField(
                _vatNumber,
                ar ? 'الرقم الضريبي' : 'VAT registration number',
                hint: '3XXXXXXXXXXXXX3',
                keyboardType: TextInputType.number,
                validator: (v) => _validateVat(v, ar),
              ),
              ..._deliveryAppFields(context, ar),
              Text(
                ar
                    ? 'روابط خرائط جوجل لكل فرع تُعدَّل من تبويب الفروع.'
                    : 'Each branch\'s Google Maps link is edited in the Branches tab.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(ar ? 'حفظ' : 'Save'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _settingsField(
    TextEditingController controller,
    String label, {
    required String hint,
    required FormFieldValidator<String> validator,
    TextInputType keyboardType = TextInputType.url,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      textDirection: TextDirection.ltr,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintTextDirection: TextDirection.ltr,
      ),
      validator: validator,
    ),
  );
}

/// Admin -> Tables: the owner lays out each branch's dining room. Customers
/// see the free tables on a map when they book.
class _TablesTab extends StatefulWidget {
  const _TablesTab({required this.repository});
  final AdminRepository repository;

  @override
  State<_TablesTab> createState() => _TablesTabState();
}

class _TablesTabState extends State<_TablesTab> {
  String? _branchId;
  Future<List<RestaurantTable>>? _future;
  String? _futureBranchId;

  void _load(String branchId) {
    _futureBranchId = branchId;
    _future = widget.repository.tables(branchId, includeInactive: true);
  }

  void _reload() => setState(() {
    final branchId = _futureBranchId;
    if (branchId != null) _load(branchId);
  });

  Future<void> _edit(
    String branchId,
    List<RestaurantTable> tables, {
    RestaurantTable? table,
    int? row,
    int? column,
  }) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _TableDialog(
        repository: widget.repository,
        branchId: branchId,
        others: tables.where((other) => other.id != table?.id).toList(),
        table: table,
        row: row,
        column: column,
      ),
    );
    if (saved == true && mounted) _reload();
  }

  Future<void> _delete(RestaurantTable table) async {
    final ar = context.l10n.isArabic;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        title: Text(
          ar ? 'حذف الطاولة ${table.number}؟' : 'Delete table ${table.number}?',
        ),
        content: Text(
          ar
              ? 'تبقى حجوزات هذه الطاولة بموعدها، لكن بدون رقم طاولة. لإخفائها مؤقتًا أوقفها بدل حذفها.'
              : 'Bookings for this table keep their date and time but lose the table. To hide it for a while, switch it off instead.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(ar ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(ar ? 'حذف' : 'Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.repository.deleteTable(table.id);
    } catch (error) {
      if (mounted) _showError(context, error);
    }
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    final branches = context.watch<BranchProvider>().branches;
    if (branches.isEmpty) {
      return Center(
        child: Text(
          ar ? 'لا توجد فروع مفعلة.' : 'No active branches are available.',
        ),
      );
    }
    final branchId = branches
        .firstWhere(
          (branch) => branch.id == _branchId,
          orElse: () => branches.first,
        )
        .id;
    if (_future == null || _futureBranchId != branchId) _load(branchId);
    return FutureBuilder<List<RestaurantTable>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final error = snapshot.error!;
          final missing =
              error is PostgrestException &&
              error.message.contains('restaurant_tables');
          if (missing) {
            return _EmptyPanel(
              icon: Icons.table_restaurant_outlined,
              title: ar ? 'الطاولات غير جاهزة' : 'Tables not set up',
              message: ar
                  ? 'شغّل ملف الطاولات وتطبيقات التوصيل في قاعدة البيانات أولًا (راجع supabase/README.md).'
                  : 'Run the tables and delivery apps migration on the database first (see supabase/README.md).',
              onRefresh: _reload,
            );
          }
          return _ErrorPanel(error: error, onRetry: _reload);
        }
        final tables = snapshot.data ?? const <RestaurantTable>[];
        final lastRow = tables.fold<int>(
          -1,
          (last, table) => table.row > last ? table.row : last,
        );
        final textTheme = Theme.of(context).textTheme;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              ar
                  ? 'رتّب طاولات الصالة. يرى العميل الطاولات المتاحة على الخريطة عند الحجز. اضغط على مربع فارغ لإضافة طاولة فيه، أو على طاولة لتعديلها.'
                  : 'Lay out your dining room. Customers see the free tables on this map when they book. Tap an empty square to add a table there, or a table to change it.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            if (branches.length > 1) ...[
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: branchId,
                decoration: InputDecoration(
                  labelText: ar ? 'الفرع' : 'Branch',
                  prefixIcon: const Icon(Icons.storefront_outlined),
                ),
                items: [
                  for (final branch in branches)
                    DropdownMenuItem(
                      value: branch.id,
                      child: Text(
                        context.l10n.text(branch.localizedName(ar)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (id) {
                  if (id != null) setState(() => _branchId = id);
                },
              ),
              const SizedBox(height: 12),
            ],
            _DineInSwitch(
              key: ValueKey('dine-in-$branchId'),
              repository: widget.repository,
              branchId: branchId,
              hasTables: tables.any((table) => table.isActive),
            ),
            const SizedBox(height: 12),
            TableMap(
              tables: tables,
              minRows: (lastRow + 2).clamp(4, RestaurantTable.mapRows),
              spotOf: (table) =>
                  table.isActive ? TableSpot.free : TableSpot.off,
              labelOf: (table) => [
                context.l10n.tableSummary(table.number, table.seats),
                if (!table.isActive) ar ? 'موقفة' : 'off',
              ].join(', '),
              onTableTap: (table) => _edit(branchId, tables, table: table),
              onEmptyTap: (row, column) =>
                  _edit(branchId, tables, row: row, column: column),
              emptyTapLabel: ar ? 'إضافة طاولة هنا' : 'Add a table here',
            ),
            const SizedBox(height: 8),
            TableMapLegend(
              entries: [
                (TableSpot.free, ar ? 'تظهر للعملاء' : 'Shown to customers'),
                (TableSpot.off, ar ? 'موقفة' : 'Switched off'),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => _edit(branchId, tables),
              icon: const Icon(Icons.add_rounded),
              label: Text(ar ? 'إضافة طاولة' : 'Add a table'),
            ),
            const SizedBox(height: 12),
            if (tables.isEmpty)
              Text(
                ar
                    ? 'لا توجد طاولات بعد. حتى تضيف طاولة، يحجز العملاء بدون خريطة ويختار المطعم الطاولة.'
                    : 'No tables yet. Until you add one, customers book without a map and the restaurant picks the table.',
                style: textTheme.bodySmall,
              ),
            for (final table in tables)
              Card(
                child: ListTile(
                  leading: Icon(
                    table.isFamily
                        ? Icons.family_restroom_rounded
                        : Icons.table_restaurant_rounded,
                  ),
                  title: Text(context.l10n.tableNumber(table.number)),
                  subtitle: Text(
                    [
                      context.l10n.tableSeats(table.seats),
                      if (table.isFamily)
                        ar ? 'قسم العائلات' : 'Family section',
                      if (!table.isActive) ar ? 'موقفة' : 'Switched off',
                    ].join(' · '),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: ar ? 'تعديل' : 'Edit',
                        onPressed: () => _edit(branchId, tables, table: table),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                      IconButton(
                        tooltip: ar ? 'حذف' : 'Delete',
                        onPressed: () => _delete(table),
                        icon: const Icon(Icons.delete_outline_rounded),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Admin -> Tables: lets customers at this branch order to their table.
class _DineInSwitch extends StatefulWidget {
  const _DineInSwitch({
    super.key,
    required this.repository,
    required this.branchId,
    required this.hasTables,
  });

  final AdminRepository repository;
  final String branchId;
  final bool hasTables;

  @override
  State<_DineInSwitch> createState() => _DineInSwitchState();
}

class _DineInSwitchState extends State<_DineInSwitch> {
  bool? _enabled;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    bool enabled;
    try {
      enabled = await widget.repository.dineInEnabled(widget.branchId);
    } catch (_) {
      enabled = false;
    }
    if (mounted) setState(() => _enabled = enabled);
  }

  Future<void> _set(bool value) async {
    setState(() {
      _saving = true;
      _enabled = value;
    });
    try {
      await widget.repository.setDineInEnabled(widget.branchId, value);
    } catch (error) {
      if (mounted) {
        setState(() => _enabled = !value);
        _showError(context, error);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    final enabled = _enabled;
    final String subtitle;
    if (enabled == null) {
      subtitle = ar ? 'جارٍ التحميل…' : 'Loading…';
    } else if (!enabled) {
      subtitle = ar
          ? 'موقف. لا يظهر خيار "داخل المطعم" للعملاء في هذا الفرع. إذا لم يعمل المفتاح فشغّل ملف داخل المطعم في قاعدة البيانات أولًا (راجع supabase/README.md).'
          : 'Off. Customers at this branch don\'t see Dine-in. If the switch won\'t turn on, run the dine-in migration on the database first (see supabase/README.md).';
    } else if (!widget.hasTables) {
      subtitle = ar
          ? 'مفعّل، لكن يظهر للعملاء بعد أن تضيف طاولة واحدة على الأقل.'
          : 'On, but customers see it only after you add at least one table.';
    } else {
      subtitle = ar
          ? 'مفعّل. يختار العميل طاولته على الخريطة، ويظهر رقمها في الطلبات وتذكرة المطبخ. الدفع على الطاولة.'
          : 'On. Customers pick their table on the map, and its number shows in Orders and on the kitchen ticket. They pay at the table.';
    }
    return Card(
      child: SwitchListTile.adaptive(
        secondary: const Icon(Icons.table_restaurant_rounded),
        title: Text(ar ? 'الطلب من الطاولة (داخل المطعم)' : 'Dine-in orders'),
        subtitle: Text(subtitle),
        value: enabled ?? false,
        onChanged: enabled == null || _saving ? null : _set,
      ),
    );
  }
}

class _TableDialog extends StatefulWidget {
  const _TableDialog({
    required this.repository,
    required this.branchId,
    required this.others,
    this.table,
    this.row,
    this.column,
  });

  final AdminRepository repository;
  final String branchId;

  /// The branch's other tables, to keep numbers and places unique.
  final List<RestaurantTable> others;
  final RestaurantTable? table;
  final int? row;
  final int? column;

  @override
  State<_TableDialog> createState() => _TableDialogState();
}

class _TableDialogState extends State<_TableDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _number = TextEditingController(
    text: '${widget.table?.number ?? _nextNumber()}',
  );
  late final _seats = TextEditingController(
    text: '${widget.table?.seats ?? 4}',
  );
  late final _row = TextEditingController(
    text: '${(widget.table?.row ?? widget.row ?? _freePlace().$1) + 1}',
  );
  late final _column = TextEditingController(
    text: '${(widget.table?.column ?? widget.column ?? _freePlace().$2) + 1}',
  );
  late bool _family = widget.table?.isFamily ?? false;
  late bool _active = widget.table?.isActive ?? true;
  bool _saving = false;

  int _nextNumber() =>
      widget.others.fold<int>(0, (top, t) => t.number > top ? t.number : top) +
      1;

  /// The first empty place, row by row.
  (int, int) _freePlace() {
    final used = {for (final t in widget.others) (t.row, t.column)};
    for (var row = 0; row < RestaurantTable.mapRows; row++) {
      for (var column = 0; column < RestaurantTable.mapColumns; column++) {
        if (!used.contains((row, column))) return (row, column);
      }
    }
    return (0, 0);
  }

  @override
  void dispose() {
    for (final controller in [_number, _seats, _row, _column]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _wholeNumber(String? value, int min, int max, bool ar) {
    final number = int.tryParse(value?.trim() ?? '');
    if (number == null || number < min || number > max) {
      return ar
          ? 'أدخل رقمًا من $min إلى $max.'
          : 'Enter a number from $min to $max.';
    }
    return null;
  }

  Future<void> _save() async {
    final ar = context.l10n.isArabic;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final number = int.parse(_number.text.trim());
    final row = int.parse(_row.text.trim()) - 1;
    final column = int.parse(_column.text.trim()) - 1;
    final messenger = ScaffoldMessenger.of(context);
    String? problem;
    if (widget.others.any((t) => t.number == number)) {
      problem = ar
          ? 'يوجد طاولة بالرقم $number في هذا الفرع.'
          : 'This branch already has a table $number.';
    } else if (widget.others.any((t) => t.row == row && t.column == column)) {
      problem = ar
          ? 'هذا المكان فيه طاولة أخرى. اختر صفًا أو عمودًا آخر.'
          : 'Another table is in that place. Choose another row or column.';
    }
    if (problem != null) {
      messenger.showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    final table = RestaurantTable(
      id: widget.table?.id ?? '',
      branchId: widget.branchId,
      number: number,
      seats: int.parse(_seats.text.trim()),
      row: row,
      column: column,
      isFamily: _family,
      isActive: _active,
    );
    setState(() => _saving = true);
    try {
      await widget.repository.saveTable(table, id: widget.table?.id);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() => _saving = false);
        _showError(context, error);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    Widget numberField(
      TextEditingController controller,
      String label,
      int min,
      int max,
    ) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: label),
        validator: (value) => _wholeNumber(value, min, max, ar),
      ),
    );
    return AlertDialog(
      scrollable: true,
      title: Text(
        widget.table == null
            ? (ar ? 'إضافة طاولة' : 'Add a table')
            : (ar
                  ? 'تعديل الطاولة ${widget.table!.number}'
                  : 'Edit table ${widget.table!.number}'),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            numberField(
              _number,
              ar ? 'رقم الطاولة' : 'Table number',
              1,
              RestaurantTable.maxNumber,
            ),
            numberField(
              _seats,
              ar ? 'عدد المقاعد' : 'Seats',
              1,
              RestaurantTable.maxSeats,
            ),
            numberField(
              _row,
              ar ? 'الصف على الخريطة' : 'Row on the map',
              1,
              RestaurantTable.mapRows,
            ),
            numberField(
              _column,
              ar ? 'العمود على الخريطة' : 'Column on the map',
              1,
              RestaurantTable.mapColumns,
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _family,
              onChanged: (value) => setState(() => _family = value),
              title: Text(ar ? 'قسم العائلات' : 'Family section'),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              value: _active,
              onChanged: (value) => setState(() => _active = value),
              title: Text(ar ? 'تظهر للعملاء' : 'Shown to customers'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: Text(ar ? 'إلغاء' : 'Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(ar ? 'حفظ الطاولة' : 'Save table'),
        ),
      ],
    );
  }
}

/// Admin -> Offers: the owner decides the delivery fee, free delivery, free
/// items by order total and the meal card. These replaced loyalty points.
class _OffersTab extends StatefulWidget {
  const _OffersTab({required this.repository});
  final AdminRepository repository;

  @override
  State<_OffersTab> createState() => _OffersTabState();
}

class _FreeItemRow {
  _FreeItemRow({this.menuItemId, double? minOrder})
    : minOrder = TextEditingController(
        text: minOrder == null ? '' : _plainNumber(minOrder),
      );

  String? menuItemId;
  final TextEditingController minOrder;
}

String _plainNumber(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);

class _OffersTabState extends State<_OffersTab> {
  final _formKey = GlobalKey<FormState>();
  final _deliveryFee = TextEditingController();
  final _freeDeliveryMin = TextEditingController();
  final _mealCardMeals = TextEditingController();
  final List<_FreeItemRow> _freeItems = [];
  List<Map<String, dynamic>> _menu = const [];
  bool _mealCardEnabled = true;
  bool _saving = false;
  late Future<bool> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// True when the database has the offer settings.
  void _load() {
    _future =
        Future.wait([
          widget.repository.restaurantInfo(),
          widget.repository.menuItems(),
        ]).then((results) {
          final row = results[0] as Map<String, dynamic>?;
          _menu = results[1] as List<Map<String, dynamic>>;
          if (row == null || !row.containsKey('free_item_offers')) {
            return false;
          }
          _fill(OrderOffers.fromMap(row));
          return true;
        });
  }

  void _reload() => setState(() {
    _load();
  });

  void _fill(OrderOffers offers) {
    _deliveryFee.text = _plainNumber(offers.deliveryFee);
    _freeDeliveryMin.text = offers.freeDeliveryMin == null
        ? ''
        : _plainNumber(offers.freeDeliveryMin!);
    _mealCardMeals.text = '${offers.mealCardMeals}';
    _mealCardEnabled = offers.mealCardEnabled;
    for (final row in _freeItems) {
      row.minOrder.dispose();
    }
    _freeItems
      ..clear()
      ..addAll(
        offers.sortedFreeItems.map(
          (offer) => _FreeItemRow(
            menuItemId: offer.menuItemId,
            minOrder: offer.minOrder,
          ),
        ),
      );
  }

  @override
  void dispose() {
    _deliveryFee.dispose();
    _freeDeliveryMin.dispose();
    _mealCardMeals.dispose();
    for (final row in _freeItems) {
      row.minOrder.dispose();
    }
    super.dispose();
  }

  double? _amount(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  String? _validateAmount(String? value, bool ar, {bool optional = false}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return optional
          ? null
          : (ar ? 'أدخل مبلغًا، أو 0.' : 'Enter an amount, or 0.');
    }
    final amount = _amount(text);
    if (amount == null || amount < 0) {
      return ar ? 'أدخل مبلغًا صحيحًا بالريال.' : 'Enter an amount in SAR.';
    }
    return null;
  }

  String? _validateMinOrder(String? value, bool ar) {
    final amount = _amount(value ?? '');
    return amount == null || amount <= 0
        ? (ar ? 'أدخل قيمة الطلب بالريال.' : 'Enter the order total in SAR.')
        : null;
  }

  String? _validateMeals(String? value, bool ar) {
    if (!_mealCardEnabled) return null;
    final meals = int.tryParse(value?.trim() ?? '');
    const min = OrderOffers.minMealCardMeals;
    const max = OrderOffers.maxMealCardMeals;
    return meals == null || meals < min || meals > max
        ? (ar
              ? 'أدخل رقمًا من $min إلى $max.'
              : 'Enter a number from $min to $max.')
        : null;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final offers = OrderOffers(
      deliveryFee: _amount(_deliveryFee.text) ?? 0,
      freeDeliveryMin: _freeDeliveryMin.text.trim().isEmpty
          ? null
          : _amount(_freeDeliveryMin.text),
      freeItems: [
        for (final row in _freeItems)
          FreeItemOffer(
            menuItemId: row.menuItemId!,
            minOrder: _amount(row.minOrder.text)!,
          ),
      ],
      mealCardEnabled: _mealCardEnabled,
      mealCardMeals:
          int.tryParse(_mealCardMeals.text.trim()) ??
          const OrderOffers().mealCardMeals,
    );
    final infoProvider = context.read<RestaurantInfoProvider?>();
    final messenger = ScaffoldMessenger.of(context);
    final ar = context.l10n.isArabic;
    setState(() => _saving = true);
    try {
      await widget.repository.saveOffers(offers);
      infoProvider?.updateOffers(offers);
      messenger.showSnackBar(
        SnackBar(content: Text(ar ? 'تم حفظ العروض.' : 'Offers saved.')),
      );
    } catch (error) {
      if (mounted) _showError(context, error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _menuName(Map<String, dynamic> row, bool ar) {
    final arabic = (row['name_ar'] as String?)?.trim() ?? '';
    return ar && arabic.isNotEmpty ? arabic : '${row['name_en'] ?? row['id']}';
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    final textTheme = Theme.of(context).textTheme;
    return FutureBuilder<bool>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return _ErrorPanel(error: snapshot.error!, onRetry: _reload);
        }
        if (snapshot.data != true) {
          return _EmptyPanel(
            icon: Icons.local_offer_outlined,
            title: ar
                ? 'إعدادات العروض غير موجودة'
                : 'Offer settings not found',
            message: ar
                ? 'شغّل ملف العروض الجديد في قاعدة البيانات أولًا (راجع supabase/README.md).'
                : 'Run the new offers migration on the database first (see supabase/README.md).',
            onRefresh: _reload,
          );
        }
        return Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                ar
                    ? 'يرى العملاء هذه العروض في الصفحة الرئيسية وعند الدفع.'
                    : 'Customers see these offers on Home and at checkout.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              Text(ar ? 'التوصيل' : 'Delivery', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              _amountField(
                _deliveryFee,
                ar ? 'رسوم التوصيل (ر.س)' : 'Delivery fee (SAR)',
                validator: (v) => _validateAmount(v, ar),
              ),
              _amountField(
                _freeDeliveryMin,
                ar ? 'توصيل مجاني من (ر.س)' : 'Free delivery from (SAR)',
                helperText: ar
                    ? 'اتركه فارغًا لإيقاف التوصيل المجاني.'
                    : 'Leave empty to turn free delivery off.',
                validator: (v) => _validateAmount(v, ar, optional: true),
              ),
              const SizedBox(height: 8),
              Text(
                ar ? 'أصناف مجانية' : 'Free items',
                style: textTheme.titleMedium,
              ),
              Text(
                ar
                    ? 'يُضاف الصنف مجانًا عندما يصل الطلب إلى المبلغ.'
                    : 'The item is added free when the order reaches the total.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              for (int i = 0; i < _freeItems.length; i++)
                _freeItemCard(_freeItems[i], i, ar),
              if (_freeItems.length < OrderOffers.maxFreeItems)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: () => setState(() {
                      _freeItems.add(_FreeItemRow());
                    }),
                    icon: const Icon(Icons.add),
                    label: Text(ar ? 'أضف صنفًا مجانيًا' : 'Add a free item'),
                  ),
                ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(ar ? 'بطاقة الوجبات' : 'Meal card'),
                subtitle: Text(
                  ar
                      ? 'كل طلب مكتمل يضيف ختمًا، ثم يكون أغلى طبق مجانيًا.'
                      : 'Each completed order adds a stamp, then the most expensive dish is free.',
                ),
                value: _mealCardEnabled,
                onChanged: (value) => setState(() {
                  _mealCardEnabled = value;
                }),
              ),
              if (_mealCardEnabled)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    controller: _mealCardMeals,
                    keyboardType: TextInputType.number,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    decoration: InputDecoration(
                      labelText: ar
                          ? 'عدد الوجبات قبل الوجبة المجانية'
                          : 'Meals before the free one',
                    ),
                    validator: (v) => _validateMeals(v, ar),
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                label: Text(ar ? 'حفظ العروض' : 'Save offers'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _freeItemCard(_FreeItemRow row, int index, bool ar) {
    final hasItem = _menu.any((item) => item['id'] == row.menuItemId);
    return Card(
      key: ObjectKey(row),
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 4, 4),
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              initialValue: hasItem ? row.menuItemId : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: ar ? 'الصنف' : 'Item'),
              items: [
                for (final item in _menu)
                  DropdownMenuItem(
                    value: item['id'] as String,
                    child: Text(
                      _menuName(item, ar),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => row.menuItemId = value,
              validator: (value) =>
                  value == null ? (ar ? 'اختر صنفًا.' : 'Pick an item.') : null,
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: row.minOrder,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    decoration: InputDecoration(
                      labelText: ar
                          ? 'عندما يصل الطلب إلى (ر.س)'
                          : 'When the order reaches (SAR)',
                    ),
                    validator: (v) => _validateMinOrder(v, ar),
                  ),
                ),
                IconButton(
                  tooltip: ar ? 'إزالة' : 'Remove',
                  onPressed: () => setState(() {
                    _freeItems.removeAt(index).minOrder.dispose();
                  }),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _amountField(
    TextEditingController controller,
    String label, {
    required FormFieldValidator<String> validator,
    String? helperText,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      autovalidateMode: AutovalidateMode.onUserInteraction,
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        helperMaxLines: 2,
      ),
      validator: validator,
    ),
  );
}

class _ErrorPanel extends StatelessWidget {
  const _ErrorPanel({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 42),
          const SizedBox(height: 12),
          Text(_friendlyError(error), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: Text(context.l10n.isArabic ? 'إعادة المحاولة' : 'Retry'),
          ),
        ],
      ),
    ),
  );
}

class _EmptyPanel extends StatelessWidget {
  const _EmptyPanel({
    required this.icon,
    required this.title,
    required this.message,
    required this.onRefresh,
  });
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: Theme.of(
                context,
              ).colorScheme.primary.withValues(alpha: 0.09),
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 40,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          const SizedBox(height: 12),
          IconButton(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh_rounded),
            tooltip: context.l10n.isArabic ? 'تحديث' : 'Refresh',
          ),
        ],
      ),
    ),
  );
}

void _showError(BuildContext context, Object error) {
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(_friendlyError(error))));
}

/// Admin > Ratings: every customer rating, newest first. Hiding a rating
/// takes it out of the dish's average. Comments are never shown to customers.
class _RatingsTab extends StatefulWidget {
  const _RatingsTab({required this.repository});
  final AdminRepository repository;

  @override
  State<_RatingsTab> createState() => _RatingsTabState();
}

class _RatingsTabState extends State<_RatingsTab> {
  late Future<List<DishRating>> _future = widget.repository.ratings();
  final Set<String> _saving = {};

  void _reload() {
    setState(() {
      _future = widget.repository.ratings();
    });
  }

  Future<void> _setHidden(DishRating rating, bool hidden) async {
    setState(() {
      _saving.add(rating.id);
    });
    try {
      await widget.repository.setRatingHidden(rating.id, hidden);
      if (mounted) await context.read<CatalogProvider>().refreshRatings();
    } catch (error) {
      if (mounted) _showError(context, error);
    }
    if (!mounted) return;
    setState(() {
      _saving.remove(rating.id);
      _future = widget.repository.ratings();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    return FutureBuilder<List<DishRating>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final error = snapshot.error!;
          final missing =
              error is PostgrestException &&
              error.message.contains('dish_ratings');
          if (missing) {
            return _EmptyPanel(
              icon: Icons.star_outline_rounded,
              title: ar ? 'التقييمات غير جاهزة' : 'Ratings not set up',
              message: ar
                  ? 'شغّل ملف تقييمات الأطباق في قاعدة البيانات أولًا (راجع supabase/README.md).'
                  : 'Run the dish ratings migration on the database first (see supabase/README.md).',
              onRefresh: _reload,
            );
          }
          return _ErrorPanel(error: error, onRetry: _reload);
        }
        final ratings = snapshot.data ?? const <DishRating>[];
        if (ratings.isEmpty) {
          // Scrolls on small phones with large text.
          return ListView(
            children: [
              _EmptyPanel(
                icon: Icons.star_outline_rounded,
                title: ar ? 'لا توجد تقييمات بعد' : 'No ratings yet',
                message: ar
                    ? 'يقيّم العملاء الأطباق من طلباتهم المكتملة في الملف الشخصي > قيّم أطباقك.'
                    : 'Customers rate dishes from their completed orders in Profile > Rate your dishes.',
                onRefresh: _reload,
              ),
            ],
          );
        }
        final hidden = ratings.where((rating) => rating.isHidden).length;
        final textTheme = Theme.of(context).textTheme;
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                context.l10n.ratingsCount(ratings.length, hidden),
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                ar
                    ? 'يرى العملاء متوسط نجوم كل طبق فقط. التعليقات لا تظهر لهم. التقييم المخفي لا يُحسب في المتوسط.'
                    : "Customers see only each dish's average stars, never the comments. A hidden rating doesn't count toward the average.",
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              for (final rating in ratings)
                _RatingCard(
                  rating: rating,
                  saving: _saving.contains(rating.id),
                  onSetHidden: (hide) => _setHidden(rating, hide),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _RatingCard extends StatelessWidget {
  const _RatingCard({
    required this.rating,
    required this.saving,
    required this.onSetHidden,
  });

  final DishRating rating;
  final bool saving;
  final ValueChanged<bool> onSetHidden;

  @override
  Widget build(BuildContext context) {
    final ar = context.l10n.isArabic;
    final textTheme = Theme.of(context).textTheme;
    final details = [
      if (rating.createdAt != null)
        _dateLabel(rating.createdAt!.toIso8601String()),
      if (rating.orderNumber?.isNotEmpty ?? false) rating.orderNumber!,
    ].join(' · ');
    return Opacity(
      opacity: rating.isHidden ? 0.6 : 1,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.text(rating.localizedDishName(ar)),
                      style: textTheme.titleMedium,
                    ),
                  ),
                  if (rating.isHidden)
                    Chip(
                      avatar: const Icon(
                        Icons.visibility_off_outlined,
                        size: 16,
                      ),
                      label: Text(ar ? 'مخفي' : 'Hidden'),
                      visualDensity: VisualDensity.compact,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              StarRow(stars: rating.stars, size: 20),
              const SizedBox(height: 6),
              Text(
                rating.comment.isEmpty
                    ? (ar ? 'بدون تعليق' : 'No comment')
                    : rating.comment,
                style: rating.comment.isEmpty
                    ? textTheme.bodySmall
                    : textTheme.bodyMedium,
              ),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(details, style: textTheme.bodySmall),
              ],
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton.icon(
                  onPressed: saving
                      ? null
                      : () => onSetHidden(!rating.isHidden),
                  icon: Icon(
                    rating.isHidden
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  label: Text(
                    rating.isHidden
                        ? (ar ? 'إظهار' : 'Show')
                        : (ar ? 'إخفاء' : 'Hide'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
