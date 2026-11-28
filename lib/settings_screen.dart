import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ai_service.dart';
import 'app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with WidgetsBindingObserver {
  static const _deviceChannel = MethodChannel('com.jarvis/device');
  final _service = AiService();
  final _groqController = TextEditingController();
  final _geminiController = TextEditingController();
  bool _hasGroq = false;
  bool _hasGemini = false;
  bool _loading = true;
  bool _saving = false;
  bool _showGroq = false;
  bool _showGemini = false;
  bool _assistantEnabled = false;
  bool _homeEnabled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadStatus();
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadStatus();
  }

  Future<void> _loadStatus() async {
    try {
      final groq = await _service.readGroqKey();
      final gemini = await _service.readGeminiKey();
      var assistant = false;
      var home = false;
      try {
        assistant = await _deviceChannel.invokeMethod<bool>('assistantRoleEnabled') ?? false;
        home = await _deviceChannel.invokeMethod<bool>('homeRoleEnabled') ?? false;
      } on PlatformException {
        // Native role controls are only available in the Android host.
      } on MissingPluginException {
        // Keep the settings usable in a Flutter-only preview.
      }
      if (!mounted) return;
      setState(() {
        _hasGroq = groq != null;
        _hasGemini = gemini != null;
        _assistantEnabled = assistant;
        _homeEnabled = home;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _requestSystemRole({required bool assistant}) async {
    final method = assistant ? 'requestAssistantRole' : 'requestHomeRole';
    try {
      await _deviceChannel.invokeMethod<bool>(method);
      if (!mounted) return;
      _message(assistant
          ? 'أكّد اختيار JARVIS في نافذة Android. بعد التفعيل جرّب الضغط المطوّل على زر Home الأوسط.'
          : 'أكّد تعيين JARVIS كتطبيق الشاشة الرئيسية في نافذة Android. يمكنك الرجوع إلى One UI Home من إعدادات التطبيقات الافتراضية.');
      await _loadStatus();
    } on PlatformException catch (error) {
      _message(error.message ?? 'تعذر طلب الإعداد من Android.');
    } on MissingPluginException {
      _message('أعد تثبيت APK الأخير لتفعيل تكامل Android.');
    }
  }
  Future<void> _saveKey({required bool groq}) async {
    final controller = groq ? _groqController : _geminiController;
    final key = controller.text.trim();
    if (key.isEmpty) {
      _message('اكتب المفتاح أولًا. اترك الحقل فارغًا إذا أردت الإبقاء على المفتاح الحالي.');
      return;
    }
    setState(() => _saving = true);
    try {
      if (groq) {
        await _service.saveGroqKey(key);
      } else {
        await _service.saveGeminiKey(key);
      }
      controller.clear();
      if (!mounted) return;
      setState(() {
        if (groq) _hasGroq = true;
        else _hasGemini = true;
      });
      _message('تم حفظ المفتاح في التخزين الآمن على الجهاز.');
    } catch (error) {
      _message('تعذر حفظ المفتاح: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteKey({required bool groq}) async {
    if (groq) {
      await _service.saveGroqKey('');
    } else {
      await _service.saveGeminiKey('');
    }
    if (!mounted) return;
    setState(() {
      if (groq) _hasGroq = false;
      else _hasGemini = false;
    });
    _message('حُذف المفتاح من التخزين المحلي.');
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text, textDirection: TextDirection.rtl)));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _groqController.dispose();
    _geminiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          _sectionTitle('المظهر', Icons.palette_outlined),
          const SizedBox(height: 7),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                const Text('لون JARVIS', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 10,
                  runSpacing: 10,
                  children: JarvisTheme.presets.entries.map((entry) {
                    return ValueListenableBuilder<Color>(
                      valueListenable: JarvisTheme.accent,
                      builder: (context, selected, _) {
                        final active = selected.toARGB32() == entry.value.toARGB32();
                        return InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: () => JarvisTheme.setAccent(entry.value),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: entry.value.withValues(alpha: active ? 0.2 : 0.08),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: entry.value.withValues(alpha: active ? 0.9 : 0.3), width: active ? 1.5 : 1),
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Container(width: 12, height: 12, decoration: BoxDecoration(color: entry.value, shape: BoxShape.circle)),
                              const SizedBox(width: 7),
                              Text(entry.key),
                            ]),
                          ),
                        );
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                const Text('يغيّر هذا ألوان JARVIS وأشرطة النظام أثناء عرض التطبيق فقط؛ لا يستبدل واجهة Samsung One UI.', textDirection: TextDirection.rtl, style: TextStyle(color: Color(0xFF9AA8B5), height: 1.45, fontSize: 12)),
              ]),
            ),
          ),
          const SizedBox(height: 21),
          _sectionTitle('أزرار وواجهة النظام', Icons.smartphone_rounded),
          const SizedBox(height: 7),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Row(children: [
                  Icon(_assistantEnabled ? Icons.check_circle_rounded : Icons.touch_app_outlined, color: _assistantEnabled ? Colors.greenAccent : Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 9),
                  const Expanded(child: Text('مساعد زر Home', textDirection: TextDirection.rtl, style: TextStyle(fontWeight: FontWeight.w700))),
                  Text(_assistantEnabled ? 'مفعّل' : 'غير مفعّل', style: TextStyle(fontSize: 11, color: _assistantEnabled ? Colors.greenAccent : const Color(0xFF9AA8B5))),
                ]),
                const SizedBox(height: 7),
                const Text('اطلب من Android تعيين JARVIS كمساعد افتراضي. بعدها، إذا كان إصدار One UI يدعمها، اضغط مطولًا زر الدائرة Home في شريط التنقل لفتح نافذة JARVIS العائمة.', textDirection: TextDirection.rtl, style: TextStyle(color: Color(0xFF9AA8B5), fontSize: 12, height: 1.45)),
                const SizedBox(height: 9),
                Align(alignment: Alignment.centerRight, child: FilledButton.tonal(onPressed: _loading ? null : () => _requestSystemRole(assistant: true), child: Text(_assistantEnabled ? 'إعادة اختيار المساعد' : 'تعيين JARVIS كمساعد'))),
                const Divider(height: 22),
                Row(children: [
                  Icon(_homeEnabled ? Icons.check_circle_rounded : Icons.home_outlined, color: _homeEnabled ? Colors.greenAccent : Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 9),
                  const Expanded(child: Text('الشاشة الرئيسية JARVIS', textDirection: TextDirection.rtl, style: TextStyle(fontWeight: FontWeight.w700))),
                  Text(_homeEnabled ? 'مفعّلة' : 'اختياري', style: TextStyle(fontSize: 11, color: _homeEnabled ? Colors.greenAccent : const Color(0xFF9AA8B5))),
                ]),
                const SizedBox(height: 7),
                const Text('هذا الخيار يبدّل تطبيق Home فقط إلى مشغّل JARVIS مع بحث وتشغيل التطبيقات؛ لا يغيّر لوحة الإشعارات أو الإعدادات السريعة أو شاشة القفل في One UI.', textDirection: TextDirection.rtl, style: TextStyle(color: Color(0xFF9AA8B5), fontSize: 12, height: 1.45)),
                const SizedBox(height: 9),
                Align(alignment: Alignment.centerRight, child: OutlinedButton(onPressed: _loading ? null : () => _requestSystemRole(assistant: false), child: Text(_homeEnabled ? 'إدارة تطبيق Home' : 'تجربة واجهة JARVIS الرئيسية'))),
              ]),
            ),
          ),
          const SizedBox(height: 21),
          _sectionTitle('مفاتيح الذكاء الاصطناعي', Icons.key_outlined),
          const SizedBox(height: 7),
          _keyCard(
            title: 'Groq · الأساسي',
            model: AiService.groqModel,
            controller: _groqController,
            configured: _hasGroq,
            visible: _showGroq,
            onVisibility: () => setState(() => _showGroq = !_showGroq),
            onSave: () => _saveKey(groq: true),
            onDelete: () => _deleteKey(groq: true),
          ),
          _keyCard(
            title: 'Gemini · الاحتياطي',
            model: AiService.geminiModel,
            controller: _geminiController,
            configured: _hasGemini,
            visible: _showGemini,
            onVisibility: () => setState(() => _showGemini = !_showGemini),
            onSave: () => _saveKey(groq: false),
            onDelete: () => _deleteKey(groq: false),
          ),
          if (_loading || _saving) const Padding(padding: EdgeInsets.all(8), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFF302716), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFF8F6D36).withValues(alpha: 0.4))),
            child: const Text('المفاتيح تُخزّن مشفرة على هذا الجهاز ولا تُضمّن في كود المستودع. لكن مفتاح API داخل أي تطبيق عميل قد يُستخرج من جهاز مخترق أو نسخة معدّلة؛ استخدم مفاتيح محدودة للتجربة الشخصية، وللنشر العام استخدم خادمًا وسيطًا.', textDirection: TextDirection.rtl, style: TextStyle(color: Color(0xFFE4D6BB), height: 1.5, fontSize: 12)),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.speed_rounded, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 10),
                const Expanded(child: Text('الحركات والقوائم هنا خفيفة لتقليل العمل على الجهاز. لا يستطيع تطبيق عادي ضمان صفر لاق أو تعديل واجهة النظام كاملة؛ سلاسة الألعاب تعتمد أيضًا على الحمل والحرارة وإعدادات الهاتف.', textDirection: TextDirection.rtl, style: TextStyle(color: Color(0xFF9AA8B5), height: 1.45, fontSize: 12))),
              ]),
            ),
          ),
        ],
      );

  Widget _sectionTitle(String title, IconData icon) => Row(
        children: [
          Icon(icon, size: 19, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ],
      );

  Widget _keyCard({
    required String title,
    required String model,
    required TextEditingController controller,
    required bool configured,
    required bool visible,
    required VoidCallback onVisibility,
    required VoidCallback onSave,
    required VoidCallback onDelete,
  }) => Card(
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Row(children: [
              Icon(configured ? Icons.check_circle_outline : Icons.radio_button_unchecked, size: 19, color: configured ? Colors.greenAccent : const Color(0xFF8997A4)),
              const SizedBox(width: 8),
              Expanded(child: Text(title, textDirection: TextDirection.rtl, style: const TextStyle(fontWeight: FontWeight.w700))),
              Text(configured ? 'مضبوط' : 'غير مضبوط', style: TextStyle(fontSize: 11, color: configured ? Colors.greenAccent : const Color(0xFF8997A4))),
            ]),
            const SizedBox(height: 3),
            Align(alignment: Alignment.centerRight, child: Text('النموذج: $model', style: const TextStyle(color: Color(0xFF8997A4), fontSize: 11))),
            const SizedBox(height: 11),
            TextField(
              controller: controller,
              obscureText: !visible,
              autocorrect: false,
              enableSuggestions: false,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                hintText: configured ? 'أدخل مفتاحًا جديدًا للاستبدال' : 'ألصق مفتاح API هنا',
                hintStyle: const TextStyle(fontSize: 12),
                suffixIcon: IconButton(onPressed: onVisibility, icon: Icon(visible ? Icons.visibility_off : Icons.visibility)),
              ),
            ),
            const SizedBox(height: 9),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              if (configured) TextButton(onPressed: _saving ? null : onDelete, child: const Text('حذف المفتاح')),
              const SizedBox(width: 6),
              FilledButton.tonal(onPressed: _saving ? null : onSave, child: const Text('حفظ بأمان')),
            ]),
          ]),
        ),
      );
}
