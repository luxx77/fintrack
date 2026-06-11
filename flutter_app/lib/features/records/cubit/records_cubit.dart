import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/network/dio_client.dart';
import '../models/finance_record.dart';

part 'records_state.dart';

class RecordsCubit extends Cubit<RecordsState> {
  final DioClient _dioClient;

  RecordsCubit(this._dioClient) : super(RecordsLoading()) {
    loadRecords();
  }

  Future<void> loadRecords() async {
    emit(RecordsLoading());
    try {
      final response = await _dioClient.dio.get('/records');
      final data = response.data['records'] as List<dynamic>;
      final records =
          data.map((e) => FinanceRecord.fromJson(e as Map<String, dynamic>)).toList();
      records.sort((a, b) => b.date.compareTo(a.date));
      emit(RecordsLoaded(records));
    } catch (e) {
      emit(RecordsError(e.toString()));
    }
  }
}
