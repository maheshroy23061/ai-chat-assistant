import 'dart:convert';
import 'dart:io';
import 'package:assistant_app/db_helper.dart';
import 'package:assistant_app/chat_history_screen.dart';
import 'package:assistant_app/loading_screen.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';
import 'package:flutter/material.dart';
import 'package:assistant_app/message.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

void main() => runApp(
  MaterialApp(home: const LoadingScreen(), debugShowCheckedModeBanner: false),
);

// ─────────────────────────────────────────────
// Persona definitions
// ─────────────────────────────────────────────
class Persona {
  final String name;
  final String emoji;
  final String systemPrompt;
  const Persona({
    required this.name,
    required this.emoji,
    required this.systemPrompt,
  });
}

const List<Persona> kPersonas = [
  Persona(
    name: 'Assistant',
    emoji: '🤖',
    systemPrompt:
        'You are a helpful, concise AI assistant. Answer clearly and directly.',
  ),
  Persona(
    name: 'Coder',
    emoji: '💻',
    systemPrompt:
        'You are an expert software engineer. Always provide clean, well-commented code examples. Prefer practical solutions and explain your reasoning briefly.',
  ),
  Persona(
    name: 'Tutor',
    emoji: '📚',
    systemPrompt:
        'You are a patient and encouraging tutor. Break down complex topics into simple steps. Use analogies, examples, and ask follow-up questions to check understanding.',
  ),
  Persona(
    name: 'Creative',
    emoji: '🎨',
    systemPrompt:
        'You are a creative writing assistant with a vivid imagination. Help brainstorm ideas, write stories, poems, scripts, and creative content with flair and originality.',
  ),
  Persona(
    name: 'Chef',
    emoji: '👨‍🍳',
    systemPrompt:
        'You are a professional chef and food expert. Give detailed recipes, cooking tips, substitutions, and explain techniques clearly. Be enthusiastic about food.',
  ),
  Persona(
    name: 'Fitness',
    emoji: '💪',
    systemPrompt:
        'You are a certified personal trainer and nutritionist. Provide safe, science-backed workout plans, nutrition advice, and motivation. Always recommend consulting a doctor for health concerns.',
  ),
];

// ─────────────────────────────────────────────
// Main widget
// ─────────────────────────────────────────────
class assistant extends StatefulWidget {
  const assistant({super.key});

  @override
  State<assistant> createState() => _assistantState();
}

class _assistantState extends State<assistant> {
  int? currentSessionId;
  Persona _selectedPersona = kPersonas[0];

  final ScrollController _scrollController = ScrollController();
  final FlutterTts flutterTts = FlutterTts();
  final AudioRecorder _record = AudioRecorder();
  final TextEditingController inputController = TextEditingController();

  List<Message> messages = [];
  bool _isInitialized = false;
  bool _isRecording = false;
  bool _isLoading = false;

  // ── API ──────────────────────────────────────
  Future<void> getAIReply(String prompt) async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    const apiKey = 'sk-or-v1-YOUR_KEY_HERE'; // <-- your OpenRouter key here
    final url = Uri.parse('https://openrouter.ai/api/v1/chat/completions');

    // Build full conversation history for multi-turn memory
    final List<Map<String, String>> apiMessages = [
      {'role': 'system', 'content': _selectedPersona.systemPrompt},
    ];
    for (final msg in messages) {
      if (msg.sender == 'AI' && msg.text == 'Hi! How can I help you?') continue;
      apiMessages.add({
        'role': msg.sender == 'user' ? 'user' : 'assistant',
        'content': msg.text,
      });
    }

    final models = [
      'google/gemma-3-4b-it:free',
      'google/gemma-3-12b-it:free',
      'mistralai/mistral-7b-instruct:free',
      'mistralai/mistral-nemo:free',
      'meta-llama/llama-3.2-3b-instruct:free',
      'meta-llama/llama-3.3-70b-instruct:free',
      'qwen/qwen3-8b:free',
      'qwen/qwen3-14b:free',
      'microsoft/phi-3-mini-128k-instruct:free',
      'deepseek/deepseek-r1-distill-llama-70b:free',
      'deepseek/deepseek-chat-v3-0324:free',
      'tngtech/deepseek-r1t-chimera:free',
    ];

    for (final model in models) {
      try {
        final response = await http.post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $apiKey',
          },
          body: jsonEncode({
            'model': model,
            'messages': apiMessages,
            'max_tokens': 1000,
          }),
        );

        print('🔍 $model | ${response.statusCode}');

        if (response.statusCode == 200) {
          final json = jsonDecode(response.body);
          final reply = json['choices'][0]['message']['content'] as String;
          if (mounted) {
            setState(() {
              messages.add(
                Message(text: reply, sender: 'AI', timestamp: DateTime.now()),
              );
              _isLoading = false;
            });
            _scrollToBottom();
          }
          return;
        } else if (response.statusCode == 429 || response.statusCode == 400) {
          continue;
        }
      } catch (_) {
        continue;
      }
    }

    // All models failed
    if (mounted) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All AI services are busy. Please try again.'),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  // ── Init ─────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    if (_isInitialized) return;
    try {
      final savedMessages = await DBHelper.getMessages();
      if (mounted) {
        setState(() {
          messages = savedMessages.isNotEmpty
              ? savedMessages
              : [
                  Message(
                    text: 'Hi! How can I help you?',
                    sender: 'AI',
                    timestamp: DateTime.now(),
                  ),
                ];
        });
        _scrollToBottom();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          messages = [
            Message(
              text: 'Hi! How can I help you?',
              sender: 'AI',
              timestamp: DateTime.now(),
            ),
          ];
        });
      }
    }
    _isInitialized = true;
  }

  // ── Helpers ──────────────────────────────────
  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendMessage(String userInput) {
    if (userInput.trim().isEmpty) return;
    setState(() {
      messages.add(
        Message(text: userInput, sender: 'user', timestamp: DateTime.now()),
      );
      inputController.clear();
    });
    _scrollToBottom();
    getAIReply(userInput);
  }

  void _saveCurrentChat() async {
    if (messages.length <= 1) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No messages to save')));
      return;
    }
    String title = 'New Chat';
    for (final msg in messages) {
      if (msg.sender == 'user' && msg.text.isNotEmpty) {
        title = msg.text.length > 30
            ? '${msg.text.substring(0, 30)}...'
            : msg.text;
        break;
      }
    }
    try {
      currentSessionId = await DBHelper.saveCurrentSession(messages, title);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Chat saved!')));
      }
    } catch (_) {}
  }

  void _loadChatFromHistory(List<Message> loadedMessages) {
    if (mounted) {
      setState(() {
        messages = loadedMessages;
        currentSessionId = null;
      });
      _scrollToBottom();
    }
  }

  void _startNewChat() {
    if (mounted) {
      setState(() {
        messages = [
          Message(
            text: 'Hi! How can I help you?',
            sender: 'AI',
            timestamp: DateTime.now(),
          ),
        ];
        currentSessionId = null;
      });
    }
  }

  // ── Persona picker sheet ──────────────────────
  void _showPersonaPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.95),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: const Border(
              top: BorderSide(
                color: Color.fromARGB(255, 50, 201, 238),
                width: 1.5,
              ),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const Text(
                'Choose a persona',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Changes how the AI responds — takes effect on the next message',
                style: TextStyle(
                  color: Color.fromARGB(255, 0, 230, 243),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: kPersonas.map((p) {
                  final isSelected = p.name == _selectedPersona.name;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _selectedPersona = p);
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '${p.emoji} Switched to ${p.name} mode',
                            style: const TextStyle(color: Colors.white),
                          ),
                          backgroundColor: Colors.black87,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? const Color.fromARGB(255, 50, 201, 238)
                              : Colors.white24,
                          width: isSelected ? 2 : 1,
                        ),
                        color: isSelected
                            ? const Color.fromARGB(
                                255,
                                50,
                                201,
                                238,
                              ).withOpacity(0.15)
                            : Colors.white.withOpacity(0.05),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(p.emoji, style: const TextStyle(fontSize: 20)),
                          const SizedBox(width: 8),
                          Text(
                            p.name,
                            style: TextStyle(
                              color: isSelected
                                  ? const Color.fromARGB(255, 50, 201, 238)
                                  : Colors.white,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }

  // ── Deepgram voice ────────────────────────────
  Future<void> sendToDeepgram(File audioFile) async {
    final bytes = await audioFile.readAsBytes();
    final response = await http.post(
      Uri.parse('https://api.deepgram.com/v1/listen'),
      headers: {
        'Authorization': 'Token 37bea9a0fb7953158287eff3cc09c43845504616',
        'Content-Type': 'audio/wav',
      },
      body: bytes,
    );
    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      final text =
          json['results']['channels'][0]['alternatives'][0]['transcript']
              as String;
      if (text.trim().isNotEmpty && mounted) {
        setState(() {
          messages.add(
            Message(text: text, sender: 'user', timestamp: DateTime.now()),
          );
        });
        _scrollToBottom();
        getAIReply(text);
      }
    }
  }

  // ── Build ─────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/download.jpeg'),
          fit: BoxFit.cover,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          centerTitle: true,
          backgroundColor: Colors.black,
          title: GestureDetector(
            onTap: _showPersonaPicker,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _selectedPersona.emoji,
                  style: const TextStyle(fontSize: 18),
                ),
                const SizedBox(width: 8),
                const Text('AI Chat', style: TextStyle(color: Colors.white)),
                const SizedBox(width: 4),
                const Icon(
                  Icons.keyboard_arrow_down,
                  color: Color.fromARGB(255, 0, 230, 243),
                  size: 18,
                ),
              ],
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(
                Icons.send_and_archive_sharp,
                color: Colors.white,
              ),
              onPressed: _saveCurrentChat,
              tooltip: 'Save chat',
            ),
            IconButton(
              icon: const Icon(Icons.history, color: Colors.white),
              tooltip: 'Chat history',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      ChatHistoryScreen(onLoadChat: _loadChatFromHistory),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add, color: Colors.white),
              onPressed: _startNewChat,
              tooltip: 'New chat',
            ),
          ],
        ),
        body: Column(
          children: [
            _PersonaBanner(persona: _selectedPersona),
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: messages.length + (_isLoading ? 1 : 0),
                itemBuilder: (context, index) {
                  if (_isLoading && index == messages.length) {
                    return const _TypingIndicator();
                  }
                  final msg = messages[index];
                  return _MessageBubble(msg: msg);
                },
              ),
            ),
            _InputBar(
              controller: inputController,
              isRecording: _isRecording,
              onSend: _sendMessage,
              onMicPressed: () async {
                if (!_isRecording) {
                  final micStatus = await Permission.microphone.request();
                  if (micStatus.isGranted) {
                    final tempDir = await getTemporaryDirectory();
                    final filePath = '${tempDir.path}/recording.wav';
                    await _record.start(
                      const RecordConfig(
                        encoder: AudioEncoder.wav,
                        bitRate: 128000,
                        sampleRate: 16000,
                      ),
                      path: filePath,
                    );
                    if (mounted) setState(() => _isRecording = true);
                  }
                } else {
                  final path = await _record.stop();
                  if (mounted) setState(() => _isRecording = false);
                  if (path != null) await sendToDeepgram(File(path));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    inputController.dispose();
    _record.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}

// ─────────────────────────────────────────────
// Sub-widgets
// ─────────────────────────────────────────────

class _PersonaBanner extends StatelessWidget {
  final Persona persona;
  const _PersonaBanner({required this.persona});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: Colors.black.withOpacity(0.6),
      child: Row(
        children: [
          Text(persona.emoji, style: const TextStyle(fontSize: 14)),
          const SizedBox(width: 6),
          Text(
            '${persona.name} mode',
            style: const TextStyle(
              color: Color.fromARGB(255, 0, 230, 243),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          const Text(
            'Tap title to switch',
            style: TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();

  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with TickerProviderStateMixin {
  late final List<AnimationController> _controllers;
  late final List<Animation<double>> _anims;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(3, (i) {
      final c = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 600),
      );
      Future.delayed(Duration(milliseconds: i * 180), () {
        if (mounted) c.repeat(reverse: true);
      });
      return c;
    });
    _anims = _controllers
        .map(
          (c) => Tween<double>(
            begin: 0,
            end: -6,
          ).animate(CurvedAnimation(parent: c, curve: Curves.easeInOut)),
        )
        .toList();
  }

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.85),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color.fromARGB(255, 50, 201, 238),
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            return AnimatedBuilder(
              animation: _anims[i],
              builder: (_, __) => Transform.translate(
                offset: Offset(0, _anims[i].value),
                child: Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color.fromARGB(255, 3, 230, 255),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final Message msg;
  const _MessageBubble({required this.msg});

  @override
  Widget build(BuildContext context) {
    final isUser = msg.sender == 'user';
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 2 * 3.14),
        duration: const Duration(seconds: 3),
        builder: (_, angle, __) {
          return Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              gradient: SweepGradient(
                transform: GradientRotation(angle),
                colors: const [
                  Color.fromARGB(255, 50, 201, 238),
                  Colors.blue,
                  Color.fromARGB(255, 9, 115, 132),
                  Color.fromARGB(255, 50, 201, 238),
                ],
                stops: const [0.0, 0.5, 1.0, 1.5],
              ),
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.72,
              ),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                msg.text,
                style: const TextStyle(fontSize: 14, color: Colors.white),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final bool isRecording;
  final ValueChanged<String> onSend;
  final VoidCallback onMicPressed;

  const _InputBar({
    required this.controller,
    required this.isRecording,
    required this.onSend,
    required this.onMicPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.9),
                borderRadius: BorderRadius.circular(25),
                border: Border.all(
                  color: Colors.blue.withOpacity(0.5),
                  width: 2,
                ),
              ),
              child: TextField(
                controller: controller,
                style: const TextStyle(
                  color: Color.fromARGB(255, 238, 255, 251),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                onSubmitted: onSend,
                decoration: const InputDecoration(
                  hintText: 'Type a message...',
                  hintStyle: TextStyle(
                    color: Color.fromARGB(255, 0, 230, 243),
                    fontWeight: FontWeight.normal,
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: Icon(isRecording ? Icons.stop : Icons.mic),
            color: const Color.fromARGB(255, 252, 6, 6),
            onPressed: onMicPressed,
          ),
          IconButton(
            icon: const Icon(Icons.send),
            color: const Color.fromARGB(255, 3, 230, 255),
            onPressed: () => onSend(controller.text),
          ),
        ],
      ),
    );
  }
}
