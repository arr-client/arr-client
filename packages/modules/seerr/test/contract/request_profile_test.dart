import 'package:core/core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:seerr/seerr_module.dart';
import 'package:seerr/src/adapters/request_query.dart';
import 'package:seerr/src/adapters/requests.dart';

import 'support.dart';

void main() {
  SeerrRequestAdapter adapter(FakeSeerr http) =>
      SeerrModule().capability<RequestProvider>(contextOf(http))!
          as SeerrRequestAdapter;

  Future<Map<int, String?>> names(
    Product product,
    String name, {
    List<Map<String, Object?>> Function(List<Map<String, Object?>>)? edit,
  }) async {
    final wire = recorded(name, product);
    final shown = edit == null
        ? wire
        : {...wire, 'results': edit(results(name, product))};
    final http = FakeSeerr(product: product)
      ..set('GET api/v1/request', json(shown));
    final page = valueOf(await adapter(http).filtered(const RequestQuery()));
    return {for (final request in page.items) request.id: request.profileName};
  }

  for (final product in [Product.seerr, Product.jellyseerr]) {
    group('${product.label} ${product.version}', () {
      test('names the quality profile the request has', () async {
        final read = await names(product, 'requests_destination');

        final wire = results('requests_destination', product);
        final expected = {
          for (final entry in wire) entry['id']! as int: entry['profileName'],
        };
        expect(read, expected);
        expect(read.values.whereType<String>(), isNotEmpty);
        expect(
          read.values.whereType<String>().every((n) => n.isNotEmpty),
          isTrue,
        );
      });

      test('says nothing for a request made with the defaults', () async {
        final read = await names(product, 'requests_destination');

        final wire = results('requests_destination', product);
        for (final entry in wire) {
          if (entry['profileId'] == null) {
            expect(read[entry['id']], isNull);
            expect(entry.containsKey('profileName'), isFalse);
          }
        }
      });

      test('a blank, an oversized or a non-text name is not shown', () async {
        final wire = results('requests_destination', product);
        final named = [
          for (final entry in wire)
            if (entry.containsKey('profileName')) entry['id']! as int,
        ];
        for (final bad in <Object?>[
          '',
          '   ',
          'x' * 201,
          7,
          true,
          <Object?>[],
        ]) {
          final read = await names(
            product,
            'requests_destination',
            edit: (all) => [
              for (final entry in all)
                if (named.contains(entry['id']))
                  {...entry, 'profileName': bad}
                else
                  entry,
            ],
          );
          for (final id in named) {
            expect(read[id], isNull, reason: '$bad');
          }
        }
      });

      test('keeps a name that is padded, trimmed', () async {
        final read = await names(
          product,
          'requests_destination',
          edit: (all) => [
            for (final entry in all)
              if (entry.containsKey('profileName'))
                {...entry, 'profileName': '  Ultra HD  '}
              else
                entry,
          ],
        );

        expect(read.values.whereType<String>().toSet(), {'Ultra HD'});
      });
    });
  }

  test('Overseerr 1.35.0 sends no name, so none is shown', () async {
    final wire = results('requests', Product.overseerr);
    expect(wire.any((entry) => entry.containsKey('profileName')), isFalse);

    final read = await names(Product.overseerr, 'requests');

    expect(read, isNotEmpty);
    expect(read.values.every((name) => name == null), isTrue);
  });
}
