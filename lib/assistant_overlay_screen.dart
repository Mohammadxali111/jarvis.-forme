import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ai_service.dart';

class AssistantOverlayScreen extends StatefulWidget {
  const AssistantOverlayScreen({super.key});

  @override
  State<AssistantOverlayScreen> createState() => _AssistantOverlayScreenState();
}

class _AssistantOverlayScreenState extends State<AssistantOverlayScreen> {
  static const _channel = MethodChannel('com.jarvis/assistant');
  final _service = AiService();
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <_OverlayMessage>[];
  bool _sending = false;

  Future<void> _send() async {
    final prompt = _input.text.trim();
    if (prompt.isEmpty || _sending) return;
    _input.clear();
    setState(() {
      _messages.add(_OverlayMessage(prompt, true));
      _sending = true;
    });
    _scrollDown();
    final history = _messages.length > 1
        ? _messages.take(_messages.length - 1).map((message) => {
              'role': message.isUser ? 'user' : 'assistant',
              'content': message.text,
            }).toList()
        : <Map<String, String>>[];
    try {
      final reply = await _service.ask(
        prompt: prompt,
        history: history,
        systemInstruction: 'أنت مساعد JARVIS عربي موجز. لا تنفذ تغييرات على الجهاز ولا تقرر إزالة تطبيقات. كن واضحًا بشأن عدم اليقين.',
      );
      if (mounted) setState(() => _messages.add(_OverlayMessage(reply.text, false, provider: reply.provider)));
    } catch (error) {
      if (mounted) setState(() => _messages.add(_OverlayMessage(error.toString(), false, isError: true)));
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollDown();
      }
    }
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 180), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _close() async {
    try {
      await _channel.invokeMethod<bool>('dismiss');
    } catch (_) {
      if (mounted) Navigator.of(context).maybePop();
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
              child: Material(
                color: const Color(0xFF101820),
                elevation: 20,
                borderRadius: BorderRadius.circular(26),
                clipBehavior: Clip.antiAlias,
                child: Container(
                  constraints: const BoxConstraints(maxHeight: 560, minHeight: 300),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.28)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 13, 10, 8),
                        child: Row(children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
                            child: Icon(Icons.auto_awesome, color: Theme.of(context).colorScheme.primary, size: 20),
                          ),
                          const SizedBox(width: 10),
                          const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('JARVIS', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                            Text('مساعدك السريع · Groq / Gemini', style: TextStyle(fontSize: 10, color: Color(0xFF9AA8B5))),
                          ])),
                          IconButton(onPressed: _close, tooltip: 'إغلاق', icon: const Icon(Icons.close_rounded)),
                        ]),
                      ),
                      const Divider(height: 1, color: Color(0xFF29343E)),
                      Flexible(
                        child: _messages.isEmpty
                            ? const Center(child: Padding(padding: EdgeInsets.all(22), child: Text('مرحبًا. اكتب سؤالك وسأساعدك.', textDirection: TextDirection.rtl, style: TextStyle(color: Color(0xFFB8C5D0)))))
                            : ListView.builder(
                                controller: _scroll,
                                shrinkWrap: true,
                                padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                                itemCount: _messages.length + (_sending ? 1 : 0),
                                itemBuilder: (context, index) {
                                  if (index == _messages.length) return const Padding(padding: EdgeInsets.all(10), child: Align(alignment: Alignment.centerLeft, child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))));
                                  final message = _messages[index];
                                  return Align(
                                    alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
                                    child: Container(
                                      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
                                      margin: const EdgeInsets.symmetric(vertical: 4),
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                      decoration: BoxDecoration(
                                        color: message.isError ? const Color(0xFF401E27) : message.isUser ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.16) : const Color(0xFF1A2630),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                                        SelectableText(message.text, textDirection: TextDirection.rtl, style: const TextStyle(fontSize: 13, height: 1.4)),
                                        if (message.provider != null) Text(message.provider!, style: TextStyle(fontSize: 9, color: Theme.of(context).colorScheme.primary)),
                                      ]),
                                    ),
                                  );
                                },
                              ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(11, 7, 11, 10),
                        child: Row(children: [
                          Expanded(child: TextField(
                            controller: _input,
                            minLines: 1,
                            maxLines: 3,
                            textDirection: TextDirection.rtl,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            decoration: const InputDecoration(hintText: 'اكتب لـ JARVIS…', contentPadding: EdgeInsets.symmetric(horizontal: 13, vertical: 11)),
                          )),
                          const SizedBox(width: 7),
                          SizedBox(width: 46, height: 46, child: FilledButton(
                            onPressed: _sending ? null : _send,
                            style: FilledButton.styleFrom(padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
                            child: const Icon(Icons.arrow_upward_rounded, size: 21),
                          )),
                        ]),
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

class _OverlayMessage {
  const _OverlayMessage(this.text, this.isUser, {this.provider, this.isError = false});

  final String text;
  final bool isUser;
  final String? provider;
  final bool isError;
}
