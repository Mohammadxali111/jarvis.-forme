import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class JarvisLauncherScreen extends StatefulWidget {
  const JarvisLauncherScreen({super.key, required this.onOpenManager});

  final VoidCallback onOpenManager;

  @override
  State<JarvisLauncherScreen> createState() => _JarvisLauncherScreenState();
}

class _JarvisLauncherScreenState extends State<JarvisLauncherScreen> {
  static const _channel = MethodChannel('com.jarvis/device');
  List<Map<String, String>> _apps = [];
  String _query = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  Future<void> _loadApps() async {
    try {
      final result = await _channel.invokeMethod<List<dynamic>>('listLaunchableApps') ?? [];
      if (!mounted) return;
      setState(() {
        _apps = result.map((item) => Map<String, String>.from(item as Map)).toList();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, String>> get _filteredApps => _apps.where((app) =>
      (app['label'] ?? '').toLowerCase().contains(_query.toLowerCase()) ||
      (app['packageName'] ?? '').toLowerCase().contains(_query.toLowerCase())).toList(growable: false);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final time = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
              sliver: SliverToBoxAdapter(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Row(children: [
                  IconButton(onPressed: widget.onOpenManager, tooltip: 'إدارة JARVIS', icon: const Icon(Icons.settings_suggest_outlined)),
                  const Spacer(),
                  Text(time, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w300, letterSpacing: 1.5)),
                ]),
                const SizedBox(height: 2),
                Text('JARVIS HOME', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 2.3)),
                const SizedBox(height: 20),
                TextField(
                  onChanged: (value) => setState(() => _query = value.trim()),
                  textDirection: TextDirection.rtl,
                  decoration: const InputDecoration(hintText: 'ابحث عن تطبيق', prefixIcon: Icon(Icons.search_rounded)),
                ),
              ])),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
              sliver: _loading
                  ? const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
                  : _filteredApps.isEmpty
                      ? const SliverFillRemaining(hasScrollBody: false, child: Center(child: Text('لا توجد تطبيقات قابلة للتشغيل', textDirection: TextDirection.rtl)))
                      : SliverGrid.builder(
                          itemCount: _filteredApps.length,
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 4,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 7,
                            childAspectRatio: 0.82,
                          ),
                          itemBuilder: (context, index) {
                            final app = _filteredApps[index];
                            final colors = [
                              Theme.of(context).colorScheme.primary,
                              const Color(0xFF7ED4B6),
                              const Color(0xFFC1A6FF),
                              const Color(0xFFFFBE78),
                            ];
                            final color = colors[index % colors.length];
                            final label = app['label'] ?? 'تطبيق';
                            return InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () async {
                                try {
                                  await _channel.invokeMethod<bool>('launchPackage', {'packageName': app['packageName']});
                                } catch (_) {}
                              },
                              child: Column(children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: color.withValues(alpha: 0.18)),
                                  ),
                                  child: Center(child: Text(label.trim().isNotEmpty ? label.trim().characters.first.toUpperCase() : '•', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color))),
                                ),
                                const SizedBox(height: 6),
                                Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: const TextStyle(fontSize: 10.5, height: 1.2)),
                              ]),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
