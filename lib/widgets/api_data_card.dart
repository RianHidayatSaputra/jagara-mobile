import 'package:flutter/material.dart';

class ApiDataCard extends StatelessWidget {
  const ApiDataCard({
    super.key,
    required this.data,
    this.title,
    this.excluded = const {},
  });
  final Map<String, dynamic> data;
  final String? title;
  final Set<String> excluded;

  @override
  Widget build(BuildContext context) {
    final entries = data.entries
        .where((e) => !excluded.contains(e.key))
        .toList();
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (title != null) ...[
              Text(
                title!,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 9),
            ],
            for (final entry in entries)
              _FieldRow(name: _label(entry.key), value: entry.value),
          ],
        ),
      ),
    );
  }

  String _label(String value) => value.replaceAll('_', ' ');
}

class _FieldRow extends StatelessWidget {
  const _FieldRow({required this.name, required this.value});
  final String name;
  final dynamic value;

  @override
  Widget build(BuildContext context) {
    final text = value is Map || value is List
        ? value.toString()
        : (value?.toString() ?? '—');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              name,
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text(
              text,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class ApiListView extends StatelessWidget {
  const ApiListView({
    super.key,
    required this.items,
    required this.emptyText,
    this.onTap,
  });
  final List<dynamic> items;
  final String emptyText;
  final ValueChanged<Map<String, dynamic>>? onTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          emptyText,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black54),
        ),
      );
    }
    return Column(
      children: [
        for (final item in items)
          if (item is Map<String, dynamic>)
            Card(
              color: Colors.white,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 9),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: ListTile(
                title: Text(
                  _title(item),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  _summary(item),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: onTap == null
                    ? null
                    : const Icon(Icons.chevron_right_rounded),
                onTap: onTap == null ? null : () => onTap!(item),
              ),
            ),
      ],
    );
  }

  String _title(Map<String, dynamic> item) =>
      (item['name'] ??
              item['title'] ??
              item['region'] ??
              item['status'] ??
              item['id'] ??
              'JAGARA')
          .toString();
  String _summary(Map<String, dynamic> item) => item.entries
      .where((e) => !['id', 'name', 'title'].contains(e.key))
      .take(3)
      .map((e) => '${e.key.replaceAll('_', ' ')}: ${e.value}')
      .join('  •  ');
}
