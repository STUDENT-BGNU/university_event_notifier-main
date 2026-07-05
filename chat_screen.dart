import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/chat_message.dart';
import '../services/admin_service.dart';
import '../providers/auth_provider.dart';

class ChatScreen extends StatefulWidget {
  final String otherUserId;
  final String otherUserName;

  const ChatScreen({
    super.key,
    required this.otherUserId,
    required this.otherUserName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  bool _isSending = false;
  List<ChatMessage> _localMessages = [];

  @override
  void initState() {
    super.initState();
    _loadLocalMessages();
    WidgetsBinding.instance.addPostFrameCallback((_) => _markRead());
  }

  void _markRead() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final String currentUserId = authProvider.user?.email?.trim().toLowerCase() ?? '';
    final String adminEmail = 'noreenaslam.edu11@gmail.com';
    final bool isAdmin = currentUserId == adminEmail;
    
    // The student email is needed to find the ChatRequest
    final String studentEmail = isAdmin ? widget.otherUserId : currentUserId;
    AdminService.markMessagesAsRead(studentEmail, isAdmin: isAdmin);
  }

  Future<void> _loadLocalMessages() async {
    final String adminId = 'noreenaslam.edu11@gmail.com';
    // We need to know who is the current user to get the local key
    // For now, let's delay this until build or pass it.
    // Actually, I can get it from Provider in a bit.
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final currentUser = authProvider.user;

    if (currentUser == null) {
      return const Scaffold(body: Center(child: Text('Please login to chat.')));
    }

    final String adminId = 'noreenaslam.edu11@gmail.com'; 
    final String currentUserId = currentUser.email?.trim().toLowerCase() ?? '';

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.otherUserName),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF5F2C82), Color(0xFF49A09D)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      backgroundColor: const Color(0xFFECE5DD), // WhatsApp-like background color
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: AdminService.getMergedMessages(currentUserId, widget.otherUserId),
              builder: (context, snapshot) {
                final messages = snapshot.data ?? [];

                if (messages.isEmpty && snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (messages.isEmpty) {
                  return const Center(child: Text('No messages yet. Say hi!'));
                }
                
                // Auto-scroll to bottom
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (_scrollController.hasClients) {
                    _scrollController.animateTo(
                      _scrollController.position.maxScrollExtent,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    );
                  }
                  _markRead(); // Mark read when new messages arrive while chat is open
                });

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    final isMe = msg.senderId == currentUserId;
                    final time = "${msg.timestamp.hour}:${msg.timestamp.minute.toString().padLeft(2, '0')}";

                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isMe ? const Color(0xFFE1FFC7) : Colors.white, // WhatsApp-like Green for me, White for others
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(12),
                            topRight: const Radius.circular(12),
                            bottomLeft: isMe ? const Radius.circular(12) : Radius.zero,
                            bottomRight: isMe ? Radius.zero : const Radius.circular(12),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 2,
                              offset: const Offset(0, 1),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              msg.text,
                              style: const TextStyle(
                                color: Colors.black87,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              time,
                              style: TextStyle(
                                color: Colors.black54,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          _buildMessageInput(currentUserId),
        ],
      ),
    );
  }

  void _syncToLocal(ChatMessage msg) async {
    final String adminId = 'noreenaslam.edu11@gmail.com';
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final String currentUserId = authProvider.user?.email?.trim().toLowerCase() ?? '';
    final String chatId = AdminService.getChatId(currentUserId, widget.otherUserId);
    
    final locals = await AdminService.getLocalMessages(currentUserId, widget.otherUserId);
    if (!locals.any((m) => m.id == msg.id || (m.timestamp.isAtSameMomentAs(msg.timestamp) && m.text == msg.text))) {
      await AdminService.saveChatMessageToLocal(msg.copyWith(chatId: chatId));
    }
  }

  Widget _buildMessageInput(String senderId) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              decoration: InputDecoration(
                hintText: 'Type a message...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(25),
                  borderSide: BorderSide.none,
                ),
                filled: true,
                fillColor: Colors.grey[100],
                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 10),
          CircleAvatar(
            backgroundColor: _isSending ? Colors.grey : const Color(0xFF5F2C82),
            child: IconButton(
              icon: const Icon(Icons.send, color: Colors.white),
              onPressed: _isSending ? null : () => _sendMessage(senderId),
            ),
          ),
        ],
      ),
    );
  }

  void _sendMessage(String senderId) async {
    if (_messageController.text.trim().isEmpty || _isSending) return;

    setState(() => _isSending = true);

    final String adminId = 'noreenaslam.edu11@gmail.com';
    final String receiverId = (senderId == adminId) ? widget.otherUserId : adminId;
    final String currentChatId = AdminService.getChatId(senderId, receiverId);

    final message = ChatMessage(
      id: '',
      chatId: currentChatId,
      senderId: senderId,
      receiverId: receiverId,
      text: _messageController.text.trim(),
      timestamp: DateTime.now(),
    );

    try {
      await AdminService.sendMessage(message);
      _messageController.clear();
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }
}
