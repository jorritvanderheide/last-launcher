/// Where the app drawer's list sits.
enum ListPlacement {
  /// From the top, scrolling as usual.
  fromTop,

  /// Short enough to fit: right above the search field at the bottom, near
  /// the thumb.
  nearField,

  /// Too long only while the keyboard is up: the list holds still, and a
  /// swipe sends the keyboard away instead of scrolling a list that's about
  /// to fit.
  holdStill,
}

/// Where a list [listHeight] high sits in [space], with the search field
/// [atBottom] or not. [keyboardRoom] is how much more space there is once
/// the keyboard is down. [heldStill] is set after a swipe sent the keyboard
/// away from a list that held still: it then stays where it was, rather
/// than dropping down with the field, until the keyboard is back.
ListPlacement placeList({
  required bool atBottom,
  required double listHeight,
  required double space,
  required double keyboardRoom,
  required bool heldStill,
}) {
  if (!atBottom) return ListPlacement.fromTop;
  if (listHeight <= space) {
    return heldStill ? ListPlacement.fromTop : ListPlacement.nearField;
  }
  if (keyboardRoom > 0 && listHeight <= space + keyboardRoom) {
    return ListPlacement.holdStill;
  }
  return ListPlacement.fromTop;
}

/// Whether a list held still stays held. It lets go once the keyboard is
/// back and the list [listHeight] high runs past its [space] again: from
/// then on, sitting at the top is sitting above the field, and letting go
/// moves nothing. Letting go as soon as the keyboard is asked for would drop
/// the list to the field and lift it again as the keyboard rises.
bool stillHeld({
  required bool heldStill,
  required bool focused,
  required double listHeight,
  required double space,
}) => heldStill && !(focused && listHeight > space);
