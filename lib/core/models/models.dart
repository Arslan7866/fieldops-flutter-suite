import 'package:flutter/foundation.dart';

enum WorkOrderStatus {
  open('Open'),
  dispatched('Dispatched'),
  inProgress('In Progress'),
  awaitingParts('Awaiting Parts'),
  closed('Closed');

  const WorkOrderStatus(this.label);
  final String label;
}

enum Priority {
  low('Low', Duration(hours: 72)),
  medium('Medium', Duration(hours: 48)),
  high('High', Duration(hours: 24)),
  critical('Critical', Duration(hours: 4));

  const Priority(this.label, this.slaWindow);
  final String label;
  final Duration slaWindow;
}

enum AssetCategory {
  generator('Generator'),
  hvac('HVAC'),
  pump('Pump'),
  switchgear('Switchgear');

  const AssetCategory(this.label);
  final String label;
}

@immutable
class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.label,
    this.done = false,
  });

  final String id;
  final String label;
  final bool done;

  ChecklistItem copyWith({bool? done}) =>
      ChecklistItem(id: id, label: label, done: done ?? this.done);

  @override
  bool operator ==(Object other) =>
      other is ChecklistItem &&
      other.id == id &&
      other.label == label &&
      other.done == done;

  @override
  int get hashCode => Object.hash(id, label, done);
}

@immutable
class PartUsage {
  const PartUsage({
    required this.sku,
    required this.name,
    required this.quantity,
  });

  final String sku;
  final String name;
  final int quantity;

  PartUsage copyWith({int? quantity}) =>
      PartUsage(sku: sku, name: name, quantity: quantity ?? this.quantity);

  @override
  bool operator ==(Object other) =>
      other is PartUsage && other.sku == sku && other.quantity == quantity;

  @override
  int get hashCode => Object.hash(sku, quantity);
}

@immutable
class WorkOrder {
  const WorkOrder({
    required this.id,
    required this.title,
    required this.description,
    required this.assetId,
    required this.site,
    required this.priority,
    required this.status,
    required this.createdAt,
    required this.slaDueAt,
    this.assignee,
    this.closedAt,
    this.checklist = const [],
    this.parts = const [],
    this.version = 1,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final String assetId;
  final String site;
  final Priority priority;
  final WorkOrderStatus status;
  final String? assignee;
  final DateTime createdAt;
  final DateTime slaDueAt;
  final DateTime? closedAt;
  final List<ChecklistItem> checklist;
  final List<PartUsage> parts;
  final int version;
  final DateTime? updatedAt;

  bool get isClosed => status == WorkOrderStatus.closed;

  int get checklistDone => checklist.where((c) => c.done).length;

  WorkOrder copyWith({
    String? title,
    String? description,
    Priority? priority,
    WorkOrderStatus? status,
    String? assignee,
    bool clearAssignee = false,
    DateTime? slaDueAt,
    DateTime? closedAt,
    bool clearClosedAt = false,
    List<ChecklistItem>? checklist,
    List<PartUsage>? parts,
    int? version,
    DateTime? updatedAt,
  }) {
    return WorkOrder(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      assetId: assetId,
      site: site,
      priority: priority ?? this.priority,
      status: status ?? this.status,
      assignee: clearAssignee ? null : (assignee ?? this.assignee),
      createdAt: createdAt,
      slaDueAt: slaDueAt ?? this.slaDueAt,
      closedAt: clearClosedAt ? null : (closedAt ?? this.closedAt),
      checklist: checklist ?? this.checklist,
      parts: parts ?? this.parts,
      version: version ?? this.version,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

@immutable
class ServiceRecord {
  const ServiceRecord({
    required this.date,
    required this.summary,
    required this.technician,
    required this.workOrderId,
  });

  final DateTime date;
  final String summary;
  final String technician;
  final String workOrderId;
}

@immutable
class Asset {
  const Asset({
    required this.id,
    required this.tag,
    required this.name,
    required this.category,
    required this.site,
    required this.location,
    required this.manufacturer,
    required this.model,
    required this.installedOn,
    required this.healthScore,
    required this.serviceIntervalDays,
    required this.lastServicedOn,
    this.history = const [],
  });

  final String id;
  final String tag;
  final String name;
  final AssetCategory category;
  final String site;
  final String location;
  final String manufacturer;
  final String model;
  final DateTime installedOn;
  final int healthScore;
  final int serviceIntervalDays;
  final DateTime lastServicedOn;
  final List<ServiceRecord> history;

  DateTime get nextServiceDue =>
      lastServicedOn.add(Duration(days: serviceIntervalDays));
}

@immutable
class Technician {
  const Technician({
    required this.name,
    required this.trade,
    required this.capacity,
    required this.onShift,
  });

  final String name;
  final String trade;
  final int capacity;
  final bool onShift;
}
