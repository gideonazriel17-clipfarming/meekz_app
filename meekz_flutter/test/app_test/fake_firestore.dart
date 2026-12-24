// A small in-memory stand-in for Cloud Firestore, for tests only.
//
// It supports exactly what the Meekz services use: collection(), doc(),
// set/update/delete/get, equality where(), orderBy(), limit() and write
// batches. Every FieldValue (the app only uses serverTimestamp) becomes a
// timestamp from a counter, so "newest" is always well defined. It is a
// hand-written fake (user decision: no new test packages).
//
// The real classes are marked @sealed only to discourage subclassing in
// apps; a test fake is the intended exception.
// ignore_for_file: subtype_of_sealed_class

import 'package:cloud_firestore/cloud_firestore.dart';

typedef Doc = Map<String, dynamic>;

class FakeFirestore implements FirebaseFirestore {
  final Map<String, Map<String, Doc>> _tables = {};
  int _clock = 0;
  int _ids = 0;

  /// Number of writes that succeeded (a batch commit counts as one).
  int writes = 0;

  /// If set, the write after this many more successful writes fails with
  /// `unavailable`, as if the phone went offline or the app closed.
  int? failAfterWrites;

  /// If set, every read throws this (for example, no connection).
  Object? failReads;

  /// If set, every write waits this long first (a slow connection).
  Duration? writeDelay;

  Future<void> _slow() async {
    final delay = writeDelay;
    if (delay != null) {
      await Future<void>.delayed(delay);
    }
  }

  void _read() {
    final error = failReads;
    if (error != null) {
      throw error;
    }
  }

  Map<String, Doc> table(String collection) =>
      _tables.putIfAbsent(collection, () => {});

  /// Stores [data] directly (no write counted), for test set-up.
  void seed(String collection, String id, Doc data) =>
      table(collection)[id] = _resolve(data);

  Doc? read(String collection, String id) => table(collection)[id];

  int count(String collection) => table(collection).length;

  Timestamp nextTimestamp() =>
      Timestamp.fromMillisecondsSinceEpoch(1700000000000 + (++_clock) * 1000);

  String _newId() => 'auto${(++_ids).toString().padLeft(4, '0')}';

  Doc _resolve(Map<Object?, Object?> data) => {
        for (final e in data.entries)
          e.key! as String: e.value is FieldValue ? nextTimestamp() : e.value,
      };

  void _write() {
    final left = failAfterWrites;
    if (left != null) {
      if (left <= 0) {
        throw FirebaseException(
            plugin: 'cloud_firestore',
            code: 'unavailable',
            message: 'simulated failure');
      }
      failAfterWrites = left - 1;
    }
    writes++;
  }

  @override
  CollectionReference<Doc> collection(String collectionPath) =>
      _FakeCollection(this, collectionPath);

  @override
  WriteBatch batch() => _FakeBatch(this);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Filter {
  const _Filter(this.field, this.value);
  final String field;
  final Object? value;
}

class _FakeQuery implements Query<Doc> {
  _FakeQuery(this.fs, this.collectionPath,
      [this.filters = const [], this.order, this.descending = false, this.max]);

  final FakeFirestore fs;
  final String collectionPath;
  final List<_Filter> filters;
  final String? order;
  final bool descending;
  final int? max;

  @override
  Query<Doc> where(
    Object field, {
    Object? isEqualTo,
    Object? isNotEqualTo,
    Object? isLessThan,
    Object? isLessThanOrEqualTo,
    Object? isGreaterThan,
    Object? isGreaterThanOrEqualTo,
    Object? arrayContains,
    Iterable<Object?>? arrayContainsAny,
    Iterable<Object?>? whereIn,
    Iterable<Object?>? whereNotIn,
    bool? isNull,
  }) {
    if (isNotEqualTo != null ||
        isLessThan != null ||
        isLessThanOrEqualTo != null ||
        isGreaterThan != null ||
        isGreaterThanOrEqualTo != null ||
        arrayContains != null ||
        arrayContainsAny != null ||
        whereIn != null ||
        whereNotIn != null ||
        isNull != null) {
      throw UnsupportedError('FakeFirestore supports equality filters only');
    }
    return _FakeQuery(
        fs,
        collectionPath,
        [...filters, _Filter(field as String, isEqualTo)],
        order,
        descending,
        max);
  }

  @override
  Query<Doc> orderBy(Object field, {bool descending = false}) =>
      _FakeQuery(fs, collectionPath, filters, field as String, descending, max);

  @override
  Query<Doc> limit(int limit) =>
      _FakeQuery(fs, collectionPath, filters, order, descending, limit);

  @override
  Future<QuerySnapshot<Doc>> get([GetOptions? options]) async {
    fs._read();
    var rows = fs
        .table(collectionPath)
        .entries
        .where((e) => filters.every((f) => e.value[f.field] == f.value))
        .toList();
    final field = order;
    if (field != null) {
      rows.sort((a, b) {
        final x = a.value[field] as Comparable?;
        final y = b.value[field] as Comparable?;
        final c =
            x == null ? (y == null ? 0 : -1) : (y == null ? 1 : x.compareTo(y));
        return descending ? -c : c;
      });
    }
    if (max != null && rows.length > max!) {
      rows = rows.sublist(0, max);
    }
    return _FakeQuerySnapshot([
      for (final row in rows)
        _FakeQueryDocSnapshot(
            _FakeDocRef(fs, collectionPath, row.key), Map.of(row.value)),
    ]);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCollection extends _FakeQuery implements CollectionReference<Doc> {
  _FakeCollection(super.fs, super.collectionPath);

  @override
  String get id => collectionPath;

  @override
  String get path => collectionPath;

  @override
  DocumentReference<Doc> doc([String? path]) =>
      _FakeDocRef(fs, collectionPath, path ?? fs._newId());
}

class _FakeDocRef implements DocumentReference<Doc> {
  _FakeDocRef(this.fs, this.collectionPath, this.id);

  final FakeFirestore fs;
  final String collectionPath;

  @override
  final String id;

  @override
  String get path => '$collectionPath/$id';

  Map<String, Doc> get _table => fs.table(collectionPath);

  @override
  Future<DocumentSnapshot<Doc>> get([GetOptions? options]) async {
    fs._read();
    final data = _table[id];
    return _FakeDocSnapshot(this, data == null ? null : Map.of(data));
  }

  @override
  Future<void> set(Doc data, [SetOptions? options]) async {
    await fs._slow();
    fs._write();
    _applySet(data, options);
  }

  void _applySet(Doc data, [SetOptions? options]) {
    final resolved = fs._resolve(data);
    _table[id] =
        options?.merge == true ? {...?_table[id], ...resolved} : resolved;
  }

  @override
  Future<void> update(Map<Object, Object?> data) async {
    await fs._slow();
    fs._write();
    _applyUpdate(data);
  }

  void _applyUpdate(Map<Object, Object?> data) {
    final existing = _table[id];
    if (existing == null) {
      throw FirebaseException(
          plugin: 'cloud_firestore', code: 'not-found', message: path);
    }
    _table[id] = {...existing, ...fs._resolve(data)};
  }

  @override
  Future<void> delete() async {
    await fs._slow();
    fs._write();
    _table.remove(id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDocSnapshot implements DocumentSnapshot<Doc> {
  _FakeDocSnapshot(this.reference, this._data);

  @override
  final _FakeDocRef reference;
  final Doc? _data;

  @override
  String get id => reference.id;

  @override
  bool get exists => _data != null;

  @override
  Doc? data() => _data;

  @override
  dynamic get(Object field) => _data?[field];

  @override
  dynamic operator [](Object field) => _data?[field];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeQueryDocSnapshot implements QueryDocumentSnapshot<Doc> {
  _FakeQueryDocSnapshot(this.reference, this._data);

  @override
  final _FakeDocRef reference;
  final Doc _data;

  @override
  String get id => reference.id;

  @override
  bool get exists => true;

  @override
  Doc data() => _data;

  @override
  dynamic get(Object field) => _data[field];

  @override
  dynamic operator [](Object field) => _data[field];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeQuerySnapshot implements QuerySnapshot<Doc> {
  _FakeQuerySnapshot(this.docs);

  @override
  final List<QueryDocumentSnapshot<Doc>> docs;

  @override
  int get size => docs.length;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Applies every operation at commit, all or nothing (one write).
class _FakeBatch implements WriteBatch {
  _FakeBatch(this.fs);

  final FakeFirestore fs;
  final List<void Function()> _ops = [];

  /// Operations waiting for commit (to check batch sizes in tests).
  int get length => _ops.length;

  @override
  void set<T>(DocumentReference<T> document, T data, [SetOptions? options]) {
    _ops.add(() => (document as _FakeDocRef)._applySet(data as Doc, options));
  }

  @override
  void update(DocumentReference document, Map<String, dynamic> data) {
    _ops.add(() => (document as _FakeDocRef)._applyUpdate(data));
  }

  @override
  void delete(DocumentReference document) {
    final ref = document as _FakeDocRef;
    _ops.add(() => ref._table.remove(ref.id));
  }

  @override
  Future<void> commit() async {
    if (_ops.length > 500) {
      throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'invalid-argument',
          message: 'A batch can hold at most 500 operations');
    }
    await fs._slow();
    fs._write();
    for (final op in _ops) {
      op();
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
