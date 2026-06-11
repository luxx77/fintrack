part of 'chat_cubit.dart';

sealed class ChatState {}

final class ChatIdle extends ChatState {
  final List<ChatMessage> messages;
  ChatIdle(this.messages);
}

final class ChatRecording extends ChatState {
  final List<ChatMessage> messages;
  ChatRecording(this.messages);
}

final class ChatProcessing extends ChatState {
  final List<ChatMessage> messages;
  ChatProcessing(this.messages);
}

final class ChatError extends ChatState {
  final List<ChatMessage> messages;
  final String error;
  ChatError(this.messages, this.error);
}
