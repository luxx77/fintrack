import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../core/network/dio_client.dart';
import '../features/chat/cubit/chat_cubit.dart';
import '../features/chat/screens/chat_screen.dart';
import '../features/records/cubit/records_cubit.dart';
import '../features/records/screens/records_screen.dart';

class HomeScreen extends StatefulWidget {
  final DioClient dioClient;

  const HomeScreen({super.key, required this.dioClient});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => ChatCubit(widget.dioClient)),
        BlocProvider(create: (_) => RecordsCubit(widget.dioClient)),
      ],
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: const [
            ChatScreen(),
            RecordsScreen(),
          ],
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.mic),
              label: 'Chat',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.list),
              label: 'Records',
            ),
          ],
        ),
      ),
    );
  }
}
