import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latinterritory/shared/utils/external_link.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  group('webLink', () {
    test('accepts http and https', () {
      expect(webLink('https://a.com/x?y=1').toString(), 'https://a.com/x?y=1');
      expect(webLink('HTTP://a.com')?.host, 'a.com');
    });

    test('adds https to a bare domain', () {
      expect(webLink(' www.a.com ').toString(), 'https://www.a.com');
    });

    for (final bad in [
      'javascript:alert(1)',
      'intent://x#Intent;scheme=http;end',
      'file:///etc/hosts',
      'tel:123',
      'https://',
      'http://[bad',
      '',
    ]) {
      test('rejects "$bad"', () => expect(webLink(bad), isNull));
    }
  });

  test('emailLink does not let the address inject mail headers', () {
    final uri = emailLink('a@b.com?bcc=evil@x.com')!;
    expect(uri.scheme, 'mailto');
    expect(uri.hasQuery, isFalse);
  });

  test('phoneLink keeps only dialable characters', () {
    expect(phoneLink('+61 400-000 000').toString(), 'tel:+61400000000');
    expect(phoneLink('sin número'), isNull);
  });

  group('openLink', () {
    test('launches outside the app without asking canLaunchUrl first',
        () async {
      final launched = <(Uri, LaunchMode)>[];
      final ok = await openLink(
        phoneLink('123'),
        launcher: (uri, {mode = LaunchMode.platformDefault}) async {
          launched.add((uri, mode));
          return true;
        },
      );

      expect(ok, isTrue);
      expect(launched.single,
          (Uri.parse('tel:123'), LaunchMode.externalApplication));
    });

    test('returns false for a rejected link without launching', () async {
      final ok = await openLink(
        null,
        launcher: (_, {mode = LaunchMode.platformDefault}) =>
            fail('must not launch'),
      );
      expect(ok, isFalse);
    });

    test('returns false when the platform throws', () async {
      final ok = await openLink(
        webLink('https://a.com'),
        launcher: (_, {mode = LaunchMode.platformDefault}) =>
            throw PlatformException(code: 'x'),
      );
      expect(ok, isFalse);
    });
  });
}
