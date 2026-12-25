import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spanish_universe/core/embed_env.dart';
import 'package:spanish_universe/data/db/app_database.dart';
import 'package:spanish_universe/data/db/seed_loader.dart';
import 'package:spanish_universe/screens/word_quiz_screen.dart';

/// 자료 번호가 바뀌어 DB 를 다시 채워도 학습 기록은 남아야 한다(사용자 결정 12-26).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('다시 채워도 회화·동사 기록이 같은 것에 남고, 없어진 턴의 기록만 버린다', () async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final seed = SeedLoader(db);
    await seed.seedIfNeeded();
    final turns = await db.select(db.turns).get();
    final t = turns[3];
    final when = DateTime(2026, 11, 1);
    await db.into(db.userProgress).insert(UserProgressCompanion.insert(
        turnId: Value(t.id), learned: const Value(true), favorite: const Value(true), lastReviewed: Value(when), reviewCount: const Value(5)));
    final gone = await db.into(db.turns).insert(TurnsCompanion.insert(level: 'L1', episodeId: const Value('gone'), num: 1, speaker: 'A', es: 'x'));
    await db.into(db.userProgress).insert(UserProgressCompanion.insert(turnId: Value(gone), learned: const Value(true)));
    final verb = (await db.select(db.verbs).get()).first.infinitive;
    await db.into(db.verbProgress).insert(VerbProgressCompanion.insert(infinitive: verb, known: const Value(true)));

    await (await SharedPreferences.getInstance()).setInt(pk('db_version'), -1);
    await seed.seedIfNeeded();

    final after = await db.select(db.turns).get();
    expect(after.length, turns.length);
    final same = after.singleWhere((r) => r.level == t.level && r.episodeId == t.episodeId && r.num == t.num);
    expect(same.id, isNot(t.id)); // id 는 정말 새로 매겨졌다
    final p = (await db.select(db.userProgress).get()).single;
    expect((p.turnId, p.learned, p.favorite, p.reviewCount, p.lastReviewed), (same.id, true, true, 5, when));
    expect((await db.select(db.verbProgress).get()).single.known, isTrue);
  });

  test('다시 채우다 실패하면 전부 되돌아가 기록이 그대로 있다', () async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final seed = SeedLoader(db);
    await seed.seedIfNeeded();
    final id = (await db.select(db.turns).get())[3].id;
    await db.into(db.userProgress).insert(UserProgressCompanion.insert(turnId: Value(id), learned: const Value(true)));
    await db.customStatement("CREATE TRIGGER stop BEFORE INSERT ON turns BEGIN SELECT RAISE(ABORT, 'stop'); END");
    final p = await SharedPreferences.getInstance();
    await p.setInt(pk('db_version'), -1);
    await expectLater(seed.seedIfNeeded(), throwsA(anything));
    expect((await db.select(db.userProgress).get()).single.turnId, id);
    expect(await seed.wordCount(), greaterThan(2000));
    expect(p.getInt(pk('db_version')), -1); // 다음 실행에 다시 시도
  });

  test('퀴즈에서 틀린 낱말 — 단어표가 대문자로 바뀌어도 이어진다', () async {
    SharedPreferences.setMockInitialValues({pk('word_quiz_wrong'): ['españa', 'casa']});
    final p = await SharedPreferences.getInstance();
    await recordWrong('España', true);
    expect(wrongWords(p), {'casa'});
    await recordWrong('Marte', false);
    expect(wrongWords(p), {'casa', 'marte'});
  });

  test('퀴즈 보기 — 뜻이 일부라도 겹치면 같이 내지 않는다', () {
    expect(sharesMeaning('잡다', '마시다/잡다'), isTrue);
    expect(sharesMeaning('to see', 'to look at, to see'), isTrue);
    expect(sharesMeaning('権利・法', '法'), isTrue);
    expect(sharesMeaning('친구(여자)', '친구'), isTrue);
    expect(sharesMeaning('눈', '눈길'), isFalse);
  });
}
