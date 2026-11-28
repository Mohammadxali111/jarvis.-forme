import 'package:flutter/material.dart';

import 'ai_service.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key, this.initialPrompt, this.onPromptConsumed});

  final String? initialPrompt;
  final VoidCallback? onPromptConsumed;

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _service = AiService();
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _queueInitialPrompt(widget.initialPrompt);
  }

  @override
  void didUpdateWidget(covariant AiChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialPrompt != oldWidget.initialPrompt) {
      _queueInitialPrompt(widget.initialPrompt);
    }
  }

  void _queueInitialPrompt(String? prompt) {
    if (prompt == null || prompt.trim().isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _send(prompt);
      widget.onPromptConsumed?.call();
    });
  }

  Future<void> _send([String? override]) async {
    final prompt = (override ?? _controller.text).trim();
    if (prompt.isEmpty || _sending) return;
    _controller.clear();
    setState(() {
      _messages.add(_ChatMessage(text: prompt, isUser: true));
      _sending = true;
    });
    _scrollToBottom();
    final history = _messages
        .where((message) => message.error == null)
        .take(_messages.length - 1)
        .map((message) => {
              'role': message.isUser ? 'user' : 'assistant',
              'content': message.text,
            })
        .toList();
    try {
      final reply = await _service.ask(
        prompt: prompt,
        history: history,
        systemInstruction:
            'أنت JARVIS، مساعد تقني عربي موجز وعملي. عند تقييم تطبيق Android، لا تدّع معرفة آمنة بحزمة نظام من اسمها فقط. اشرح المخاطر، ولا تنفذ إزالة أو تعدل الجهاز. ذكّر المستخدم أن تصنيف الحزم الاسترشادي ليس ضمانًا.',
      );
      if (!mounted) return;
      setState(() => _messages.add(_ChatMessage(text: reply.text, isUser: false, provider: reply.provider)));
    } catch (error) {
      if (!mounted) return;
      setState(() => _messages.add(_ChatMessage(
            text: error is AiServiceException ? error.message : 'حدث خطأ غير متوقع أثناء الاتصال.',
            isUser: false,
            error: true,
          )));
    } finally {
      if (mounted) {
        setState(() => _sending = false);
        _scrollToBottom();
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(Icons.auto_awesome, color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('مساعد JARVIS', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    SizedBox(height: 2),
                    Text('Groq أساسي · Gemini احتياطي', style: TextStyle(color: Color(0xFF9AA8B5), fontSize: 12)),
                  ]),
                ),
              ],
            ),
          ),
          Expanded(
            child: _messages.isEmpty
                ? _emptyState()
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
                    itemCount: _messages.length + (_sending ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) return const _TypingIndicator();
                      return _MessageBubble(message: _messages[index]);
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      minLines: 1,
                      maxLines: 5,
                      textDirection: TextDirection.rtl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                        hintText: 'اكتب سؤالك…',
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 52,
                    width: 52,
                    child: FilledButton(
                      onPressed: _sending ? null : _send,
                      style: FilledButton.styleFrom(padding: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17))),
                      child: _sending
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.arrow_upward_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );

  Widget _emptyState() => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.forum_outlined, size: 42, color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.8)),
              const SizedBox(height: 14),
              const Text('اسأل JARVIS', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              const Text('يمكنك سؤاله عن التطبيقات أو الهاتف. الردود استشارية فقط ولا تحذف أي تطبيق تلقائيًا.', textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: TextStyle(color: Color(0xFF9AA8B5), height: 1.5)),
              const SizedBox(height: 16),
              ActionChip(
                avatar: const Icon(Icons.security_outlined, size: 17),
                label: const Text('كيف أراجع تطبيق نظام؟'),
                onPressed: () => _send('كيف أراجع تطبيق نظام قبل إزالته؟'),
              ),
            ],
          ),
        ),
      );
}

class _ChatMessage {
  const _ChatMessage({required this.text, required this.isUser, this.provider, this.error});

  final String text;
  final bool isUser;
  final String? provider;
  final bool? error;
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final _ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final color = message.isUser
        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.16)
        : const Color(0xFF111922);
    return Align(
      alignment: message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.84),
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 9),
        decoration: BoxDecoration(
          color: message.error == true ? const Color(0xFF381B22) : color,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SelectableText(message.text, textDirection: TextDirection.rtl, style: const TextStyle(height: 1.48)),
            if (message.provider != null) ...[
              const SizedBox(height: 7),
              Text('الرد عبر ${message.provider}', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 10)),
            ],
          ],
        ),
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) => const Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      );
}
