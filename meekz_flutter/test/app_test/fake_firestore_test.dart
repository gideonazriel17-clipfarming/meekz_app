import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_firestore.dart';

void main() {
  test('set, get, update, delete and equality queries', () async {
    final fs = FakeFirestore();
    final col = fs.collection('children');
    await col.doc('a').set({'userId': 'u1', 'n': 1});
    await col.doc('b').set({'userId': 'u2', 'n': 2});
    await col.doc('a').update({'n': 3, 'at': FieldValue.serverTimestamp()});
    expect((await col.doc('a').get()).data()!['n'], 3);
    expect((await col.doc('a').get()).data()!['at'], isA<Timestamp>());
    final mine = await col.where('userId', isEqualTo: 'u1').get();
    expect(mine.docs.map((d) => d.id), ['a']);
    await col.doc('a').delete();
    expect((await col.doc('a').get()).exists, isFalse);
    expect(fs.writes, 4);
  });

  test('server timestamps always increase, so "newest" is well defined',
      () async {
    final fs = FakeFirestore();
    final col = fs.collection('x');
    await col.doc('1').set({'k': 1, 'createdAt': FieldValue.serverTimestamp()});
    await col.doc('2').set({'k': 1, 'createdAt': FieldValue.serverTimestamp()});
    final newest = await col
        .where('k', isEqualTo: 1)
        .orderBy('createdAt', descending: true)
        .limit(1)
        .get();
    expect(newest.docs.single.id, '2');
  });

  test('a batch is all or nothing and counts as one write', () async {
    final fs = FakeFirestore();
    fs.seed('x', '1', {'a': 1});
    fs.seed('x', '2', {'a': 2});
    final batch = fs.batch();
    batch.delete(fs.collection('x').doc('1'));
    batch.delete(fs.collection('x').doc('2'));
    expect(fs.count('x'), 2); // nothing happens before commit
    await batch.commit();
    expect(fs.count('x'), 0);
    expect(fs.writes, 1);
  });

  test('failAfterWrites simulates the connection dropping', () async {
    final fs = FakeFirestore()..failAfterWrites = 1;
    await fs.collection('x').doc('1').set({'a': 1});
    expect(
      () => fs.collection('x').doc('2').set({'a': 2}),
      throwsA(isA<FirebaseException>()
          .having((e) => e.code, 'code', 'unavailable')),
    );
    expect(fs.count('x'), 1);
  });
}
