import 'package:flutter_bloc/flutter_bloc.dart';

part 'setup_state.dart';

class SetupCubit extends Cubit<SetupState> {
  SetupCubit() : super(SetupInitial());

  void connect(String ip) {
    final baseUrl = 'http://$ip:8000';
    emit(SetupConnected(baseUrl));
  }
}
