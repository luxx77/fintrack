part of 'setup_cubit.dart';

sealed class SetupState {}

final class SetupInitial extends SetupState {}

final class SetupConnected extends SetupState {
  final String baseUrl;
  SetupConnected(this.baseUrl);
}
