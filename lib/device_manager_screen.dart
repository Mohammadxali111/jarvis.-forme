import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() { _loading = true; _error = null; });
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
      await Future<void>.delayed(const Duration(milliseconds: 900));
      await _refresh();
      if (mounted && !_shizukuReady) _message('شغّل خدمة Shizuku وامنح JARVIS الإذن ثم حدّث القائمة.');
    } on PlatformException catch (e) {
      _message(e.message ?? 'تعذر طلب إذن Shizuku.');
    }
  }

  Future<void> _act(Map<String, dynamic> app) async {
    final removed = app['removed'] == true;
    final packageName = app['packageName'] as String;
    final label = app['label'] as String;
    final action = removed ? 'استعادة' : 'إزالة';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('تأكيد $action'),
        content: Text('$action «$label»؟\n$packageName\n\nسيؤثر الإجراء على المستخدم الحالي فقط ولا يحذف ملف النظام. قد تتعطل ميزات تعتمد على هذه الحزمة. لا تتابع إذا لم تكن تعرفها.', textDirection: TextDirection.rtl),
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

  List<Map<String, dynamic>> get _visiblePackages => _packages.where((app) {
        if (_filter == 'system') return app['system'] == true && app['removed'] != true;
        if (_filter == 'removed') return app['removed'] == true;
        return true;
      }).toList();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('JARVIS · إدارة التطبيقات'), actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh), tooltip: 'تحديث')]),
        body: SafeArea(
          child: Column(children: [
            _introCard(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Expanded(child: Text(_shizukuReady ? 'Shizuku متصل' : 'Shizuku غير متصل', textDirection: TextDirection.rtl, style: TextStyle(color: _shizukuReady ? Colors.greenAccent : Colors.orangeAccent))),
                FilledButton.tonal(onPressed: _connectShizuku, child: const Text('اتصال Shizuku')),
              ]),
            ),
            _filterChips(),
            if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!, textDirection: TextDirection.rtl, style: const TextStyle(color: Colors.redAccent))),
            Expanded(
              child: _loading ? const Center(child: CircularProgressIndicator()) : _visiblePackages.isEmpty
                  ? const Center(child: Text('لا توجد حزم ضمن هذا العرض'))
                  : RefreshIndicator(onRefresh: _refresh, child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                      itemCount: _visiblePackages.length,
                      itemBuilder: (context, index) => _packageTile(_visiblePackages[index]),
                    )),
            ),
          ]),
        ),
      );

  Widget _introCard() => Container(
        margin: const EdgeInsets.all(16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF142B3C), Color(0xFF11201F)]), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF3FA9FF).withOpacity(0.35))),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('إزالة للمستخدم الحالي، لا حذف للنظام', textDirection: TextDirection.rtl, style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text('تبقى ملفات التطبيقات في قسم النظام غالبًا. إزالة حزمة غير معروفة قد تعطل ميزات الهاتف. اختر كل حزمة يدويًا، ولا تعتبر أي تصنيف ضمانًا للسلامة.', textDirection: TextDirection.rtl, style: TextStyle(color: Color(0xFFB6C3D0), height: 1.4)),
        ]),
      );

  Widget _filterChips() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(children: [_chip('الكل', 'all'), _chip('تطبيقات النظام', 'system'), _chip('المزالة بواسطة JARVIS', 'removed')]),
      );

  Widget _chip(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ChoiceChip(label: Text(label), selected: _filter == value, onSelected: (_) => setState(() => _filter = value)),
      );

  Widget _packageTile(Map<String, dynamic> app) {
    final isRemoved = app['removed'] == true;
    final isProtected = app['protected'] == true;
    final isSystem = app['system'] == true;
    return Card(
      color: const Color(0xFF141923),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        title: Text(app['label'] as String, textDirection: TextDirection.rtl, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          const SizedBox(height: 4),
          Text(app['packageName'] as String, textAlign: TextAlign.right, style: const TextStyle(fontSize: 11, color: Color(0xFF9BA0AC))),
          const SizedBox(height: 5),
          Text(isProtected ? 'حزمة أساسية محمية' : isRemoved ? 'مزالة للمستخدم الحالي' : isSystem ? 'تطبيق نظام' : 'تطبيق مستخدم', textDirection: TextDirection.rtl, style: TextStyle(color: isProtected ? Colors.redAccent : const Color(0xFF9BA0AC), fontSize: 12)),
        ]),
        trailing: isProtected ? const Icon(Icons.lock_outline, color: Colors.redAccent) : IconButton(
          tooltip: isRemoved ? 'استعادة' : 'إزالة للمستخدم الحالي',
          icon: Icon(isRemoved ? Icons.restore : Icons.delete_outline, color: isRemoved ? Colors.lightGreenAccent : Colors.orangeAccent),
          onPressed: () => _act(app),
        ),
      ),
    );
  }
}
