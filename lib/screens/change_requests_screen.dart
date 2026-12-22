import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ChangeRequestsScreen extends StatefulWidget {
  const ChangeRequestsScreen({super.key});

  @override
  State<ChangeRequestsScreen> createState() => _ChangeRequestsScreenState();
}

class _ChangeRequestsScreenState extends State<ChangeRequestsScreen> {
  final SupabaseClient supabase = Supabase.instance.client;

  static const int pageSize = 100;

  List<Map<String, dynamic>> requests = [];

  bool isLoading = true;
  bool isProcessing = false;
  bool hasMore = false;

  String? errorMessage;
  String? processingRequestId;

  String selectedStatus = 'pending';
  String selectedType = 'all';

  int currentPage = 0;

  final Map<String, String> typeLabels = {
    'category_change': 'Kategorien',
    'feature_change': 'Features',
    'location_change': 'Standort',
    'poi_addition': 'POI hinzugefügt',
    'poi_deletion': 'POI gelöscht',
    'article_addition': 'Artikel hinzugefügt',
    'article_deletion': 'Artikel entfernt',
    'photo_addition': 'Bild hinzugefügt',
    'photo_deletion': 'Bild entfernt',
  };

  final Map<String, String> statusLabels = {
    'pending': 'Offen',
    'approved': 'Genehmigt',
    'rejected': 'Abgelehnt',
    'conflict': 'Konflikt',
    'cancelled': 'Abgebrochen',
  };

  @override
  void initState() {
    super.initState();
    loadRequests();
  }

  Future<void> loadRequests({bool nextPage = false}) async {
    if (isProcessing) {
      return;
    }

    final targetPage = nextPage ? currentPage + 1 : 0;

    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      final user = supabase.auth.currentUser;

      if (user == null) {
        throw StateError('Benutzer nicht angemeldet.');
      }

      final profile = await supabase
          .from('profiles')
          .select('role')
          .eq('id', user.id)
          .single();

      final role = profile['role']?.toString();

      if (role != 'editor' && role != 'admin') {
        throw StateError(
          'Nur Editoren und Admins dürfen Änderungsanträge verwalten.',
        );
      }

      final query = supabase
          .from('change_requests')
          .select('''
            id,
            poi_id,
            change_type,
            old_data,
            new_data,
            changes,
            status,
            requested_by,
            requested_at,
            reviewed_by,
            reviewed_at,
            review_comment,
            reason,
            reverted_at
          ''')
          .eq('status', selectedStatus);

      final filteredQuery = selectedType == 'all'
          ? query
          : query.eq('change_type', selectedType);

      final response = await filteredQuery
          .order('requested_at', ascending: false)
          .order('id')
          .range(targetPage * pageSize, (targetPage + 1) * pageSize - 1);

      final loadedRequests = response
          .map((row) => Map<String, dynamic>.from(row))
          .toList();

      final poiIds = loadedRequests
          .map((request) => request['poi_id']?.toString())
          .whereType<String>()
          .toSet()
          .toList();

      final poiNames = <String, String>{};

      for (var start = 0; start < poiIds.length; start += 100) {
        final end = start + 100 < poiIds.length ? start + 100 : poiIds.length;

        final rows = await supabase
            .from('pois')
            .select('id, name')
            .inFilter('id', poiIds.sublist(start, end));

        for (final row in rows) {
          poiNames[row['id'].toString()] = row['name']?.toString() ?? '';
        }
      }

      for (final request in loadedRequests) {
        final poiId = request['poi_id']?.toString() ?? '';

        final newData = request['new_data'];

        String? fallbackName;

        if (newData is Map) {
          fallbackName = newData['name']?.toString();
        }

        request['poi_name'] =
            poiNames[poiId] ?? fallbackName ?? 'Unbekannter POI';
      }

      if (!mounted) {
        return;
      }

      setState(() {
        if (nextPage) {
          requests = [...requests, ...loadedRequests];
        } else {
          requests = loadedRequests;
        }

        currentPage = targetPage;
        hasMore = loadedRequests.length == pageSize;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        errorMessage = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  String formatDate(dynamic value) {
    if (value == null) {
      return '';
    }

    final date = DateTime.tryParse(value.toString());

    if (date == null) {
      return value.toString();
    }

    final localDate = date.toLocal();

    String twoDigits(int number) {
      return number.toString().padLeft(2, '0');
    }

    return '${twoDigits(localDate.day)}.'
        '${twoDigits(localDate.month)}.'
        '${localDate.year} '
        '${twoDigits(localDate.hour)}:'
        '${twoDigits(localDate.minute)}';
  }

  String formatJson(dynamic value) {
    if (value == null) {
      return 'Keine Daten';
    }

    try {
      return const JsonEncoder.withIndent('  ').convert(value);
    } catch (_) {
      return value.toString();
    }
  }

  String reviewFunctionForType(String type) {
    switch (type) {
      case 'category_change':
        return 'review_category_change';

      case 'feature_change':
        return 'review_feature_change';

      case 'location_change':
        return 'review_location_change';

      case 'poi_addition':
        return 'review_poi_addition';

      case 'poi_deletion':
        return 'review_poi_deletion';

      case 'article_addition':
      case 'article_deletion':
      case 'photo_addition':
      case 'photo_deletion':
        return 'review_poi_data_change';

      default:
        throw StateError('Unbekannter Änderungstyp: $type');
    }
  }

  Future<void> reviewRequest(
    Map<String, dynamic> request,
    bool approve,
    String comment,
  ) async {
    final requestId = request['id'].toString();
    final type = request['change_type'].toString();

    setState(() {
      isProcessing = true;
      processingRequestId = requestId;
    });

    try {
      final functionName = reviewFunctionForType(type);

      final result = await supabase.rpc(
        functionName,
        params: {
          'p_request_id': requestId,
          'p_approve': approve,
          'p_comment': comment.trim().isEmpty ? null : comment.trim(),
        },
      );

      if (!mounted) {
        return;
      }

      final resultText = result?.toString() ?? '';

      String message;

      switch (resultText) {
        case 'approved':
          message = 'Änderung genehmigt.';
          break;

        case 'rejected':
          message = 'Änderung abgelehnt und zurückgenommen.';
          break;

        case 'conflict':
          message = 'Konflikt erkannt. Keine automatische Rücknahme.';
          break;

        default:
          message = 'Ergebnis: $resultText';
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (error) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Fehler bei der Moderation: $error')),
      );

      return;
    } finally {
      if (mounted) {
        setState(() {
          isProcessing = false;
          processingRequestId = null;
        });
      }
    }

    await loadRequests();
  }

  Future<void> showReviewDialog(
    Map<String, dynamic> request,
    bool approve,
  ) async {
    final controller = TextEditingController();

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(approve ? 'Änderung genehmigen' : 'Änderung ablehnen'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  approve
                      ? 'Die bereits veröffentlichte Änderung bleibt bestehen.'
                      : 'Die Änderung wird nach Möglichkeit rückgängig gemacht.',
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Kommentar',
                    hintText: 'Optionaler Moderationskommentar',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop(false);
                },
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(dialogContext).pop(true);
                },
                child: Text(approve ? 'Genehmigen' : 'Ablehnen'),
              ),
            ],
          );
        },
      );

      if (confirmed != true || !mounted) {
        return;
      }

      await reviewRequest(request, approve, controller.text);
    } finally {
      controller.dispose();
    }
  }

  Color statusColor(String status, ColorScheme colors) {
    switch (status) {
      case 'approved':
        return Colors.green;

      case 'rejected':
        return colors.error;

      case 'conflict':
        return Colors.orange;

      case 'pending':
        return colors.primary;

      default:
        return colors.outline;
    }
  }

  Widget buildDataSection(String title, dynamic data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: SelectableText(
            formatJson(data),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget buildRequestCard(Map<String, dynamic> request) {
    final colors = Theme.of(context).colorScheme;

    final status = request['status']?.toString() ?? '';
    final type = request['change_type']?.toString() ?? '';
    final poiName = request['poi_name']?.toString() ?? '';

    final isPending = status == 'pending';
    final isCurrentProcessing =
        processingRequestId == request['id']?.toString();

    final color = statusColor(status, colors);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(Icons.edit_note, color: color),
        ),
        title: Text(poiName, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(typeLabels[type] ?? type),
            Text(
              formatDate(request['requested_at']),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        trailing: Chip(
          label: Text(statusLabels[status] ?? status),
          side: BorderSide(color: color),
        ),
        childrenPadding: const EdgeInsets.all(16),
        children: [
          if (request['reason'] != null) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Begründung: ${request['reason']}'),
            ),
            const SizedBox(height: 16),
          ],
          buildDataSection('Vorher', request['old_data']),
          const SizedBox(height: 16),
          buildDataSection('Nachher', request['new_data']),
          const SizedBox(height: 16),
          buildDataSection('Änderungen', request['changes']),
          if (request['review_comment'] != null) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Moderationskommentar: '
                '${request['review_comment']}',
              ),
            ),
          ],
          if (isPending) ...[
            const SizedBox(height: 20),
            if (isCurrentProcessing)
              const Center(child: CircularProgressIndicator())
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isProcessing
                          ? null
                          : () => showReviewDialog(request, false),
                      icon: const Icon(Icons.close),
                      label: const Text('Ablehnen'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: isProcessing
                          ? null
                          : () => showReviewDialog(request, true),
                      icon: const Icon(Icons.check),
                      label: const Text('Genehmigen'),
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Änderungsanträge'),
        actions: [
          IconButton(
            tooltip: 'Aktualisieren',
            onPressed: isLoading || isProcessing ? null : () => loadRequests(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  initialValue: selectedStatus,
                  decoration: const InputDecoration(
                    labelText: 'Status',
                    border: OutlineInputBorder(),
                  ),
                  items: statusLabels.entries
                      .map(
                        (entry) => DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                      )
                      .toList(),
                  onChanged: isProcessing
                      ? null
                      : (value) {
                          if (value == null) {
                            return;
                          }

                          setState(() {
                            selectedStatus = value;
                          });

                          loadRequests();
                        },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedType,
                  decoration: const InputDecoration(
                    labelText: 'Änderungstyp',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('Alle Änderungstypen'),
                    ),
                    ...typeLabels.entries.map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    ),
                  ],
                  onChanged: isProcessing
                      ? null
                      : (value) {
                          if (value == null) {
                            return;
                          }

                          setState(() {
                            selectedType = value;
                          });

                          loadRequests();
                        },
                ),
              ],
            ),
          ),
          if (isLoading && requests.isEmpty)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (errorMessage != null && requests.isEmpty)
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(errorMessage!, textAlign: TextAlign.center),
                ),
              ),
            )
          else if (requests.isEmpty)
            const Expanded(
              child: Center(child: Text('Keine Änderungsanträge vorhanden.')),
            )
          else
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => loadRequests(),
                child: ListView.builder(
                  itemCount: requests.length + (hasMore ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == requests.length) {
                      return Padding(
                        padding: const EdgeInsets.all(16),
                        child: Center(
                          child: OutlinedButton(
                            onPressed: isLoading || isProcessing
                                ? null
                                : () => loadRequests(nextPage: true),
                            child: const Text('Weitere laden'),
                          ),
                        ),
                      );
                    }

                    return buildRequestCard(requests[index]);
                  },
                ),
              ),
            ),
          if (isLoading && requests.isNotEmpty) const LinearProgressIndicator(),
        ],
      ),
    );
  }
}
