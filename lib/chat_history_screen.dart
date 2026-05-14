import 'package:flutter/material.dart';
import 'package:assistant_app/db_helper.dart';
import 'package:assistant_app/message.dart';

class ChatHistoryScreen extends StatefulWidget {
  final Function(List<Message>) onLoadChat;

  const ChatHistoryScreen({super.key, required this.onLoadChat});

  @override
  State<ChatHistoryScreen> createState() => _ChatHistoryScreenState();
}

class _ChatHistoryScreenState extends State<ChatHistoryScreen> {
  List<Map<String, dynamic>> chatSessions = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadChatSessions();
  }

  void _loadChatSessions() async {
    final sessions = await DBHelper.getChatSessions();
    setState(() {
      chatSessions = sessions;
      isLoading = false;
    });
  }

  void _loadChatSession(int sessionId) async {
    final messages = await DBHelper.getMessagesForSession(sessionId);
    if (mounted) {
      widget.onLoadChat(messages);
      Navigator.pop(context);
    }
  }

  void _deleteChatSession(int sessionId, int index) async {
    await DBHelper.deleteChatSession(sessionId);
    if (mounted) {
      setState(() {
        chatSessions.removeAt(index);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Chat session deleted',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.black.withOpacity(0.8),
        ),
      );
    }
  }

  String _formatDate(String dateString) {
    final date = DateTime.parse(dateString);
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays == 0) {
      return 'Today ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      // Same background as main app
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/download.jpeg'),
          fit: BoxFit.cover,
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent, // Make scaffold transparent
        appBar: AppBar(
          title: const Text(
            'Chat History',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: Colors.black,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  color: Color.fromARGB(255, 3, 230, 255), // Match your theme
                ),
              )
            : chatSessions.isEmpty
                ? const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.history,
                          size: 64,
                          color: Color.fromARGB(255, 3, 230, 255),
                        ),
                        SizedBox(height: 16),
                        Text(
                          'No chat history yet',
                          style: TextStyle(
                            fontSize: 18,
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Start a conversation to see it here',
                          style: TextStyle(
                            fontSize: 14,
                            color: Color.fromARGB(255, 0, 230, 243),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: chatSessions.length,
                    itemBuilder: (context, index) {
                      final session = chatSessions[index];
                      return Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: TweenAnimationBuilder(
                          tween: Tween<double>(begin: 0, end: 2 * 3.14),
                          duration: const Duration(seconds: 3),
                          builder: (context, angle, _) {
                            return Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                gradient: SweepGradient(
                                  startAngle: 0,
                                  endAngle: 3.14 * 2,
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
                                decoration: BoxDecoration(
                                  color: Colors.black.withOpacity(0.9),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 8,
                                  ),
                                  leading: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color.fromARGB(255, 50, 201, 238),
                                          Color.fromARGB(255, 3, 230, 255),
                                        ],
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.chat_bubble_outline,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                  title: Text(
                                    session['title'],
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  subtitle: Text(
                                    _formatDate(session['updated_at']),
                                    style: const TextStyle(
                                      color: Color.fromARGB(255, 0, 230, 243),
                                      fontSize: 12,
                                    ),
                                  ),
                                  trailing: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.red.withOpacity(0.1),
                                      border: Border.all(
                                        color: Colors.red,
                                        width: 1,
                                      ),
                                    ),
                                    child: IconButton(
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: Colors.red,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        showDialog(
                                          context: context,
                                          builder: (BuildContext context) {
                                            return AlertDialog(
                                              backgroundColor: Colors.black.withOpacity(0.9),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(12),
                                                side: const BorderSide(
                                                  color: Color.fromARGB(255, 50, 201, 238),
                                                  width: 2,
                                                ),
                                              ),
                                              title: const Text(
                                                'Delete Chat',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              content: const Text(
                                                'Are you sure you want to delete this chat session?',
                                                style: TextStyle(
                                                  color: Color.fromARGB(255, 0, 230, 243),
                                                ),
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed: () => Navigator.pop(context),
                                                  child: const Text(
                                                    'Cancel',
                                                    style: TextStyle(
                                                      color: Color.fromARGB(255, 0, 230, 243),
                                                    ),
                                                  ),
                                                ),
                                                TextButton(
                                                  onPressed: () {
                                                    _deleteChatSession(session['id'], index);
                                                    Navigator.pop(context);
                                                  },
                                                  child: const Text(
                                                    'Delete',
                                                    style: TextStyle(
                                                      color: Colors.red,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                  onTap: () => _loadChatSession(session['id']),
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
