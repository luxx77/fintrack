import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../../core/network/dio_client.dart';
import '../models/chat_message.dart';

part 'chat_state.dart';

class ChatCubit extends Cubit<ChatState> {
  final DioClient _dioClient;
  final AudioRecorder _recorder = AudioRecorder();
  String? _recordingPath;
  // parallel list with actual transcripts for LLM context (display shows "🎤 Voice message")
  final List<Map<String, String>> _llmHistory = [];

  ChatCubit(this._dioClient) : super(ChatIdle([]));

  List<ChatMessage> get _messages {
    final s = state;
    return switch (s) {
      ChatIdle() => s.messages,
      ChatRecording() => s.messages,
      ChatProcessing() => s.messages,
      ChatError() => s.messages,
    };
  }

  Future<void> startRecording() async {
    final hasPermission = await _recorder.hasPermission();
    if (!hasPermission) {
      emit(ChatError(_messages, 'Microphone permission denied'));
      return;
    }

    final dir = await getTemporaryDirectory();
    _recordingPath = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

    await _recorder.start(
      const RecordConfig(encoder: AudioEncoder.aacLc, sampleRate: 16000),
      path: _recordingPath!,
    );
    emit(ChatRecording(List.from(_messages)));
  }

  Future<void> stopAndSend() async {
    await _recorder.stop();
    final filePath = _recordingPath;
    if (filePath == null || !File(filePath).existsSync()) {
      emit(ChatIdle(List.from(_messages)));
      return;
    }
    if (File(filePath).lengthSync() < 1000) {
      emit(ChatError(_messages, 'Recording too short or empty'));
      return;
    }

    final updatedMessages = List<ChatMessage>.from(_messages)
      ..add(ChatMessage(
        role: 'user',
        content: '🎤 Voice message',
        audioPath: filePath,
        timestamp: DateTime.now(),
      ));

    emit(ChatProcessing(updatedMessages));

    try {
      final formData = FormData.fromMap({
        'audio': await MultipartFile.fromFile(filePath, filename: 'voice.m4a'),
        'history': jsonEncode(_llmHistory),
      });

      final response = await _dioClient.dio.post('/chat/voice', data: formData);
      final reply = response.data['reply'] as String? ?? '';
      final transcript = response.data['transcript'] as String? ?? '🎤 Voice message';

      _llmHistory
        ..add({'role': 'user', 'content': transcript})
        ..add({'role': 'assistant', 'content': reply});

      final withReply = List<ChatMessage>.from(updatedMessages)
        ..add(ChatMessage(
          role: 'assistant',
          content: reply,
          timestamp: DateTime.now(),
        ));

      emit(ChatIdle(withReply));
    } catch (e) {
      emit(ChatError(updatedMessages, e.toString()));
    }
  }

  void clearError() {
    if (state is ChatError) {
      emit(ChatIdle((state as ChatError).messages));
    }
  }

  @override
  Future<void> close() {
    _recorder.dispose();
    return super.close();
  }
}
