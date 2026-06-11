part of 'records_cubit.dart';

sealed class RecordsState {}

final class RecordsLoading extends RecordsState {}

final class RecordsLoaded extends RecordsState {
  final List<FinanceRecord> records;
  RecordsLoaded(this.records);
}

final class RecordsError extends RecordsState {
  final String error;
  RecordsError(this.error);
}
