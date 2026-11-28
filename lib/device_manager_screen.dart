import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ai_chat_screen.dart';
import 'app_classification.dart';
import 'settings_screen.dart';

class PackageManagerScreen extends StatefulWidget {
  const PackageManagerScreen({super.key});

  @override
  State<PackageManagerScreen> createState() => _PackageManagerScreenState();
}

class _PackageManagerScreenState extends State<PackageManagerScreen> {
  static const _channel = MethodChannel('com.jarvis/device');
  List<Map<String, dynamic>> _packages = [];
  bool _loading = false;
  bool _shizukuReady = false;
  String _filter = 'all';
  String _query = '';
  String? _error;
  int _tabIndex = 0;
  String? _initialPrompt;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Color(0xFF0D141B),
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ));
    _refresh();
  }

  Future<void> _refresh() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final status = await _channel.invokeMethod<bool>('shizukuStatus') ?? false;
      final result = await _channel.invokeMethod<List<dynamic>>('listPackages') ?? [];
      if (!mounted) return;
      setState(() {
        _shizukuReady = status;
        _packages = result.map((item) => Map<String, dynamic>.from(item as Map)).toList();
        _loading = false;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.message ?? 'تعذر الاتصال بمكوّن Android.'; });
    } on MissingPluginException {
      if (!mounted) return;
      setState(() { _loading = false; _error = 'تكامل Android غير مهيأ. أعد بناء التطبيق من GitHub Actions.'; });
    }
  }

  Future<void> _connectShizuku() async {
    try {
      await _channel.invokeMethod<bool>('requestShizuku');
      await Future<void>.delayed(const Duration(milliseconds: 700));
      await _refresh();
      if (mounted && !_shizukuReady) _message('شغّل خدمة Shizuku وامنح JARVIS الإذن ثم حدّث القائمة.');
    } on PlatformException catch (e) {
      _message(e.message ?? 'تعذر طلب إذن Shizuku.');
    }
  }

  Future<void> _act(Map<String, dynamic> app) async {
    final removed = app['removed'] == true;
    final risk = AppClassification.forPackage(app);
    if (!removed && risk == AppRisk.essential) {
      _message('هذه الحزمة مهمة جدًا ومحمية احترازيًا.');
      return;
    }
    final packageName = app['packageName'] as String;
    final label = app['label'] as String;
    final action = removed ? 'استعادة' : 'إزالة';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('تأكيد $action'),
        content: Text(
          '$action «$label»؟\n$packageName\n\n${AppClassification.explanation(risk)}\n\nسيؤثر الإجراء على المستخدم الحالي فقط ولا يحذف ملف النظام. لا تتابع إذا لم تكن تعرف وظيفة هذه الحزمة.',
          textDirection: TextDirection.rtl,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(action)),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final success = await _channel.invokeMethod<bool>(removed ? 'restorePackage' : 'uninstallPackage', {'packageName': packageName}) ?? false;
      if (!mounted) return;
      _message(success ? 'اكتمل الإجراء.' : 'لم ينجح الإجراء؛ تحقق من Shizuku والحزمة.');
      await _refresh();
    } on PlatformException catch (e) {
      _message(e.message ?? 'تعذر تنفيذ الإجراء.');
      await _refresh();
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value, textDirection: TextDirection.rtl)));
  }

  void _askAbout(Map<String, dynamic> app) {
    final risk = AppClassification.forPackage(app);
    final prompt = 'ساعدني على تقييم التطبيق ${app['label']}، واسم حزمتِه ${app['packageName']}. تصنيفه المحلي: ${AppClassification.title(risk)}. اشرح ما يمكن معرفته وما لا يمكن تأكيده من الاسم وحده، وما ينبغي أن أبحث عنه قبل اتخاذ أي إجراء. لا تقل إنه آمن للحذف دون دليل.';
    setState(() {
      _initialPrompt = prompt;
      _tabIndex = 1;
    });
  }

  List<Map<String, dynamic>> get _visiblePackages => _packages.where((app) {
        final risk = AppClassification.forPackage(app);
        final matchesFilter = switch (_filter) {
          'system' => app['system'] == true && app['removed'] != true,
          'essential' => risk == AppRisk.essential,
          'normal' => risk == AppRisk.normal,
          'review' => risk == AppRisk.review,
          'removed' => risk == AppRisk.removed,
          _ => true,
        };
        if (!matchesFilter) return false;
        if (_query.trim().isEmpty) return true;
        final query = _query.trim().toLowerCase();
        return (app['label'] as String? ?? '').toLowerCase().contains(query) ||
            (app['packageName'] as String? ?? '').toLowerCase().contains(query);
      }).toList(growable: false);

  @override
  Widget build(BuildContext context) {
    final titles = ['التطبيقات', 'مساعد JARVIS', 'المظهر والإعدادات'];
    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titles[_tabIndex], style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const Text('JARVIS · إدارة ذكية وآمنة', style: TextStyle(fontSize: 10, color: Color(0xFF8997A4))),
        ]),
        actions: [if (_tabIndex == 0) IconButton(onPressed: _loading ? null : _refresh, icon: const Icon(Icons.refresh_rounded), tooltip: 'تحديث التطبيقات')],
      ),
      body: SafeArea(
        top: false,
        child: IndexedStack(
          index: _tabIndex,
          children: [
            _buildManager(),
            AiChatScreen(
              initialPrompt: _initialPrompt,
              onPromptConsumed: () {
                if (mounted && _initialPrompt != null) setState(() => _initialPrompt = null);
              },
            ),
            const SettingsScreen(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (index) => setState(() => _tabIndex = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.apps_outlined), selectedIcon: Icon(Icons.apps_rounded), label: 'التطبيقات'),
          NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), selectedIcon: Icon(Icons.auto_awesome), label: 'المساعد'),
          NavigationDestination(icon: Icon(Icons.tune_outlined), selectedIcon: Icon(Icons.tune_rounded), label: 'الإعدادات'),
        ],
      ),
    );
  }

  Widget _buildManager() => Column(
        children: [
          _overviewCard(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 7),
            child: Row(children: [
              Icon(_shizukuReady ? Icons.check_circle_rounded : Icons.link_off_rounded, size: 18, color: _shizukuReady ? Colors.greenAccent : Colors.orangeAccent),
              const SizedBox(width: 7),
              Expanded(child: Text(_shizukuReady ? 'Shizuku متصل' : 'Shizuku غير متصل', textDirection: TextDirection.rtl, style: TextStyle(color: _shizukuReady ? Colors.greenAccent : Colors.orangeAccent, fontSize: 12))),
              FilledButton.tonal(onPressed: _connectShizuku, style: FilledButton.styleFrom(visualDensity: VisualDensity.compact), child: Text(_shizukuReady ? 'تحديث الاتصال' : 'اتصال Shizuku')),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            child: TextField(
              onChanged: (value) => setState(() => _query = value),
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(
                hintText: 'ابحث باسم التطبيق أو الحزمة',
                prefixIcon: Icon(Icons.search_rounded),
                contentPadding: EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          _filterChips(),
          if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!, textDirection: TextDirection.rtl, style: const TextStyle(color: Colors.redAccent))),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _visiblePackages.isEmpty
                    ? Center(child: Text(_error == null ? 'لا توجد تطبيقات ضمن هذا العرض' : 'اسحب للتحديث بعد إصلاح المشكلة', textDirection: TextDirection.rtl, style: const TextStyle(color: Color(0xFF8997A4))))
                    : RefreshIndicator(
                        onRefresh: _refresh,
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                          padding: const EdgeInsets.fromLTRB(12, 3, 12, 18),
                          itemCount: _visiblePackages.length,
                          itemBuilder: (context, index) => _packageTile(_visiblePackages[index]),
                        ),
                      ),
          ),
        ],
      );

  Widget _overviewCard() {
    final essentialCount = _packages.where((app) => AppClassification.forPackage(app) == AppRisk.essential).length;
    final reviewCount = _packages.where((app) => AppClassification.forPackage(app) == AppRisk.review).length;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 13),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Theme.of(context).colorScheme.primary.withValues(alpha: 0.14), const Color(0xFF111922)]),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        const Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          Text('راجع التصنيف قبل أي إزالة', textDirection: TextDirection.rtl, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          SizedBox(width: 8),
          Icon(Icons.shield_moon_outlined, size: 21),
        ]),
        const SizedBox(height: 5),
        const Text('الحزم المهمة جدًا محمية. أما تطبيقات النظام غير المعروفة فتظهر للمراجعة، لا كتوصية للحذف.', textDirection: TextDirection.rtl, style: TextStyle(color: Color(0xFF9AA8B5), fontSize: 12, height: 1.4)),
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.end, spacing: 7, runSpacing: 7, children: [
          _countPill('الإجمالي ${_packages.length}', Icons.apps_rounded),
          _countPill('محمي $essentialCount', Icons.lock_outline_rounded),
          _countPill('للمراجعة $reviewCount', Icons.help_outline_rounded),
        ]),
      ]),
    );
  }

  Widget _countPill(String text, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.17), borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 14, color: Theme.of(context).colorScheme.primary), const SizedBox(width: 5), Text(text, style: const TextStyle(fontSize: 10, color: Color(0xFFD5DEE6)))]),
      );

  Widget _filterChips() => SizedBox(
        height: 42,
        child: ListView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            _chip('الكل', 'all'),
            _chip('مهمة جدًا', 'essential'),
            _chip('عادية', 'normal'),
            _chip('للمراجعة', 'review'),
            _chip('النظام', 'system'),
            _chip('المزالة', 'removed'),
          ],
        ),
      );

  Widget _chip(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: ChoiceChip(label: Text(label, style: const TextStyle(fontSize: 11)), selected: _filter == value, onSelected: (_) => setState(() => _filter = value), visualDensity: VisualDensity.compact),
      );

  Widget _packageTile(Map<String, dynamic> app) {
    final risk = AppClassification.forPackage(app);
    final isRemoved = risk == AppRisk.removed;
    final protected = risk == AppRisk.essential;
    final badgeColor = switch (risk) {
      AppRisk.essential => const Color(0xFFFF8F8F),
      AppRisk.normal => const Color(0xFF62D6A6),
      AppRisk.review => const Color(0xFFFFCA72),
      AppRisk.removed => const Color(0xFF85CFA6),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Row(children: [
          IconButton(
            tooltip: 'اسأل JARVIS عن هذا التطبيق',
            onPressed: () => _askAbout(app),
            icon: Icon(Icons.auto_awesome_outlined, color: Theme.of(context).colorScheme.primary),
          ),
          if (protected && !isRemoved)
            const Padding(padding: EdgeInsets.all(9), child: Icon(Icons.lock_outline_rounded, color: Color(0xFFFF8F8F), size: 21))
          else
            IconButton(
              tooltip: isRemoved ? 'استعادة' : 'إزالة للمستخدم الحالي',
              icon: Icon(isRemoved ? Icons.restore_rounded : Icons.remove_circle_outline_rounded, color: isRemoved ? Colors.lightGreenAccent : const Color(0xFFFFB36C)),
              onPressed: () => _act(app),
            ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(app['label'] as String? ?? 'تطبيق بلا اسم', textDirection: TextDirection.rtl, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              const SizedBox(height: 3),
              Text(app['packageName'] as String? ?? '', textDirection: TextDirection.ltr, textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Color(0xFF8997A4))),
              const SizedBox(height: 5),
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: badgeColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                  child: Text(AppClassification.title(risk), textDirection: TextDirection.rtl, style: TextStyle(color: badgeColor, fontSize: 10, fontWeight: FontWeight.w600)),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            radius: 18,
            backgroundColor: badgeColor.withValues(alpha: 0.12),
            child: Icon(protected ? Icons.verified_user_outlined : risk == AppRisk.review ? Icons.help_outline_rounded : isRemoved ? Icons.visibility_off_outlined : Icons.android_rounded, size: 19, color: badgeColor),
          ),
        ]),
      ),
    );
  }
}
