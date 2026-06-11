import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../cubit/records_cubit.dart';
import '../models/finance_record.dart';

class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Records'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<RecordsCubit>().loadRecords(),
          ),
        ],
      ),
      body: BlocBuilder<RecordsCubit, RecordsState>(
        builder: (context, state) {
          return switch (state) {
            RecordsLoading() => const Center(child: CircularProgressIndicator()),
            RecordsError() => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Error: ${state.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: () => context.read<RecordsCubit>().loadRecords(),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            RecordsLoaded() => RefreshIndicator(
                onRefresh: () => context.read<RecordsCubit>().loadRecords(),
                child: CustomScrollView(
                  slivers: [
                    if (state.records.isEmpty)
                      const SliverFillRemaining(
                        child: Center(
                          child: Text('No records yet. Start talking!'),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.all(16),
                        sliver: SliverList.builder(
                          itemCount: state.records.length,
                          itemBuilder: (context, index) =>
                              _RecordCard(record: state.records[index]),
                        ),
                      ),
                  ],
                ),
              ),
          };
        },
      ),
    );
  }
}

class _RecordCard extends StatelessWidget {
  final FinanceRecord record;

  const _RecordCard({required this.record});

  @override
  Widget build(BuildContext context) {
    final isIncome = record.type == 'income';
    final dateStr = DateFormat('MMM d, yyyy • HH:mm').format(record.date);
    final amountStr =
        '${isIncome ? '+' : '-'}${record.amount.toStringAsFixed(2)} ${record.currency}';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isIncome
                    ? Colors.green.withValues(alpha: 0.15)
                    : Colors.red.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                color: isIncome ? Colors.green : Colors.red,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.reason,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${record.category} • $dateStr',
                    style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              amountStr,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: isIncome ? Colors.green : Colors.red,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
