import 'package:cota/domain/dinheiro.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatarReais', () {
    test('formata milhares e centavos no padrão brasileiro', () {
      expect(formatarReais(123456), 'R\$ 1.234,56');
    });

    test('formata valores negativos com o sinal antes do símbolo', () {
      expect(formatarReais(-3000), '-R\$ 30,00');
    });

    test('formata centavos abaixo de dez com zero à esquerda', () {
      expect(formatarReais(5), 'R\$ 0,05');
    });

    test('formata milhões', () {
      expect(formatarReais(2500000000), 'R\$ 25.000.000,00');
    });

    test('pode omitir o símbolo', () {
      expect(formatarReais(9150, comSimbolo: false), '91,50');
    });
  });

  group('lerReais', () {
    test('lê valor com milhar e centavos', () {
      expect(lerReais('1.234,56'), 123456);
    });

    test('lê valor com símbolo e sem centavos', () {
      expect(lerReais('R\$ 30'), 3000);
    });

    test('lê uma casa decimal como dezena de centavos', () {
      expect(lerReais('12,5'), 1250);
    });

    test('lê ponto como decimal quando só pode ser decimal', () {
      expect(lerReais('12.50'), 1250);
      expect(lerReais('1.234'), 123400);
      expect(lerReais('-'), isNull);
    });

    test('lê negativo', () {
      expect(lerReais('-12,00'), -1200);
    });

    test('recusa texto que não é valor', () {
      expect(lerReais('abc'), isNull);
      expect(lerReais(''), isNull);
      expect(lerReais('1,234,5'), isNull);
      expect(lerReais('1,234'), isNull);
    });
  });
}
