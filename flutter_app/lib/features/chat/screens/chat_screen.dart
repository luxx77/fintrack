import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../cubit/chat_cubit.dart';
import '../models/chat_message.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _scrollController = ScrollController();
  final _audioPlayer = AudioPlayer();
  String? _playingPath;
  bool _isPlaying = false;

  @override
  void initState() {
    super.initState();
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (!mounted) return;
      setState(() {
        _isPlaying = state == PlayerState.playing;
        if (state == PlayerState.completed) _playingPath = null;
      });
    });
  }

  Future<void> _togglePlay(String path) async {
    if (_playingPath == path && _isPlaying) {
      await _audioPlayer.pause();
    } else if (_playingPath == path && !_isPlaying) {
      await _audioPlayer.resume();
    } else {
      await _audioPlayer.stop();
      setState(() => _playingPath = path);
      await _audioPlayer.play(DeviceFileSource(path));
    }
  }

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

  @override
  void dispose() {
    _audioPlayer.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Finance Assistant')),
      body: BlocConsumer<ChatCubit, ChatState>(
        listener: (context, state) {
          if (state is ChatRecording) {
            _audioPlayer.stop();
            setState(() {
              _playingPath = null;
              _isPlaying = false;
            });
          }
          if (state is ChatError) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.error),
                action: SnackBarAction(
                  label: 'OK',
                  onPressed: () => context.read<ChatCubit>().clearError(),
                ),
              ),
            );
          }
          _scrollToBottom();
        },
        builder: (context, state) {
          final messages = switch (state) {
            ChatIdle() => state.messages,
            ChatRecording() => state.messages,
            ChatProcessing() => state.messages,
            ChatError() => state.messages,
          };

          final isRecording = state is ChatRecording;
          final isProcessing = state is ChatProcessing;

          String statusText = '';
          if (isRecording) statusText = 'Recording...';
          if (isProcessing) statusText = 'Processing...';

          return Column(
            children: [
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final msg = messages[index];
                    return _ChatBubble(
                      message: msg,
                      isPlaying: _playingPath == msg.audioPath && _isPlaying,
                      isPaused: _playingPath == msg.audioPath && !_isPlaying && msg.audioPath != null,
                      onPlayPause: msg.audioPath != null
                          ? () => _togglePlay(msg.audioPath!)
                          : null,
                    );
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  children: [
                    if (statusText.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          statusText,
                          style: TextStyle(
                            color: isRecording ? Colors.red : Colors.grey,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    FloatingActionButton.extended(
                      onPressed: isProcessing
                          ? null
                          : () {
                              if (isRecording) {
                                context.read<ChatCubit>().stopAndSend();
                              } else {
                                context.read<ChatCubit>().startRecording();
                              }
                            },
                      backgroundColor: isRecording ? Colors.red : null,
                      icon: Icon(isRecording ? Icons.stop : Icons.mic),
                      label: Text(isRecording ? 'Stop' : 'Hold to record'),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isPlaying;
  final bool isPaused;
  final VoidCallback? onPlayPause;

  const _ChatBubble({
    required this.message,
    required this.isPlaying,
    required this.isPaused,
    this.onPlayPause,
  });

  @override
  Widget build(BuildContext context) {
    final isUser = message.role == 'user';
    final timeStr = DateFormat('HH:mm').format(message.timestamp);
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser)
            const CircleAvatar(
              radius: 16,
              child: Icon(Icons.smart_toy, size: 18),
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isUser
                    ? colorScheme.primary
                    : colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 16),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message.content,
                    style: TextStyle(
                      color: isUser
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                  ),
                  if (onPlayPause != null) ...[
                    const SizedBox(height: 8),
                    _AudioPlayerRow(
                      isPlaying: isPlaying,
                      isPaused: isPaused,
                      onTap: onPlayPause!,
                      onPrimary: colorScheme.onPrimary,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      timeStr,
                      style: TextStyle(
                        fontSize: 11,
                        color: isUser
                            ? colorScheme.onPrimary.withValues(alpha: 0.7)
                            : Colors.grey,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (isUser)
            const CircleAvatar(
              radius: 16,
              child: Icon(Icons.person, size: 18),
            ),
        ],
      ),
    );
  }
}

class _AudioPlayerRow extends StatelessWidget {
  final bool isPlaying;
  final bool isPaused;
  final VoidCallback onTap;
  final Color onPrimary;

  const _AudioPlayerRow({
    required this.isPlaying,
    required this.isPaused,
    required this.onTap,
    required this.onPrimary,
  });

  @override
  Widget build(BuildContext context) {
    final IconData icon;
    if (isPlaying) {
      icon = Icons.pause_circle_filled;
    } else {
      icon = Icons.play_circle_filled;
    }

    final label = isPlaying
        ? 'Playing...'
        : isPaused
            ? 'Resume'
            : 'Play';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: onPrimary.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 22, color: onPrimary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: onPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
