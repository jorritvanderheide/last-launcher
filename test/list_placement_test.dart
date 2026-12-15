import 'package:flutter_test/flutter_test.dart';
import 'package:last_launcher/features/app_drawer/list_placement.dart';

ListPlacement _place({
  bool atBottom = true,
  required double listHeight,
  double space = 400,
  double keyboardRoom = 0,
  bool heldStill = false,
}) => placeList(
  atBottom: atBottom,
  listHeight: listHeight,
  space: space,
  keyboardRoom: keyboardRoom,
  heldStill: heldStill,
);

void main() {
  group('placeList', () {
    test('with the field at the top, always from the top', () {
      expect(_place(atBottom: false, listHeight: 100), ListPlacement.fromTop);
      expect(
        _place(atBottom: false, listHeight: 500, keyboardRoom: 300),
        ListPlacement.fromTop,
      );
    });

    test('a list that fits sits right above the field', () {
      expect(_place(listHeight: 400), ListPlacement.nearField);
    });

    test('one too long only for the keyboard holds still', () {
      expect(
        _place(listHeight: 500, keyboardRoom: 300),
        ListPlacement.holdStill,
      );
      expect(
        _place(listHeight: 700, keyboardRoom: 300),
        ListPlacement.holdStill,
      );
    });

    test('one too long even without the keyboard scrolls from the top', () {
      expect(_place(listHeight: 701, keyboardRoom: 300), ListPlacement.fromTop);
      expect(_place(listHeight: 500), ListPlacement.fromTop);
    });

    test('one held still stays at the top, not at the field', () {
      expect(_place(listHeight: 300, heldStill: true), ListPlacement.fromTop);
    });
  });

  group('stillHeld', () {
    test('holds while the keyboard is away', () {
      expect(
        stillHeld(heldStill: true, focused: false, listHeight: 300, space: 700),
        isTrue,
      );
    });

    test('holds while the keyboard is on its way, and the list still fits', () {
      expect(
        stillHeld(heldStill: true, focused: true, listHeight: 500, space: 600),
        isTrue,
      );
    });

    test('lets go once the list runs past its space again', () {
      expect(
        stillHeld(heldStill: true, focused: true, listHeight: 500, space: 400),
        isFalse,
      );
    });
  });
}
