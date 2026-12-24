import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:fpl_fees/config.dart';
import 'package:fpl_fees/data/season1.dart';
import 'package:fpl_fees/data/season2.dart';
import 'package:fpl_fees/data/season2_matches.dart';
import 'package:fpl_fees/data/season2_nrr.dart';
import 'package:fpl_fees/data/season2_points.dart';
import 'package:fpl_fees/data/seed.dart';
import 'package:fpl_fees/models/models.dart';
import 'package:fpl_fees/services/contact_import.dart';
import 'package:fpl_fees/services/fpl_store.dart';
import 'package:fpl_fees/services/stat_players_repository.dart';
import 'package:fpl_fees/widgets/all_time_leaders.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('seed', () {
    test('builds 62 players and season Sundays', () {
      final players = buildSeedPlayers();
      final weeks = buildSeasonWeeks();
      expect(players.length, 62);
      expect(weeks.first.id, '2026-08-02');
      expect(weeks.last.id, '2026-12-27');
      expect(weeks.where((w) => w.isLeague), hasLength(20));
      expect(weeks.where((w) => !w.isLeague), hasLength(3));
      expect(weeks.firstWhere((w) => w.id == '2026-10-18').isLeague, isFalse);
      final week12Played =
          weeks.firstWhere((w) => w.id == kWeek12RescheduledWeekId);
      expect(week12Played.id, '2026-12-24');
      expect(week12Played.label, 'League Week 12 (rescheduled)');
      expect(week12Played.isLeague, isTrue);
      expect(week12Played.date, DateTime(2026, 12, 24));
      // Sorted by date: between Week 19 (20 Dec) and Week 20 (27 Dec).
      final ids = weeks.map((w) => w.id).toList();
      expect(ids.indexOf('2026-12-24'), ids.indexOf('2026-12-20') + 1);
      expect(ids.indexOf('2026-12-27'), ids.indexOf('2026-12-24') + 1);
      expect(weeks.where((w) => w.isVpl), hasLength(2));
      expect(
        weeks.firstWhere((w) => w.id == '2026-10-18').label,
        'League Week 12 (postponed · played 24 Dec)',
      );
      expect(
        weeks.firstWhere((w) => w.id == '2026-10-25').label,
        'League Week 13',
      );
      expect(
        weeks.firstWhere((w) => w.id == '2026-11-01').label,
        'VPL Season 2 · 1 Nov',
      );
      expect(
        weeks.firstWhere((w) => w.id == '2026-11-08').label,
        'VPL Season 2 · 8 Nov (Diwali week)',
      );
      expect(players.where((p) => p.isLifetimeMember), hasLength(7));
      expect(
        players.firstWhere((p) => p.id == 'mohammed_ali_mc').isLifetimeMember,
        isTrue,
      );
      expect(kSeedPhones.length, greaterThanOrEqualTo(3));
      expect(
        players.firstWhere((p) => p.id == 'azhar_marmu').phone,
        '9000000001',
      );
    });

    test('League Weeks 1–20 fixtures: 20 Sundays × 3 matches, rotating openers', () {
      final fixtures = buildSeasonFixtures();
      expect(fixtures, hasLength(60));
      expect(fixtures.first.weekId, '2026-08-02');
      expect(fixtures.first.isOpening, isTrue);
      expect(fixtures.first.teamAId, kTeamOx);
      expect(fixtures.first.teamBId, kTeamGb);
      final week2Open = fixtures.firstWhere((f) => f.id == '2026-08-09_1');
      expect(week2Open.teamAId, kTeamGb);
      expect(week2Open.teamBId, kTeamAvengers);
      // Week 10 matches played order (GB open vs OX).
      final week10Open = fixtures.firstWhere((f) => f.id == '2026-10-04_1');
      expect(week10Open.teamAId, kTeamGb);
      expect(week10Open.teamBId, kTeamOx);
      // Week 11 played order (Avengers open vs GB).
      final week11Open = fixtures.firstWhere((f) => f.id == '2026-10-11_1');
      expect(week11Open.teamAId, kTeamAvengers);
      expect(week11Open.teamBId, kTeamGb);
      expect(fixtures.any((f) => f.weekId == '2026-10-18'), isFalse);
      expect(fixtures.where((f) => f.weekId == '2026-12-24'), hasLength(3));
      final week12Day = fixtures.where((f) => f.weekId == '2026-12-24').toList()
        ..sort((a, b) => a.slot.compareTo(b.slot));
      expect(
        week12Day.every((f) => f.date == DateTime(2026, 12, 24)),
        isTrue,
      );
      expect(
        week12Day.map((f) => f.id).toList(),
        ['2026-12-24_1', '2026-12-24_2', '2026-12-24_3'],
      );
      expect(week12Day[1].teamAId, kTeamOx);
      expect(week12Day[1].teamBId, kTeamGb);
      expect(week12Day[2].teamAId, kTeamGb);
      expect(week12Day[2].teamBId, kTeamAvengers);
      expect(fixtures.any((f) => f.weekId == '2026-11-01'), isFalse);
      expect(fixtures.any((f) => f.weekId == '2026-11-08'), isFalse);
      final week12Open = fixtures.firstWhere((f) => f.id == '2026-12-24_1');
      expect(week12Open.teamAId, kTeamOx);
      expect(week12Open.teamBId, kTeamAvengers);
      final week13Ids =
          fixtures.where((f) => f.weekId == '2026-10-25').map((f) => f.id).toList()
            ..sort();
      expect(week13Ids, ['2026-10-25_1', '2026-10-25_2', '2026-10-25_3']);
      expect(fixtures.last.weekId, '2026-12-27');
      // Each Sunday has slots 1–3 and every team appears twice → 40 matches/team.
      final byWeek = <String, List<ScheduledFixture>>{};
      for (final f in fixtures) {
        byWeek.putIfAbsent(f.weekId, () => []).add(f);
      }
      expect(byWeek.keys, hasLength(20));
      final teamMatches = <String, int>{};
      for (final list in byWeek.values) {
        expect(list.map((f) => f.slot).toSet(), {1, 2, 3});
        final counts = <String, int>{};
        for (final f in list) {
          counts[f.teamAId] = (counts[f.teamAId] ?? 0) + 1;
          counts[f.teamBId] = (counts[f.teamBId] ?? 0) + 1;
          teamMatches[f.teamAId] = (teamMatches[f.teamAId] ?? 0) + 1;
          teamMatches[f.teamBId] = (teamMatches[f.teamBId] ?? 0) + 1;
        }
        expect(counts[kTeamOx], 2);
        expect(counts[kTeamGb], 2);
        expect(counts[kTeamAvengers], 2);
      }
      expect(teamMatches[kTeamOx], 40);
      expect(teamMatches[kTeamGb], 40);
      expect(teamMatches[kTeamAvengers], 40);
    });

    test('Week 13 wash-out is no result; rescheduled Week 12 seeded on 24 Dec', () {
      final week13 = buildSeason2Week13Matches();
      expect(week13, hasLength(3));
      expect(week13.every((m) => m.isNoResult), isTrue);
      expect(week13.every((m) => m.resultText == kMatchNoResultText), isTrue);

      final seed = buildSeason2SeedMatches();
      expect(seed.any((m) => m.id.startsWith('2026-10-18_')), isFalse);
      final week12 = buildSeason2Week12Matches();
      expect(week12, hasLength(3));
      expect(week12.map((m) => m.id).toList(),
          ['ch_29186721', 'ch_29188021', 'ch_29189145']);
      expect(
        week12.every((m) => m.date == DateTime(2026, 12, 24)),
        isTrue,
      );
      expect(week12.map((m) => m.resultText).toList(), [
        'OX CC won by 32 runs',
        'OX CC won by 7 runs',
        'Farm Avengers CC won by 4 wickets',
      ]);
      expect(seed.any((m) => m.date.month == 11 && m.date.day == 1), isFalse);

      final pts = season2PointsFromMatches(seed);
      // Official table matches CricHeroes: Week 13 washouts excluded (NR = 0).
      expect(pts[kTeamGb]!.played, 36);
      expect(pts[kTeamGb]!.points, 42);
      expect(pts[kTeamGb]!.won, 21);
      expect(pts[kTeamGb]!.lost, 15);
      expect(pts[kTeamOx]!.played, 36);
      expect(pts[kTeamOx]!.points, 42);
      expect(pts[kTeamOx]!.won, 21);
      expect(pts[kTeamOx]!.lost, 15);
      expect(pts[kTeamAvengers]!.played, 36);
      expect(pts[kTeamAvengers]!.points, 24);
      expect(pts[kTeamAvengers]!.won, 12);
      expect(pts[kTeamAvengers]!.lost, 24);
      expect(pts[kTeamGb]!.noResults, 0);
      expect(seed.where((m) => m.id.startsWith('2026-10-25')).length, 3);
    });
  });

  group('week 12 nov 1 purge', () {
    test('re-init clears mistaken 1 Nov match results and seeds Week 13 NR',
        () async {
      final store = FplStore();
      await store.init();
      await store.addMatch(
        MatchScorecard(
          id: '2026-11-01_1',
          date: DateTime(2026, 11, 1),
          teamAId: kTeamOx,
          teamBId: kTeamGb,
          teamAName: kTeamNames[kTeamOx]!,
          teamBName: kTeamNames[kTeamGb]!,
          teamAScore: '50/5 (10)',
          teamBScore: '48/8 (10)',
          resultText: 'OX CC won by 2 runs',
        ),
      );

      final store2 = FplStore();
      await store2.init();

      expect(
        store2.matches.any(
          (m) => m.date.year == 2026 && m.date.month == 11 && m.date.day == 1,
        ),
        isFalse,
      );
      expect(
        store2.fixtures.any((f) => f.weekId == kWeek12PostponedWeekId),
        isFalse,
      );
      // Rescheduled Week 12 lives on 24 Dec 2026 and is linked to its results.
      final w12 = store2.fixtures
          .where((f) => f.weekId == kWeek12RescheduledWeekId)
          .toList()
        ..sort((a, b) => a.slot.compareTo(b.slot));
      expect(w12, hasLength(3));
      expect(
        w12.map((f) => store2.matchForFixture(f)?.id).toList(),
        ['ch_29186721', 'ch_29188021', 'ch_29189145'],
      );
      final w13 =
          store2.matches.where((m) => m.id.startsWith('2026-10-25_')).toList();
      expect(w13, hasLength(3));
      expect(w13.every((m) => m.isNoResult), isTrue);
    });
  });

  group('eligibility', () {
    late FplStore store;

    setUp(() async {
      store = FplStore();
      await store.init();
    });

    test('lifetime member is eligible without payment', () {
      final p = store.playerById('azhar_marmu')!;
      final el = store.eligibilityFor(p);
      expect(el.eligible, isTrue);
      expect(el.reason, EligibilityReason.lifetime);
    });

    test('weekly pay marks eligible; unpaid otherwise', () async {
      final p = store.players.firstWhere(
        (x) => !x.isLifetimeMember && !x.subscriptionPaid,
      );
      expect(store.eligibilityFor(p).eligible, isFalse);
      await store.setWeeklyPaid(p, true);
      expect(store.eligibilityFor(p).reason, EligibilityReason.weeklyPaid);
      await store.setWeeklyPaid(p, false);
      expect(store.hasWeeklyPayment(p.id, store.selectedWeekId), isFalse);
      expect(store.eligibilityFor(p).eligible, isFalse);
    });

    test('subscription clears weekly payments and is eligible', () async {
      final p = store.players.firstWhere(
        (x) => !x.isLifetimeMember && !x.subscriptionPaid,
      );
      await store.setWeeklyPaid(p, true);
      await store.setSubscription(p, true);
      expect(store.hasWeeklyPayment(p.id, store.selectedWeekId), isFalse);
      expect(
        store.eligibilityFor(store.playerById(p.id)!).reason,
        EligibilityReason.subscription,
      );
    });

    test('finance totals include weekly and guest', () async {
      final p = store.players.firstWhere((x) => !x.isLifetimeMember);
      await store.setWeeklyPaid(p, true);
      await store.addGuest(name: 'Guest One', teamId: kTeamOx);
      final f = store.financeSummary();
      expect(f.weeklyTotal, kWeeklyFee);
      expect(f.guestTotal, kGuestFee);
      expect(f.seasonTotal, kWeeklyFee + kGuestFee);
    });

    test('admin can change weekly, subscription, and guest fees', () async {
      await store.setFeeAmounts(weekly: 60, subscription: 800, guest: 250);
      expect(store.weeklyFee, 60);
      expect(store.subscriptionFee, 800);
      expect(store.guestFee, 250);
      final p = store.players.firstWhere(
        (x) => !x.isLifetimeMember && !x.subscriptionPaid,
      );
      await store.setWeeklyPaid(p, true);
      expect(store.financeSummary().weeklyTotal, 60);
      await store.setWeeklyPaid(p, false);
      await store.setSubscription(p, true);
      expect(store.financeSummary().subscriptionTotal, 800);
      await store.addGuest(name: 'Guest Two', teamId: kTeamOx);
      expect(store.financeSummary().guestTotal, 250);
    });

    test('per-week fee is stored on payment; defaults unchanged', () async {
      await store.setWeekWeeklyFee(store.selectedWeekId, 100);
      expect(store.feeForWeek(), 100);
      expect(store.weeklyFee, kWeeklyFee);
      final p = store.players.firstWhere(
        (x) => !x.isLifetimeMember && !x.subscriptionPaid,
      );
      await store.setWeeklyPaid(p, true);
      expect(store.payments.single.amount, 100);
      expect(store.financeSummary().weeklyTotal, 100);
    });

    test('per-week guest fee is stored on guest payment', () async {
      await store.setWeekFees(store.selectedWeekId, weekly: 50, guest: 150);
      expect(store.guestFeeForWeek(), 150);
      expect(store.guestFee, kGuestFee);
      await store.addGuest(name: 'Guest Week', teamId: kTeamOx);
      expect(store.guests.single.amount, 150);
      expect(store.financeSummary().guestTotal, 150);
    });

    test('per-player subscription amount and period', () async {
      final a = store.players.firstWhere(
        (x) => !x.isLifetimeMember && !x.subscriptionPaid,
      );
      final b = store.players.firstWhere(
        (x) =>
            !x.isLifetimeMember &&
            !x.subscriptionPaid &&
            x.id != a.id,
      );
      await store.setSubscription(a, true, amount: 500);
      await store.setSubscription(
        b,
        true,
        amount: 300,
        validUntil: DateTime(2026, 12, 31),
      );
      expect(store.playerById(a.id)!.subscriptionAmount, 500);
      expect(store.playerById(a.id)!.subscriptionValidUntil, isNull);
      expect(store.financeSummary().subscriptionTotal, 800);
      expect(store.eligibilityFor(store.playerById(b.id)!).eligible, isTrue);

      final expired = store.playerById(b.id)!.copyWith(
        subscriptionValidUntil: DateTime(2026, 7, 1),
      );
      final i = store.players.indexWhere((p) => p.id == b.id);
      store.players[i] = expired;
      expect(store.eligibilityFor(expired).eligible, isFalse);
      expect(expired.hasActiveSubscription, isFalse);
    });

    test('lowering default subscription does not rewrite paid amounts', () async {
      final p = store.players.firstWhere(
        (x) => !x.isLifetimeMember && !x.subscriptionPaid,
      );
      await store.setSubscription(p, true, amount: 750);
      await store.setFeeAmounts(subscription: 500);
      expect(store.subscriptionFee, 500);
      expect(store.playerById(p.id)!.subscriptionAmount, 750);
      expect(store.financeSummary().subscriptionTotal, 750);

      final q = store.players.firstWhere(
        (x) =>
            !x.isLifetimeMember &&
            !x.subscriptionPaid &&
            x.id != p.id,
      );
      await store.setSubscription(q, true);
      expect(store.playerById(q.id)!.subscriptionAmount, 500);
      expect(store.financeSummary().subscriptionTotal, 1250);
    });

    test('trade commission is 25%', () async {
      await store.setTradeOpen(true);
      final p = store.playerById('anas')!;
      final from = p.teamId;
      await store.recordTrade(
        player: p,
        toTeamId: kTeamGb,
        salePriceInr: 1000,
      );
      expect(store.trades.first.commissionInr, 250);
      expect(store.playerById('anas')!.teamId, kTeamGb);
      expect(store.playerById('anas')!.teamId, isNot(from));
    });
  });

  group('contact import', () {
    test('imports clean id CSV', () {
      final players = buildSeedPlayers();
      final (next, result) = ContactImporter.apply(
        players: players,
        csv: 'id,phone,username\n'
            'anas,9111111111,AnasCaptain\n'
            'siraj,9222222222,SirajCH\n',
      );
      expect(result.updated, 2);
      expect(result.skipped, 0);
      expect(next.firstWhere((p) => p.id == 'anas').phone, '9111111111');
      expect(
        next.firstWhere((p) => p.id == 'anas').cricheroesUsername,
        'AnasCaptain',
      );
      expect(next.firstWhere((p) => p.id == 'siraj').phone, '9222222222');
    });

    test('imports by player name', () {
      final players = buildSeedPlayers();
      final (next, result) = ContactImporter.apply(
        players: players,
        csv: 'name,phone,username\n'
            'Bilal,9333333333,BilalCH\n',
      );
      expect(result.updated, 1);
      expect(next.firstWhere((p) => p.id == 'bilal').phone, '9333333333');
    });

    test('findByPhone uses last 10 digits', () async {
      final store = FplStore();
      await store.init();
      expect(store.findByPhone('9000000001')?.id, 'azhar_marmu');
      expect(store.findByPhone('+91 90000 00001')?.id, 'azhar_marmu');
    });
  });

  group('own phone', () {
    test('player can set phone when empty', () async {
      final store = FplStore();
      await store.init();
      final p = store.players.firstWhere((x) => x.phone.isEmpty);
      final err = await store.updateOwnPhone(
        playerId: p.id,
        rawPhone: '9876543210',
        rawEmail: 'player@example.com',
      );
      expect(err, isNull);
      expect(store.playerById(p.id)!.phone, '9876543210');
      expect(store.playerById(p.id)!.email, 'player@example.com');
    });

    test('optional email can be blank; invalid email rejected', () async {
      final store = FplStore();
      await store.init();
      final empty = store.players.where((x) => x.phone.isEmpty).toList();
      expect(
        await store.updateOwnPhone(
          playerId: empty.first.id,
          rawPhone: '9876543211',
          rawEmail: 'not-an-email',
        ),
        contains('email'),
      );
      final err = await store.updateOwnPhone(
        playerId: empty.first.id,
        rawPhone: '9876543211',
      );
      expect(err, isNull);
      expect(store.playerById(empty.first.id)!.email, isEmpty);
    });

    test('rejects invalid and duplicate phones', () async {
      final store = FplStore();
      await store.init();
      final empty = store.players.where((x) => x.phone.isEmpty).toList();
      expect(
        await store.updateOwnPhone(playerId: empty.first.id, rawPhone: '123'),
        isNotNull,
      );
      await store.updateOwnPhone(
        playerId: empty.first.id,
        rawPhone: '9876500001',
      );
      final err = await store.updateOwnPhone(
        playerId: empty[1].id,
        rawPhone: '9876500001',
      );
      expect(err, contains('already used'));
    });

    test('records lastUpdatedAt when player sets phone', () async {
      final store = FplStore();
      await store.init();
      final p = store.players.firstWhere((x) => x.phone.isEmpty);
      expect(p.lastUpdatedAt, isNull);
      await store.updateOwnPhone(
        playerId: p.id,
        rawPhone: '9876543210',
      );
      expect(store.playerById(p.id)!.lastUpdatedAt, isNotNull);
    });
    test('player can edit phone after it was set', () async {
      final store = FplStore();
      await store.init();
      final p = store.players.firstWhere((x) => x.phone.isEmpty);
      await store.updateOwnPhone(
        playerId: p.id,
        rawPhone: '9876543210',
        rawEmail: 'a@b.com',
      );
      final err = await store.updateOwnPhone(
        playerId: p.id,
        rawPhone: '9876543211',
        rawEmail: 'new@b.com',
      );
      expect(err, isNull);
      expect(store.playerById(p.id)!.phone, '9876543211');
      expect(store.playerById(p.id)!.email, 'new@b.com');
    });
  });

  group('player activity', () {
    test('recordPlayerLogin sets lastLoginAt', () async {
      final store = FplStore();
      await store.init();
      final p = store.players.first;
      expect(p.lastLoginAt, isNull);
      await store.recordPlayerLogin(p.id);
      expect(store.playerById(p.id)!.lastLoginAt, isNotNull);
    });
  });

  group('season1 archive', () {
    test('loads CricHeroes CSV leaderboards from assets', () async {
      final data = await Season1Loader.load();
      expect(data.batting, isNotEmpty);
      expect(data.batting.first.name, 'Azhar Marmu');
      expect(data.bowling.first.name, 'Anas');
      expect(data.fielding.first.name, 'Mohammed Razee');
      expect(data.mvp.first.name, 'Azhar Marmu');
      expect(data.heroes, hasLength(4));
      expect(season1Standings.first.teamName, 'OX CC');
      expect(season1Standings.first.points, 80);
    });

    test('builds career player from Season 1 assets', () async {
      final p = await StatPlayersRepository.fromSeason1Assets(
        playerId: '13346088',
        name: 'Azhar Marmu',
      );
      expect(p, isNotNull);
      expect(p!.seasons['s1']!.batting!.runs, 807);
      expect(p.seasons['s1']!.bowling!.wickets, 30);
      expect(p.allTeams, contains('Gully Blasters'));
    });

    test(
        'all-time most wickets is Anas (64) after Week 12 (24 Dec), ahead of '
        'Mansoor Vk (61); Anas not mixed with guest Anas id', () async {
      Season2Loader.clearCache();
      final leaders = await AllTimeLeaders.load();
      expect(leaders.wickets.isTie, isFalse);
      expect(leaders.wickets.name, 'Anas');
      expect(leaders.wickets.value, 64);
      final s2 = await Season2Loader.load();
      final anasS2 = s2.bowling.firstWhere((r) => r.name == 'Anas');
      expect(anasS2.playerId, '27519438');
      expect(anasS2.wickets, 15); // + 49 in Season 1 = 64
      final mansoorS2 = s2.bowling.firstWhere((r) => r.name == 'Mansoor Vk');
      expect(mansoorS2.wickets, 20); // + 41 in Season 1 = 61
    });
  });

  group('season2', () {
    test('loads Season 2 leaderboards and points through Week 12 (24 Dec)', () async {
      Season2Loader.clearCache();
      final data = await Season2Loader.load();
      expect(data.batting, isNotEmpty);
      expect(data.batting.first.name, 'Azhar Marmu');
      expect(data.batting.first.runs, 530);
      expect(data.bowling.first.name, 'M S Rusfi');
      expect(data.bowling.first.wickets, 27);
      // Guest "Anas" (51435437) must not steal OX Anas's CricHeroes id.
      final anasBowl = data.bowling.firstWhere((r) => r.name == 'Anas');
      expect(anasBowl.playerId, '27519438');
      expect(anasBowl.wickets, 15);
      expect(data.mvp.first.name, 'Azhar Marmu');
      // GB and OX level on 42 pts; GB ahead on NRR.
      expect(season2Standings.first.teamName, 'Gully Blasters');
      expect(season2Standings.first.points, 42);
      expect(season2Standings.first.played, 36);
      expect(season2Standings.first.won, 21);
      expect(season2Standings.first.lost, 15);
      expect(season2Standings.first.nrr, 0.457);
      expect(season2Standings.first.forScore, '2014/342.1');
      expect(season2Standings.first.againstScore, '1863/343.1');
      expect(season2Standings.first.last5, 'W-L-W-L-L');
      expect(season2Standings[1].teamName, 'OX CC');
      expect(season2Standings[1].points, 42);
      expect(season2Standings[1].played, 36);
      expect(season2Standings[1].won, 21);
      expect(season2Standings[1].lost, 15);
      expect(season2Standings[1].nrr, -0.091);
      expect(season2Standings[1].forScore, '1881/346.1');
      expect(season2Standings[1].againstScore, '1905/344.5');
      expect(season2Standings[1].last5, 'W-L-L-W-W');
      expect(season2Standings[2].teamName, 'Farm Avengers CC');
      expect(season2Standings[2].points, 24);
      expect(season2Standings[2].played, 36);
      expect(season2Standings[2].won, 12);
      expect(season2Standings[2].lost, 24);
      expect(season2Standings[2].nrr, -0.363);
      expect(season2Standings[2].forScore, '1879/344.1');
      expect(season2Standings[2].againstScore, '2006/344.3');
      expect(season2Standings[2].last5, 'L-W-W-L-W');
      final officialPts = season2PointsFromMatches(buildSeason2SeedMatches());
      expect(officialPts[kTeamGb]!.noResults, 0);
      expect(officialPts[kTeamOx]!.noResults, 0);
      expect(officialPts[kTeamAvengers]!.noResults, 0);
      expect(season2Standings.length, 3);
      expect(Season2Meta.totalMatches, 57);
      expect(season2WeekAwards, hasLength(18));
      expect(season2WeekAwards[0].bestPlayerName, 'MONIZ');
      expect(season2WeekAwards[0].bestTeamName, 'OX CC');
      expect(season2WeekAwards[1].bestPlayerName, 'M S Rusfi');
      expect(season2WeekAwards[1].bestTeamName, 'Gully Blasters');
      expect(season2WeekAwards[2].bestPlayerName, 'Azhar Marmu');
      expect(season2WeekAwards[2].bestTeamName, 'Farm Avengers CC');
      expect(season2WeekAwards[3].bestPlayerName, 'Azhar Marmu');
      expect(season2WeekAwards[3].bestTeamName, 'Gully Blasters');
      expect(season2WeekAwards[4].bestPlayerName, 'Sadam');
      expect(season2WeekAwards[4].bestTeamName, 'OX CC');
      expect(season2WeekAwards[5].bestPlayerName, 'M S Rusfi');
      expect(season2WeekAwards[5].bestTeamName, 'Gully Blasters');
      expect(season2WeekAwards[6].bestPlayerName, 'Munaf Cpm');
      expect(season2WeekAwards[6].bestTeamName, 'OX CC');
      expect(season2WeekAwards[7].bestPlayerName, 'MD Saif');
      expect(season2WeekAwards[7].bestTeamName, 'Gully Blasters');
      expect(season2WeekAwards[8].bestPlayerName, 'Ajaz');
      expect(season2WeekAwards[8].bestTeamName, 'OX CC');
      expect(season2WeekAwards[9].bestPlayerName, 'Azhar Marmu');
      expect(season2WeekAwards[9].bestTeamName, 'Gully Blasters');
      expect(season2WeekAwards[10].bestPlayerName, 'Munaf Cpm');
      expect(season2WeekAwards[10].bestTeamName, 'Gully Blasters');
      // Rescheduled Week 12 sits in week order between Week 11 and Week 14.
      expect(season2WeekAwards[11].weekIndex, 12);
      expect(season2WeekAwards[11].weekId, '2026-12-24');
      expect(season2WeekAwards[11].bestTeamName, 'OX CC');
      expect(season2WeekAwards[11].bestPlayerName, 'Aslam Hashim');
      expect(season2WeekAwards[12].bestPlayerName, 'Immu');
      expect(season2WeekAwards[12].weekId, '2026-11-15');
      expect(season2WeekAwards[13].bestPlayerName, 'Munaf Cpm');
      expect(season2WeekAwards[13].bestTeamName, 'OX CC');
      expect(season2WeekAwards[13].weekId, '2026-11-22');
      expect(season2WeekAwards[14].bestPlayerName, 'Aslam Hashim');
      expect(season2WeekAwards[14].bestTeamName, 'OX CC');
      expect(season2WeekAwards[14].weekId, '2026-11-29');
      expect(season2WeekAwards[15].bestPlayerName, 'Azhar Marmu');
      expect(season2WeekAwards[15].bestTeamName, 'Gully Blasters');
      expect(season2WeekAwards[15].weekId, '2026-12-06');
      expect(season2WeekAwards[16].bestPlayerName, 'Anju');
      expect(season2WeekAwards[16].bestTeamName, 'Gully Blasters');
      expect(season2WeekAwards[16].weekId, '2026-12-13');
      expect(season2WeekAwards[17].bestPlayerName, 'Afzal Afu');
      expect(season2WeekAwards[17].bestTeamName, 'Farm Avengers CC');
      expect(season2WeekAwards[17].weekId, '2026-12-20');
    });

    test('Aslam Hashim / Faizal / Fazil match CricHeroes Week 11 + scorecards',
        () async {
      Season2Loader.clearCache();
      final data = await Season2Loader.load();

      Season1BattingRow bat(String name) =>
          data.batting.firstWhere((r) => r.name == name);
      Season1BowlingRow bowl(String name) =>
          data.bowling.firstWhere((r) => r.name == name);

      expect(bat('Aslam Hashim').runs, 353);
      expect(bat('Aslam Hashim').innings, 32);
      expect(bat('Aslam Hashim').playerId, '3456038');
      expect(bowl('Aslam Hashim').wickets, 11);
      expect(bat('Aslam Hashim').teamName, 'OX CC');

      expect(bat('Faizal').runs, 97);
      expect(bat('Faizal').playerId, '27379139');
      expect(bowl('Faizal').wickets, 6);
      expect(bat('Faizal').teamName, 'Gully Blasters');

      expect(bat('Fazil Farook').runs, 4);
      expect(bat('Fazil Farook').playerId, '41754588');
      expect(bowl('Fazil Farook').wickets, 2);
      expect(bat('Fazil Farook').teamName, 'Farm Avengers CC');

      expect(bat('Mohammed Rafi').runs, 9);
      expect(bat('Mohammed Rafi').teamName, 'Farm Avengers CC');
    });

    test('Aslam and Aslam Hashim stay separate in career stats', () async {
      expect(StatPlayersRepository.nameMatch('Aslam', 'Aslam Hashim'), isFalse);

      final hashim = await StatPlayersRepository.fromBundledAssets(
        name: 'Aslam Hashim',
      );
      final aslam = await StatPlayersRepository.fromSeason1Assets(
        name: 'Aslam',
      );
      expect(hashim, isNotNull);
      expect(aslam, isNotNull);
      expect(hashim!.id, '3456038');
      expect(aslam!.id, '45134281');
      expect(hashim.seasons['s2']!.batting!.runs, 353);
      expect(aslam.seasons['s1']!.batting!.runs, 97);
      // Must not pull Hashim's S2 into OX Aslam.
      expect(aslam.seasons['s2']?.batting?.runs ?? 0, 0);
    });

    test('CricHeroes NRR and For/Against after Week 12 (24 Dec)', () {
      final nrr = season2NrrFromMatches(buildSeason2SeedMatches());
      expect(nrr[kTeamGb]!.forDisplay, '2014/342.1');
      expect(nrr[kTeamGb]!.againstDisplay, '1863/343.1');
      expect(nrr[kTeamGb]!.nrr, closeTo(0.457, 0.0005));
      expect(nrr[kTeamOx]!.forDisplay, '1881/346.1');
      expect(nrr[kTeamOx]!.againstDisplay, '1905/344.5');
      expect(nrr[kTeamOx]!.nrr, closeTo(-0.091, 0.0005));
      expect(nrr[kTeamAvengers]!.forDisplay, '1879/344.1');
      expect(nrr[kTeamAvengers]!.againstDisplay, '2006/344.3');
      expect(nrr[kTeamAvengers]!.nrr, closeTo(-0.363, 0.0005));
      final week13Only = buildSeason2Week13Matches();
      final withNr = [...buildSeason2SeedMatches()];
      expect(
        season2NrrFromMatches(withNr)[kTeamGb]!.ballsFor,
        season2NrrFromMatches(
          withNr.where((m) => !week13Only.any((w) => w.id == m.id)).toList(),
        )[kTeamGb]!.ballsFor,
      );
    });

    test('seeds Week 1–11 + rescheduled Week 12 scorecards, Week 13 NR, and Week 14–19 results', () {
      final matches = buildSeason2SeedMatches();
      expect(matches, hasLength(57));
      expect(
        matches.map((m) => m.id),
        containsAll([
          'ch_26445586',
          'ch_26446857',
          'ch_26447419',
          'ch_26553505',
          'ch_26555293',
          'ch_26556294',
          'ch_26678906',
          'ch_26680511',
          'ch_26681579',
          'ch_26787322',
          'ch_26788610',
          'ch_26789418',
          'ch_26900723',
          'ch_26902077',
          'ch_26903018',
          'ch_27015307',
          'ch_27016971',
          'ch_27017564',
          'ch_27122948',
          'ch_27124310',
          'ch_27125177',
          'ch_27236031',
          'ch_27236876',
          'ch_27237715',
          'ch_27354796',
          'ch_27355842',
          'ch_27356757',
          'ch_27495941',
          'ch_27497527',
          'ch_27498658',
          'ch_27630569',
          'ch_27631811',
          'ch_27632836',
          'ch_27768421',
          'ch_27769602',
          'ch_27770741',
          'ch_28460640',
          'ch_28461906',
          'ch_28463507',
          'ch_28611350',
          'ch_28612731',
          'ch_28614366',
          'ch_28768268',
          'ch_28769437',
          'ch_28771041',
          'ch_28930702',
          'ch_28932073',
          'ch_28933577',
          'ch_29104091',
          'ch_29105712',
          'ch_29107699',
          'ch_29186721',
          'ch_29188021',
          'ch_29189145',
        ]),
      );
      final played = matches.where((m) => !m.isNoResult).toList();
      expect(played, hasLength(54));
      for (final m in played) {
        expect(m.hasStructuredCard, isTrue);
        expect(m.hasPdf, isFalse);
        expect(m.innings, hasLength(2));
      }
      final nr = buildSeason2Week13Matches();
      expect(nr, hasLength(3));
      for (final m in nr) {
        expect(m.isNoResult, isTrue);
        expect(m.innings, isEmpty);
      }
    });

    test('Mulla is lifetime guest (no squad fees)', () async {
      SharedPreferences.setMockInitialValues({});
      final store = FplStore();
      await store.init();
      final mulla = store.playerById('mulla');
      expect(mulla, isNotNull);
      expect(mulla!.isLifetimeMember, isTrue);
      expect(mulla.teamId, kTeamGuest);
      expect(store.playersForTeam(kTeamOx).any((p) => p.id == 'mulla'), isFalse);
      expect(store.eligibilityFor(mulla).eligible, isTrue);
    });

    test('Mohammed Arif is not on GB squad (match guest only)', () async {
      SharedPreferences.setMockInitialValues({});
      final store = FplStore();
      await store.init();
      expect(store.playerById('mohammed_arif'), isNull);
      expect(
        store.playersForTeam(kTeamGb).any((p) => p.name == 'Mohammed Arif'),
        isFalse,
      );
      final gbOx = buildSeason2Week2Matches()
          .firstWhere((m) => m.id == 'ch_26556294');
      expect(
        gbOx.innings.first.batting.any((b) => b.name == 'Mohammed Arif'),
        isTrue,
      );
    });

    test('trade window open with Trade 1 + Trade 2 packages applied', () async {
      SharedPreferences.setMockInitialValues({});
      final store = FplStore();
      await store.init();
      expect(store.tradeOpen, isTrue);
      // Trade 1
      expect(store.playerById('aslam_hashim')!.teamId, kTeamOx);
      expect(store.playerById('syed_molana')!.teamId, kTeamGb);
      expect(store.playerById('faizal')!.teamId, kTeamGb);
      expect(store.auctionCostFor('aslam_hashim'), 4000);
      expect(store.auctionCostFor('faizal'), 0);
      // Trade 2
      expect(store.playerById('munaf_cpm')!.teamId, kTeamAvengers);
      expect(store.playerById('mashood_a_c')!.teamId, kTeamGb);
      expect(store.auctionCostFor('munaf_cpm'), 3000);
      expect(store.auctionCostFor('mashood_a_c'), 0);
      // Releases then mini auction
      expect(store.playerById('arif_pvh')!.teamId, kTeamFreeAgent);
      expect(store.auctionCostFor('arif_pvh'), 0);
      expect(store.playerById('ejaz')!.teamId, kTeamGb);
      expect(store.playerById('imran')!.teamId, kTeamGb);
      expect(store.playerById('anju')!.teamId, kTeamGb);
      expect(store.playerById('sadam')!.teamId, kTeamOx);
      expect(store.playerById('gopi')!.teamId, kTeamOx);
      expect(store.playerById('arif_kvh')!.teamId, kTeamGb);
      expect(store.auctionCostFor('ejaz'), 1950);
      expect(store.auctionCostFor('imran'), 1050);
      expect(store.auctionCostFor('anju'), 1050);
      expect(store.auctionCostFor('sadam'), 1950);
      expect(store.auctionCostFor('gopi'), 1500);
      expect(store.auctionCostFor('arif_kvh'), 300);
      expect(store.auctionCostFor('fazil_farook'), 100);
      expect(store.playerById('mohammed_rafi')!.teamId, kTeamAvengers);
      expect(store.auctionCostFor('mohammed_rafi'), 0);
      expect(store.playerById('farziii')!.teamId, kTeamOx);
      expect(store.auctionCostFor('farziii'), 100);
      expect(store.playerById('syed_shibli')!.teamId, kTeamAvengers);
      expect(store.playerById('fazil_farook')!.teamId, kTeamAvengers);
      // After 15 Nov trade + mini auction #2
      expect(store.auctionPurseLive(kTeamOx).left, 300);
      expect(store.auctionPurseLive(kTeamGb).left, 2800);
      expect(store.auctionPurseLive(kTeamAvengers).left, 600);
      expect(store.auctionPurseLive(kTeamOx).squadSize, 15);
      expect(store.auctionPurseLive(kTeamGb).squadSize, 20);
      expect(store.auctionPurseLive(kTeamAvengers).squadSize, 17);
      expect(store.trades.where((t) => t.kind == TradeKind.package), hasLength(2));
      expect(store.trades.where((t) => t.kind == TradeKind.release), hasLength(17));
      expect(store.trades.where((t) => t.kind == TradeKind.buy), hasLength(19));
      expect(store.trades.where((t) => t.kind == TradeKind.sell), hasLength(6));
      expect(store.trades.where((t) => t.kind == TradeKind.purseTopUp), hasLength(1));
    });

    test('Season 2 purses and squads after 15 Nov 2026 trade + mini auction #2',
        () async {
      SharedPreferences.setMockInitialValues({});
      final store = FplStore();
      await store.init();
      expect(store.auctionPurseLive(kTeamOx).left, 300);
      expect(store.auctionPurseLive(kTeamGb).left, 2800);
      expect(store.auctionPurseLive(kTeamAvengers).left, 600);
      expect(store.auctionPurseLive(kTeamOx).squadSize, 15);
      expect(store.auctionPurseLive(kTeamGb).squadSize, 20);
      expect(store.auctionPurseLive(kTeamAvengers).squadSize, 17);
      expect(store.playerById('kumar')!.teamId, kTeamOx);
      expect(store.playerById('waseem')!.teamId, kTeamAvengers);
      expect(store.playerById('arif_pvh')!.teamId, kTeamFreeAgent);
      expect(store.playerById('ajeez')!.teamId, kTeamFreeAgent);
    });

    test('release then undo restores squad and purse', () async {
      SharedPreferences.setMockInitialValues({});
      final store = FplStore();
      await store.init();
      final molana = store.playerById('syed_molana')!;
      await store.recordRelease(player: molana);
      expect(store.playerById('syed_molana')!.teamId, kTeamFreeAgent);
      // Release returns Molana's 50: 7200 − 50 = 7150 (post mini auction #2)
      expect(store.auctionPurseLive(kTeamGb).spent, 7150);
      final release = store.trades.first;
      expect(store.canUndoTrade(release), isTrue);
      await store.undoTrade(release.id);
      expect(store.playerById('syed_molana')!.teamId, kTeamGb);
      expect(store.auctionPurseLive(kTeamGb).spent, 7200);
    });

    test('merges mid-season trade stats by player id for awards', () {
      final merged = Season1Loader.mergeBattingForTest([
        const Season1BattingRow(
          playerId: '3456038',
          name: 'Aslam Hashim',
          teamName: 'Gully Blasters',
          matches: 2,
          innings: 2,
          runs: 40,
          highest: 21,
          average: 20,
          strikeRate: 100,
          fours: 2,
          sixes: 0,
        ),
        const Season1BattingRow(
          playerId: '3456038',
          name: 'Aslam Hashim',
          teamName: 'OX CC',
          matches: 2,
          innings: 2,
          runs: 33,
          highest: 28,
          average: 16.5,
          strikeRate: 110,
          fours: 1,
          sixes: 0,
        ),
      ]);
      expect(merged, hasLength(1));
      expect(merged.first.runs, 73);
      expect(merged.first.teamName, 'OX CC');
      expect(merged.first.matches, 4);

      final bowl = Season1Loader.mergeBowlingForTest([
        const Season1BowlingRow(
          playerId: '1',
          name: 'Siraj',
          teamName: 'OX CC',
          matches: 2,
          innings: 2,
          wickets: 2,
          overs: '4.0',
          maidens: 0,
          runs: 20,
          economy: 5,
          best: 1,
        ),
        const Season1BowlingRow(
          playerId: '1',
          name: 'Siraj',
          teamName: 'OX CC',
          matches: 2,
          innings: 2,
          wickets: 2,
          overs: '3.5',
          maidens: 0,
          runs: 16,
          economy: 4.2,
          best: 1,
        ),
      ]);
      expect(bowl.single.wickets, 4);
      expect(bowl.single.overs, '7.5');

      final mvp = Season1Loader.mergeMvpForTest([
        const Season1MvpRow(
          name: 'Aslam Hashim',
          teamName: 'Gully Blasters',
          matches: 2,
          battingPts: 4,
          bowlingPts: 1,
          fieldingPts: 0.5,
          total: 5.5,
        ),
        const Season1MvpRow(
          name: 'Aslam Hashim',
          teamName: 'OX CC',
          matches: 2,
          battingPts: 3,
          bowlingPts: 0,
          fieldingPts: 1,
          total: 4,
        ),
      ]);
      expect(mvp.single.total, 9.5);
      expect(mvp.single.teamName, 'OX CC');
    });
  });

  group('structured scorecard', () {
    test('innings round-trip in match JSON', () {
      final match = MatchScorecard(
        id: 'm1',
        date: DateTime(2026, 8, 2),
        teamAId: kTeamOx,
        teamBId: kTeamGb,
        teamAName: 'OX CC',
        teamBName: 'Gully Blasters',
        teamAScore: '53/6 (8.0 Ov)',
        teamBScore: '48/8',
        resultText: 'OX CC won',
        innings: [
          MatchInnings(
            battingTeamId: kTeamOx,
            battingTeamName: 'OX CC',
            runs: 53,
            wickets: 6,
            overs: '8.0',
            batting: const [
              BattingEntry(
                playerId: 'anas',
                name: 'Anas',
                runs: 20,
                balls: 15,
                fours: 2,
                sixes: 1,
                dismissal: 'b Siraj',
              ),
            ],
            bowling: const [
              BowlingEntry(
                playerId: 'siraj',
                name: 'Siraj',
                overs: '2.0',
                maidens: 0,
                runs: 12,
                wickets: 2,
              ),
            ],
          ),
        ],
      );
      final round = MatchScorecard.fromJson(match.toJson());
      expect(round.hasStructuredCard, isTrue);
      expect(round.innings, hasLength(1));
      expect(round.innings.first.batting.single.runs, 20);
      expect(round.innings.first.bowling.single.wickets, 2);
      expect(round.innings.first.scoreLabel, '53/6 (8.0 Ov)');
    });

    test('legacy match without innings still loads', () {
      final m = MatchScorecard.fromJson({
        'id': 'old',
        'date': '2026-08-02T00:00:00.000',
        'teamAId': kTeamOx,
        'teamBId': kTeamGb,
        'teamAName': 'OX',
        'teamBName': 'GB',
        'teamAScore': '10/0',
        'teamBScore': '9/1',
        'resultText': 'OX won',
      });
      expect(m.innings, isEmpty);
      expect(m.hasStructuredCard, isFalse);
    });
  });
}
