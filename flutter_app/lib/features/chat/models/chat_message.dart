class ChatMessage {
  final String role;
  final String content;
  final DateTime timestamp;
  final String? audioPath;

  const ChatMessage({
    required this.role,
    required this.content,
    required this.timestamp,
    this.audioPath,
  });
}
