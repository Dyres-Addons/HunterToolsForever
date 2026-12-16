# Testing

## Automated

```sh
lua5.1 tests/run.lua
python3 -m unittest discover -s tests -p 'test_*.py'
```

`tests/run.lua` runs the AddOn's own files against a small mock of the client.
It does not prove that the client accepts a call.

## In game

Confirmed by Dyre, 2026-12-16, on WoW: Forever 1.60.1: feeding by click, the
food choice, the happiness gain at level gaps 0 (35) and 20 (8), the food list
with marks and dragging, the glow, the messages, the settings pages, the key
binding row, and four macros. The food list, the button, and the macros also on
Classic Era.

Before a release, on both clients:

- [ ] `/htf food` lists only food the pet eats; a click feeds it.
- [ ] The button feeds by mouse and by a key with and without Alt, Ctrl, Shift.
- [ ] Conserve food: a Happy pet is not fed, and a message shows.
- [ ] Combat closes the food list with no error.
- [ ] "! Pet Back Off": follow and Passive; with Shift, stay and Defensive.
- [ ] `/htf rename_pet` on Classic Era asks first; Cancel changes nothing.
- [ ] Without Dyre's Toolkit: one chat line, and renaming still works.

A new Bindings.xml needs a restart of the game; `/reload` is not enough.
