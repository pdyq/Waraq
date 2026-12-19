# Page Turn Animation

A Flutter package for pages that turn like paper. `PageTurnView` is a drop-in view of pages for books, notepads and calendars, and `PageTurnAnimation` draws the same realistic page turn/curl on its own, for transitioning between any content.

[![pub package](https://img.shields.io/pub/v/page_turn_animation.svg)](https://pub.dev/packages/page_turn_animation)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Publisher](https://img.shields.io/pub/publisher/page_turn_animation.svg)](https://pub.dev/publishers/resengi.io)


<img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/hero_book.webp" width="300" alt="The book layout: the right-hand page dragged over the spine at a slant, then the left-hand page dragged back">

**[Try the live demo](https://www.resengi.io/page_turn_animation/)** to turn the pages yourself, in your browser.

## Features

The view, `PageTurnView`:

- A drop-in view of pages that turn like paper, built like `PageView`: from a list of pages or a builder
- Pages can be any Flutter widget, captured as a picture when a turn starts (except platform views; see [A Turning Page](#a-turning-page))
- Pages are live widgets: their buttons, text fields and scrolling work until a page turns
- Drag a page from anywhere to turn it forward or back; a page the drag holds follows the finger and leans toward a pull at a slant
- Optionally, a drag started near the free edge holds the free edge, which catches up with the finger (`freeEdgeGrip`)
- One page at a time, or two facing pages as an open book with an optional cover
- Every sheet has a back: plain paper, or content of your own, seen as the sheet turns and, in a book, facing the next page
- A controller to turn the pages from code and read the page shown, and callbacks as each turn starts and ends
- Any hinge (top, bottom, left, right), taken from the reading direction unless you set it
- Builds only the pages it shows and those nearest them, so a book can have any number of pages
- Does no work of its own while no page turns, pauses the animations of the pages it keeps out of sight, and frees each turn's pictures when it ends
- A screen reader's scroll actions turn the pages

The animation, `PageTurnAnimation`:

- Realistic 3D page curl effect
- Style the page's back, its shadows and how tightly it curls
- Support for forward and backward page turns
- Control which edge the page curls over (top, bottom, left, right)
- Choose the surface the turned page lies down on, from beside the stack to the back of it
- Turn the page from any point on it, not only its edge
- Lean the turn toward the pull, from straight toward the hinge to along it
- Show an image on the back of the page, or a plain color
- Drive the turn with a drag: straight, keeping the pressed spot under the finger, or leaned toward the pull
- Shadows as from a lamp over the hinge: the page's shadow on what it covers, and its shading

## Installation

Add the package to your `pubspec.yaml`:

```yaml
dependencies:
  page_turn_animation: ^1.1.1
```

Then run:

```bash
flutter pub get
```

## Quick Start

```dart
import 'package:page_turn_animation/page_turn_animation.dart';

PageTurnView.builder(
  itemCount: pages.length,
  itemBuilder: (context, index) => MyPage(pages[index]),
)
```

The view shows one page at a time. Drag a page toward its hinge to turn to the next, and the other way to turn back.

## Using PageTurnView

`PageTurnView` shows your pages and turns them like paper. It fills the space it is given, which must be bounded: it has no size of its own.

### Pages

`itemBuilder` builds each page when it is needed: the pages shown, those being turned to, and those within `preloadPages` of the pages shown. One page at a time, a turn of several pages together also builds the last page it turns, out of sight: the plain paper on the turning back has its outline. While no page turns, a page is an ordinary live widget, so its buttons, text fields and scrolling work as usual, and a touch on a part of it where nothing takes one also reaches what lies behind the view.

Left to itself, the view keeps one page on each side of the pages shown built, out of sight, or in the book layout one facing pair, so that a turn to them starts with their content ready. Out of sight, a page's animations are paused, and run on from where they would be once it is shown; timers and streams carry on. A page a turn brings in on its sheet is pictured with its animations where they paused. Out of sight, a page also takes no touches and no keyboard focus: a widget that asks for the focus as it is built there (`autofocus`) is not given it.

```dart
PageTurnView.builder(
  itemCount: book.pageCount,
  itemBuilder: (context, index) => BookPage(book, index),
  // Two pages (in the book layout, two facing pairs) on each side are kept
  // built, in place of one.
  preloadPages: 2,
)
```

With `preloadPages: 0` a page is built only when it is shown or turned to, or is the last page of a turn of several. One that a turn brings in on its sheet is then pictured as it first paints, without content that arrives later, such as an image still loading.

For a few pages known up front, give the view a list of them, as you would a `PageView`:

```dart
PageTurnView(
  children: const [TitlePage(), ContentsPage(), FirstChapter()],
)
```

### Sheets and Their Backs

Every sheet in the view has a front and a back. The view lays pages onto sheets: one at a time, each page on the front of a sheet whose back is plain paper, in the `style`'s `backgroundColor`; in the book layout, two to a sheet, so that they face each other. To build the backs yourself, give the view its sheets:

```dart
PageTurnView.sheets(
  sheetCount: months.length,
  frontBuilder: (context, index) => MonthPage(months[index]),
  backBuilder: (context, index) => MonthPicture(months[index]),
)
```

<table>
  <tr>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/backs_plain.webp" width="240" alt="A page turned slowly, with a plain paper back"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/backs_own.webp" width="240" alt="The same turn, with a back of its own: the page icon and title, faint"></td>
  </tr>
  <tr>
    <td align="center">Plain paper</td>
    <td align="center">A back of its own</td>
  </tr>
</table>

- One sheet at a time, a sheet's back is seen as the sheet turns. In the book layout a turned sheet lies back up, facing the next sheet's front, so each side can hold a month, or each month can face a picture.
- A side a builder gives null for, and every back where there is no `backBuilder`, is plain paper. Plain paper has the outline of its sheet's other side: it is drawn wherever that side paints, mirrored, so the back of a page with rounded corners has rounded corners too. Where that side is plain as well, or holds a platform view, plain paper fills its box. This holds lying flat and turning, several sheets together included.
- The controller, `onPageChanged`, the turn callbacks, `maxTurnTo` and the position a screen reader is told count positions: the number of sheets turned. One sheet at a time, position k shows the front of sheet k. In the book layout, position k shows the back of sheet k − 1 facing the front of sheet k, so the first position shows the first front alone and the last position the last back alone, and `cover` does not apply. In the book layout a screen reader is told of each side as an item of its own.
- Where a side is see-through, what lies behind the view shows through it, except while its sheet turns: then the sides beneath the turning sheet show through it. Give neighbouring sheets the same shape where that change should not show.
- `preloadPages` keeps the sides at the positions near the one shown built, and the sides a turn to one of them shows, a sheet's back among them. While a plain side is shown or turning, its sheet's other side is kept built too, out of sight, whatever `preloadPages` is.

### Turning Pages from Code

A `PageTurnController` reads the page shown and turns the pages:

```dart
final controller = PageTurnController(initialPage: 2);

PageTurnView.builder(
  controller: controller,
  onPageChanged: (page) => debugPrint('Showing page $page'),
  itemCount: pages.length,
  itemBuilder: (context, index) => MyPage(pages[index]),
)

controller.nextPage();
controller.previousPage();
controller.animateToPage(12); // One turn, straight to page 12
controller.jumpToPage(0); // No turn
```

<table>
  <tr>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/app_single.webp" width="240" alt="One page at a time: Next tapped twice, turning a page each time"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/app_book.webp" width="240" alt="The book layout: Next tapped twice, turning a sheet each time"></td>
  </tr>
  <tr>
    <td align="center">One page at a time: <code>nextPage</code>, twice</td>
    <td align="center">The book layout: <code>nextPage</code>, twice</td>
  </tr>
</table>

The controller notifies its listeners when `page`, `hasNextPage`, `hasPreviousPage` or `isAttached` changes, so a page counter and the buttons that turn the pages can listen to it:

```dart
ListenableBuilder(
  listenable: controller,
  builder: (context, _) => Row(
    children: [
      IconButton(
        onPressed: controller.hasPreviousPage ? controller.previousPage : null,
        icon: const Icon(Icons.arrow_back),
      ),
      Text('Page ${controller.page + 1}'),
      IconButton(
        onPressed: controller.hasNextPage ? controller.nextPage : null,
        icon: const Icon(Icons.arrow_forward),
      ),
    ],
  ),
)
```

- `page` is the page a turn started from until that turn ends. The futures that `nextPage`, `previousPage` and `animateToPage` return complete when their turn ends.
- `hasNextPage` and `hasPreviousPage` say whether the view has pages after and before those it shows. In the book layout the view pairs its pages, so only it knows. Both are false while the controller controls no view, which it does not until its view is built: the controller tells its listeners when it is.
- A turn asked for while another is in progress ends that one at once and starts from the page it ends on.
- `nextPage`, `previousPage`, `animateToPage` and `jumpToPage` throw a `StateError` exactly while `isAttached` is false: until a view is built with the controller, while that view's last build threw (a setting that breaks its rule, a controller page the view does not have, or an error from a builder or `maxTurnTo`), while the controller is given to two views at once, and once it is disposed. Like `setState`, they must not be called during a build.
- `animateToPage` and `jumpToPage` throw a `RangeError` for a page the view did not have when it was last built: a page added to `itemCount` (for a view of sheets, a position added by `sheetCount`) can be turned to once the view has been built with it, after the next frame.
- A controller keeps the reader's place: a view built with a controller that has controlled another starts on the page the reader was on there, as a change of layout does. Dispose the controller once nothing uses it.
- A view built before its pages exist, with none while they load, shows none and starts where the reader was once it has pages. If they do not include the controller's page, the view throws a `RangeError`, so an app restoring a saved place checks it against the page count first.

### Knowing When a Page Turns

`onPageChanged` tells of the page shown. `onTurnStart` and `onTurnEnd` tell of each turn, and `onTurnStart` of what started it, as its `cause`: the reader's drag, the controller or a screen reader (`PageTurnCause.drag`, `controller` or `screenReader`):

```dart
PageTurnView.builder(
  onTurnStart: (details) => debugPrint(
    'Turning from ${details.from} to ${details.to} by ${details.cause.name}',
  ),
  onTurnEnd: (details) =>
      debugPrint('Showing ${details.page}, landed: ${details.completed}'),
  itemCount: pages.length,
  itemBuilder: (context, index) => MyPage(pages[index]),
)
```

- A drag's turn starts as the view claims the drag.
- Each turn that starts ends once while the view lives. `completed` is true where the turn lands on the page it turned to, and false where it falls back, as a page let go short of turning does, or where the view drops it: when its layout or edge changes, it is given sheets in place of pages or pages in place of sheets, it loses a page the turn shows, `jumpToPage` shows a page, or its build throws. A view disposed while a page turns tells of no end.
- The app is told of changes in the order they happen, each callback once the one before has returned: of a page a turn lands on, `onPageChanged` and then the controller's listeners, then `onTurnEnd`, then the start of a turn that takes its place, even one these callbacks start. For a turn the view drops as it is built, `onTurnEnd` is called once the frame is done, so it may call `setState`.
- Each callback is given the change it is told of, and the controller always gives the view as it is now. So once a callback turns the pages, the callbacks still to come are told of states the view has left, and the controller's listeners only of where it is by then.
- Pages are counted as `controller.page` counts them: in the book layout, a turn's pages are the lowest of the pages shown together, and for a view of sheets they are positions.

### The Hinge

`edge` is the edge the pages turn over. Left to itself, the view takes it from the reading direction: the left edge where text runs left to right, and the right edge where it runs right to left. Use `PageTurnEdge.top` or `PageTurnEdge.bottom` for a notepad or a wall calendar.

```dart
PageTurnView.builder(
  edge: PageTurnEdge.top,
  itemCount: months.length,
  itemBuilder: (context, index) => MonthPage(months[index]),
)
```

<table>
  <tr>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/hinge_top.webp" width="200" alt="A page hinged at the top, dragged up over its hinge"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/hinge_bottom.webp" width="200" alt="A page hinged at the bottom, dragged down over its hinge"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/grip_middle_straight.webp" width="200" alt="A page hinged at the left, dragged left over its hinge"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/hinge_right.webp" width="200" alt="A page hinged at the right, dragged right over its hinge"></td>
  </tr>
  <tr>
    <td align="center">Top</td>
    <td align="center">Bottom</td>
    <td align="center">Left</td>
    <td align="center">Right</td>
  </tr>
</table>

### The Book Layout

`PageTurnLayout.book` lays the pages out as an open book:

```dart
PageTurnView.builder(
  layout: const PageTurnLayout.book(cover: true),
  itemCount: pages.length,
  itemBuilder: (context, index) => MyPage(pages[index]),
)
```

Two pages face each other across the spine, which runs through the middle of the view and is the edge the pages turn over. A page turns over the spine and lies down on the facing side, with the next page on its back. Each page is given half of the view.

<table>
  <tr>
    <th></th>
    <th>Forward</th>
    <th>Back</th>
  </tr>
  <tr>
    <th>One page at a time</th>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/grip_middle_straight.webp" width="200" alt="One page at a time: the page dragged forward over its hinge"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/single_back.webp" width="200" alt="One page at a time: a drag back brings the page before in from out of sight"></td>
  </tr>
  <tr>
    <th>Book</th>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/book_forward.webp" width="200" alt="The book layout: the right-hand page dragged forward over the spine"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/book_back.webp" width="200" alt="The book layout: the left-hand page dragged back over the spine"></td>
  </tr>
</table>

- Pages pair up from the first. With `cover: true` the first page stands alone as the book's cover, and the second and third face each other. A page with no page to face has an empty side beside it, where the view draws nothing and a touch also reaches what lies behind the view. A view of sheets lays them out as [Sheets and Their Backs](#sheets-and-their-backs) says.
- `controller.page` is the lowest of the pages shown, and `nextPage` and `previousPage` turn one sheet.
- The page that faces the one that turns forward can be dragged back: in a book read left to right, the left-hand page.
- `backTurn` sets how a turn back that runs on its own is drawn. `PageTurnBackTurn.reversed`, the default, plays the forward turn backward. `PageTurnBackTurn.turnedOver` lifts the facing page and turns it over the spine, as a drag back does.
- The layout can change on a live view, for instance when the screen is turned: the view goes on showing the reader's page, the one it started on or was asked to show or else the lowest it showed (for a view of sheets, the position, or the last the new layout has), and the pages keep their state.

### Dragging

The reader drags a page to turn it: toward the side of the edge the pages turn over to go forward, and the other way to go back. A drag goes back only where the move by which the view claims it goes further back than across. A drag claimed on the page it turns holds the paper where the view claims it, a little way into the finger's move, and keeps it under the finger: the page follows the finger and leans toward a pull at a slant. Claimed within `freeEdgeGrip` of the free edge, it holds the free edge instead, which catches up with the finger at a `maxSpeedUp` above 1. Any other drag turns its page through the drag box, where the finger's way through a share of the page's length sets how far the page is turned: a drag back in the single layout, whose page comes from out of sight, and a drag claimed off the page it turns. A page let go turns on or falls back.

<table>
  <tr>
    <th></th>
    <th>Gripped at the free edge</th>
    <th>In the middle</th>
    <th>Near the hinge</th>
  </tr>
  <tr>
    <th>Pulled straight</th>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/grip_edge_straight.webp" width="200" alt="Gripped at the free edge, pulled straight"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/grip_middle_straight.webp" width="200" alt="Gripped in the middle, pulled straight"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/grip_hinge_straight.webp" width="200" alt="Gripped near the hinge, pulled straight"></td>
  </tr>
  <tr>
    <th>Pulled at a slant</th>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/grip_edge_slant.webp" width="200" alt="Gripped at the free edge, pulled at a slant"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/grip_middle_slant.webp" width="200" alt="Gripped in the middle, pulled at a slant"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/grip_hinge_slant.webp" width="200" alt="Gripped near the hinge, pulled at a slant"></td>
  </tr>
</table>

The page a drag holds follows the finger both ways: here it is pulled in, back out, in again, then let go.

<img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/follow.webp" width="240" alt="A held page following the finger in, back out and in again, then let go">

`PageTurnDrag` holds the drag's settings:

```dart
PageTurnView.builder(
  drag: const PageTurnDrag(dragProgressThreshold: 0.5, flickSpeed: 0.3),
  itemCount: pages.length,
  itemBuilder: (context, index) => MyPage(pages[index]),
)
```

| Setting | Default | Range | What it sets |
|---------|---------|-------|--------------|
| `dragCurve` | `Curves.linear` | Any curve | How the finger's way through the drag box maps to how far the page is turned |
| `dragBoxFraction` | `0.7` | Above 0, finite | The share of the page's length that a drag through the drag box covers to turn the page all the way |
| `dragProgressThreshold` | `0.3` | Above 0, at most 1 | How far a page let go without a flick must have come to turn on: this share of the pull that brings the held paper to the hinge, or of the drag box |
| `flickSpeed` | `0.1` | Above 0, finite | The speed of a flick, in page lengths a second; a flick decides by its direction |
| `freeEdgeGrip` | `0` | 0 to 1 | The share of the page's length, in from its free edge, within which a drag holds the free edge: the edge catches up with the finger, starting `maxSpeedUp` times as fast and slowing to its speed as it arrives, and follows it from there; at a `maxSpeedUp` of 1 it stays as far behind as it started. Whether a drag holds the free edge is settled while its page lies flat |
| `maxSpeedUp` | `2` | At least 1; `double.infinity` for no limit | How many times the finger's speed held paper that isn't under the finger moves at most: the free edge catching up (`freeEdgeGrip`), or the nearest paper the turn can hold, a tenth of the page's length from the hinge, for a drag that starts nearer the hinge than that |
| `maxLeanAngle` | `90` | 0 to 90 | How far a page the drag holds leans toward a pull at a slant, at most, in degrees; at `0` it does not lean, and only the part of a pull toward the hinge turns it |

The view checks the settings as it is built and throws an `ArgumentError` naming the first that is out of its range.

The same drag, gripped a little in from the free edge, with `freeEdgeGrip` at its default and at 0.2:

<table>
  <tr>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/hold_off.webp" width="240" alt="Gripped a little in from the free edge: the paper under the finger is held"></td>
    <td><img src="https://raw.githubusercontent.com/resengi/page_turn_animation/main/assets/hold_on.webp" width="240" alt="The same drag with freeEdgeGrip 0.2: the free edge is held and catches up with the finger"></td>
  </tr>
  <tr>
    <td align="center"><code>freeEdgeGrip: 0</code></td>
    <td align="center"><code>freeEdgeGrip: 0.3</code></td>
  </tr>
</table>

With `drag: null` the view takes no drags, and is turned by the controller alone. Where the view loses its size, a page a finger holds falls back at once, and the rest of that drag turns nothing.

A drag that a widget in a page takes, such as a scrolling list's, goes to that widget. The view claims a drag forward or back as soon as a scrolling widget would, and a drag across those ways only where no widget that scrolls that way claims it first. So a list that scrolls up and down inside a page hinged at the left scrolls, and a sideways drag on it turns the page.

A mouse drag turns the pages too. Scrolling widgets take no mouse drags unless the app's `ScrollBehavior.dragDevices` says so, and where they take none the view claims a mouse drag as far on as it claims a finger's: a click that drifts a little stays a click, and a drag started on text to select selects the text. The view reads `dragDevices` from the `ScrollConfiguration` around it, as a scrolling widget without a `scrollBehavior` of its own does.

With a drag, a screen reader's scroll actions turn the pages too: the view offers one each way it has a page to turn to. Each page shown is an item of its own for a screen reader. Text in a page that isn't part of a button or other control is read together as one item, as in a `PageView`; wrap the page's content in `Semantics(explicitChildNodes: true)` to have each text read on its own.

Inside a widget that scrolls the way the pages turn, such as a `PageView` or a `TabBarView`, the view takes the drags that start on it and have a page to turn toward. While a finger holds a page, other fingers go to that widget. A drag with none, such as a drag on past the last page or toward a page `maxTurnTo` gives 0, goes to that widget, so the reader can swipe on to its next tab. A widget around the view that drags with a mouse through its own `scrollBehavior` claims a mouse drag on the view first and takes it; add the mouse to the `dragDevices` of a `ScrollConfiguration` around both for the view to take it.

### Limiting a Turn

`maxTurnTo` says how far the reader may turn toward a page, from 0 to 1. At 1 the turn can land on it; at 0 the page shown stays flat; in between, a drag turns the page no further than that share of the turn, and it falls back when let go. A value outside 0 to 1 throws an `ArgumentError` naming the page.

```dart
PageTurnView.builder(
  // A locked page lifts a little and falls back.
  maxTurnTo: (page) => isUnlocked(page) ? 1 : 0.15,
  itemCount: pages.length,
  itemBuilder: (context, index) => MyPage(pages[index]),
)
```

The view asks it about the page a reader's turn would land on: as it is built, for the pages a screen reader could turn to and the page a held sheet turns to; as a drag is about to be claimed; and as a screen reader's turn starts. A view without a `drag` never asks. So it must be cheap and have no side effects, and the view must be rebuilt when what it gives changes. A page the reader holds takes the new limit as soon as the view is rebuilt: it goes no further than the limit, moving back to it if it is past it, and turns on when let go only if the limit is then 1. It limits the reader's drags and a screen reader's scroll actions, not the controller: a screen reader is offered a scroll action only toward a page where it gives 1, and a drag toward a page where it gives 0 is left to the widgets around the view.

### Your Own Controls

The drag is the view's one gesture. Any other way of turning the pages is a widget of your own, wrapped around the view, that turns them through the controller. This one turns back on a tap in the part of the view on the side of the edge the pages turn over, and forward on a tap in the part on the opposite side:

```dart
class TapToTurn extends StatelessWidget {
  const TapToTurn({
    required this.controller,
    required this.edge,
    required this.child,
    this.fraction = 0.25,
    super.key,
  });

  /// Turns the pages.
  final PageTurnController controller;

  /// The edge the view's pages turn over.
  final PageTurnEdge edge;

  /// The view.
  final Widget child;

  /// The share of the view, on the side of [edge] and on the opposite side,
  /// that turns a page when tapped.
  final double fraction;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapUp: (details) {
        // The controller turns pages only while it controls one view.
        if (!controller.isAttached) return;
        final size = context.size!;
        final tap = details.localPosition;
        // How far the tap is from the view's side of the edge, as a share of
        // the view.
        final fromEdge = switch (edge) {
          PageTurnEdge.left => tap.dx / size.width,
          PageTurnEdge.right => 1 - tap.dx / size.width,
          PageTurnEdge.top => tap.dy / size.height,
          PageTurnEdge.bottom => 1 - tap.dy / size.height,
        };
        if (fromEdge <= fraction) {
          controller.previousPage();
        } else if (fromEdge >= 1 - fraction) {
          controller.nextPage();
        }
      },
      child: child,
    );
  }
}
```

```dart
TapToTurn(
  controller: controller,
  edge: PageTurnEdge.left,
  child: PageTurnView.builder(
    controller: controller,
    edge: PageTurnEdge.left,
    itemCount: pages.length,
    itemBuilder: (context, index) => MyPage(pages[index]),
  ),
)
```

A tap on a widget in a page that takes taps itself, such as a button, goes to that widget, and a drag still turns the page. The [example app](example/lib/main.dart) has this widget and one that turns the pages with the arrow keys.

### Timing and Style

A turn that runs on its own takes `duration`, 650 milliseconds unless you set it: all of it from the controller or a screen reader, and its share for a page let go part-way. It follows `curve`, `Curves.decelerate` unless you set it. A negative `duration` throws an `ArgumentError`. Where less motion is asked for, by the device's accessibility settings or by the app through `MediaQuery.disableAnimations`, such a turn ends at once. `style` is the `PageTurnStyle` the turning page is drawn with; see [Customization](#customization).

### A Turning Page

- While a page turns it is drawn from a picture of it, and of the page on its back, taken when the turn is first drawn and again when the view's size, the screen's pixel ratio or, where a picture holds plain paper, the `backgroundColor` changes, so content that moves, such as a video or a running animation, does not move on the turning page. The plain back of a page turning alone needs no picture.
- The picture is taken at the screen's pixel ratio, so a view shown larger than its own size, as when zoomed in or scaled up by a `FittedBox`, turns a softer page than the one at rest. A picture is held only while the page turns and freed when the turn ends.
- The picture is of the page's own box: what a page paints outside it, such as a shadow, is not on the turning page.
- A page that cannot be made into a picture, such as one that holds a platform view Flutter draws as a layer of its own (a `PlatformViewLayer`), as on iOS and the web, has the failure reported once for the turn, naming the page (for a platform view, a `FlutterError` saying so), and the turn runs undrawn, the pages on its sheet out of sight until it ends.
- The turning page is drawn past the view's bounds: past the hinge and past its sides, further where it leans, and a little past its free edge ([how far](#basic-animation-stack-pattern)). Wrap the view in a `ClipRect` to keep the page inside.
- While a page turns, the pages take no touches, and a touch on a page stops at the view.

## Drawing a Turn Yourself with PageTurnAnimation

`PageTurnView` draws its turns with the page turn that `PageTurnAnimation` draws: one page turn from an image you supply, driven by an animation of yours. Use it for a transition of your own:

```dart
import 'package:page_turn_animation/page_turn_animation.dart';

// In your widget with an AnimationController:
PageTurnAnimation(
  image: capturedImage,
  animation: animationController,
  direction: PageTurnDirection.forward,
)
```

### Capturing Widget Content

The page turn draws a `ui.Image`. Capture your content into one once it has been laid out and painted, at the device's pixel ratio so the page is as sharp as the content, and dispose of the image once you no longer need it:

```dart
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

class MyAnimatedWidget extends StatefulWidget {
  const MyAnimatedWidget({super.key});

  @override
  State<MyAnimatedWidget> createState() => _MyAnimatedWidgetState();
}

class _MyAnimatedWidgetState extends State<MyAnimatedWidget>
    with SingleTickerProviderStateMixin {
  final GlobalKey _repaintKey = GlobalKey();
  late final AnimationController _controller;
  ui.Image? _capturedImage;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
  }

  // Call once the content has been painted, for instance from
  // WidgetsBinding.instance.addPostFrameCallback.
  Future<void> _captureWidget() async {
    final boundary = _repaintKey.currentContext!.findRenderObject()
        as RenderRepaintBoundary;
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    if (!mounted) {
      image.dispose();
      return;
    }
    setState(() {
      _capturedImage?.dispose();
      _capturedImage = image;
    });
  }

  @override
  void dispose() {
    _capturedImage?.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: _repaintKey,
      child: YourContentWidget(),
    );
  }
}
```

### Basic Animation Stack Pattern

For smooth transitions, layer your content in a stack:

```dart
Stack(
  children: [
    // Layer 1: Destination content (what's revealed)
    Positioned.fill(
      child: NewPageContent(),
    ),
    
    // Layer 2: Animated page (curls away)
    if (_capturedImage != null)
      PageTurnAnimation(
        image: _capturedImage!,
        animation: _controller,
        direction: PageTurnDirection.forward,
      ),
  ],
)
```

As it turns, the page is drawn outside the widget's box: up to about 60% of its length past the hinge at the default settings (a little over its whole length at most, with other completion angles, curl intensities and finger starts) and up to about a sixth of its width past each side, or, leaned, about half its length if that is more. It also reaches a little past its free edge, by under 1% of its length.

### Edge and Direction

`direction` says whether the page turns away from view, `PageTurnDirection.forward`, or into view, `PageTurnDirection.backward`: a backward turn is the forward turn from its end back to its start. `edge` is the edge the page turns over, `PageTurnEdge.top` unless you set it:

```dart
// A book read left to right: the right-hand page turns over its left edge,
// the spine.
PageTurnAnimation(
  image: currentPageImage,
  animation: controller,
  direction: PageTurnDirection.forward,
  edge: PageTurnEdge.left,
)

// The page before comes back into view over the same edge.
PageTurnAnimation(
  image: previousPageImage,
  animation: controller,
  direction: PageTurnDirection.backward,
  edge: PageTurnEdge.left,
)
```

| Edge | Bound like | `forward` | `backward` |
|------|------------|-----------|------------|
| `top` | A notepad or wall calendar (default) | Curls up and away over the top edge | Curls down into view from the top edge |
| `bottom` | A pad bound at the bottom | Curls down and away over the bottom edge | Curls up into view from the bottom edge |
| `left` | A book read left to right | Curls left and away over the left edge | Curls right into view from the left edge |
| `right` | A book read right to left, such as manga | Curls right and away over the right edge | Curls left into view from the right edge |

### Choosing Where the Page Lands

The `completionAngle` parameter sets the surface the turned page lies down on, in degrees around the hinge from the page's place on the stack, from 180 to 360:

```dart
// Lands flat beside the stack, like a book's facing page
PageTurnAnimation(
  image: currentPageImage,
  animation: controller,
  direction: PageTurnDirection.forward,
  edge: PageTurnEdge.left,
  completionAngle: 180,
)
```

| Completion angle | Where the page lands |
|------------------|----------------------|
| `180` | Flat on the desk beside the stack |
| `225` | A surface sloping down at 45 degrees on the far side |
| `270` | Straight down past the hinge |
| `360` | Flat on the back of the stack (default) |

Short of 360, the part nearest the hinge lands first and the far part of the page curls back the other way and lands last.

### The Back of the Page

The `backImage` parameter puts an image on the back of the page. It shows wherever the page's back faces the viewer as it turns, stretched over the page like the front image, with the shading over it. It reads correctly once the page has turned 180°, lying beside the stack, on every edge: in a book, for instance, the back of a right-hand page is the left-hand page that follows. In either direction it is the back of the page that turns: a backward turn starts where the forward turn ends, so at a completion angle of 180 with the page lying beside the stack, its back showing. Each image supplies the coverage of the side it paints, including that side's shadow. For a sheet with the same shape on both sides, supply matching alpha coverage mirrored over the hinge. Without a `backImage`, the back is the plain `backgroundColor`, in the outline of the front image; its colour's alpha also controls its opacity.

```dart
PageTurnAnimation(
  image: rightPageImage,
  backImage: nextLeftPageImage,
  animation: controller,
  direction: PageTurnDirection.forward,
  edge: PageTurnEdge.left,
  completionAngle: 180,
)
```

### Turning From a Point on the Page

The `fingerStart` parameter sets where on the page the turn starts, as a share of the page's length from the free edge, from 0 (the edge, the default) to 0.9 (near the hinge). From further in, the finger first pushes the page toward the hinge into an arch, then the page lifts off and turns:

```dart
PageTurnAnimation(
  image: currentPageImage,
  animation: controller,
  direction: PageTurnDirection.forward,
  fingerStart: 0.3,
)
```

### Leaning the Turn

The `leanAngle` parameter leans the turn toward the pull: the angle, in degrees, of the pull from straight toward the hinge, from -90 to 90. At 0, the default, the page turns as one piece, the same all along the hinge, and so it does at less than 1e-4 from 0. Positive leans the pull toward the hinge's far end as well (down the page for a left or right hinge, right for a top or bottom one), and 90 is along the hinge; negative leans it toward the hinge's start.

The `fingerAcross` parameter sets where across the page, along the hinge, the finger pressed it, as a share of the hinge's length from its start (the top of the page for a left or right hinge, its left for a top or bottom one), from 0 to 1; the default is 0.5, the middle. With the finger start, it is the spot the finger pressed. A leaned page turns about lines that fan out from along the hinge to the line through that spot square to the pull, so the paper never stretches. With a lean angle of 0 the turn is the same wherever across the page the spot is. Where the turn ends behind the stack, the lean eases out over its last 30%, so the page ends as a straight turn does, just hidden; on a page much longer than its hinge, or much shorter, more of its leaned paper than of a straight page's can still be in sight up to the last 1% of the turn.

```dart
PageTurnAnimation(
  image: currentPageImage,
  animation: controller,
  direction: PageTurnDirection.forward,
  fingerStart: 0.3,
  fingerAcross: 0.8,
  leanAngle: 25,
)
```

`PageTurnInputs` holds the standard values and accepted ranges of `completionAngle`, `fingerStart`, `fingerAcross` and `leanAngle`; a value outside its range throws an `ArgumentError`.

### Dragging the Page

`PageTurnDragProgress` turns a drag into the turn's progress, keeping the spot the finger pressed under the finger along the turn. Set the finger start from where the drag begins, and draw the turn with the same page length, style, completion angle and finger start, with no curve on the progress:

```dart
// When the drag begins, with the finger at `position` on a page of `size`
// turning over `edge`, `along` logical pixels from the hinge:
final pageLength = edge.isVerticalAxis ? size.height : size.width;
final onAxis = edge.isVerticalAxis ? position.dy : position.dx;
final along = edge.requiresCoordinateFlip ? pageLength - onAxis : onAxis;
final fingerStart = (1 - along / pageLength).clamp(
  PageTurnInputs.minFingerStart,
  PageTurnInputs.maxFingerStart,
);
final drag = PageTurnDragProgress(
  pageLength: pageLength,
  fingerStart: fingerStart,
);

// On each move, with `travel` the finger's distance toward the hinge so far:
controller.value = drag.progressFor(travel, current: controller.value);

// When the finger lifts:
controller.animateTo(1); // or controller.animateBack(0)
```

Until the pressed spot reaches the hinge, the turn keeps it under the finger along the turn, apart from the first 3% of a page of travel, over which the page's lift is spread out; after that the rest of the turn finishes within the next page length of travel. Where keeping the spot under the finger would rush through the turn, as while the page swings up and the spot rises without moving across the screen, the turn moves no faster than the whole turn per sixteenth of a page of travel, the spot a little ahead of the finger going in and behind it coming out. Across the turn, the page is drawn wider the higher it rises, so a spot away from its middle moves a little outward.

To lean the turn toward the pull, `follow` takes the finger's move on screen from where it holds the page instead, and gives the progress and the lean angle together. It takes the move apart along the page, toward the hinge, and along the hinge; a move away from the hinge counts as none toward it. The progress is `progressFor` the finger's travel along the pull, and the lean angle is the pull's angle. A leaned turn does not keep the pressed spot under the finger: on a 600 by 400 page hinged at its left edge, for example, pressed 180 px in from its free edge halfway down, a pull of 120 px toward the hinge and 60 px down leans the turn about 27° and draws the pressed spot about 20 px from the finger. Draw the turn with the finger across of where the drag holds the page, and the lean angle. Once the finger lifts, `settlingLean` eases the lean to 0 in step with the progress as the turn settles, so the page arrives straight:

```dart
// When the drag begins, also at `across` logical pixels along the hinge from
// its start, on a hinge `hingeLength` long:
final fingerAcross = (across / hingeLength).clamp(
  PageTurnInputs.minFingerAcross,
  PageTurnInputs.maxFingerAcross,
);

// On each move, with `moved` the finger's move on screen so far:
final turn = drag.follow(moved, edge: edge, current: controller.value);
controller.value = turn.progress;
leanAngle = turn.leanAngle;

// Once the finger lifts, with the lean angle `leanWhenReleased` and the
// progress `releasedAt` then, on each frame as the turn settles at 1 (or back
// at 0):
leanAngle = PageTurnDragProgress.settlingLean(
  leanAngle: leanWhenReleased,
  releasedAt: releasedAt,
  settlesAt: 1,
  progress: controller.value,
);
```

The drag drives a forward turn. To drag back a page that has turned 180° and lies flat beside the stack, as in a book, turn it forward again over the hinge, which is now its opposite edge: a page turned over `left` comes back over `right`, and one turned over `top` over `bottom`. Draw it where it lies, with a completion angle of 180, its back (the side facing up) as the `image` and its front as the `backImage`. `PageTurnView`'s book layout drags a page back this way.

### Using StaticImagePainter

When you need to display a captured image without animation (useful for layering):

```dart
Stack(
  children: [
    // Static current page
    CustomPaint(
      painter: StaticImagePainter(image: currentPageImage),
      size: Size.infinite,
    ),
    
    // Animated previous page coming down
    PageTurnAnimation(
      image: previousPageImage,
      animation: controller,
      direction: PageTurnDirection.backward,
    ),
  ],
)
```

## Customization

### PageTurnStyle

Customize the visual appearance with `PageTurnStyle`:

```dart
PageTurnAnimation(
  image: image,
  animation: controller,
  direction: PageTurnDirection.forward,
  style: const PageTurnStyle(
    backgroundColor: Color(0xFFF5F5F5),
    shadowOpacity: 0.8,
    curlIntensity: 1.2,
  ),
)
```

### Style Properties

| Property | Type | Default | Description |
|----------|------|---------|-------------|
| `backgroundColor` | `Color` | `Colors.white` | Color of the page's back when there is no `backImage` |
| `shadowColor` | `Color` | `Colors.black` | Color of the page's shadow and shading; its alpha is not used |
| `shadowOpacity` | `double` | `0.9` | How dark the shadow and shading are, from 0 (off) to 1 (the darkest: `shadowColor` at 60% opacity) |
| `shadowBlurRadius` | `double` | `20.0` | How soft the shadow is, in logical pixels: the blur radius of the shadow of paper a page length above the surface under it; lower paper's shadow is blurred less, and is sharp where the paper meets the surface. Under about 0.866 the whole shadow is sharp (finite, at least 0) |
| `shadowBeyondPage` | `bool` | `false` | Whether the shadow may fall up to a page length past the page's sides and far end |
| `lampDistanceFromPage` | `double` | `2.0` | How far above the hinge the lamp is, in page lengths (finite, more than 1) |
| `segments` | `int` | `100` | How many strips the curl is drawn in: more is smoother, fewer is faster (at least 1) |
| `curlIntensity` | `double` | `1.0` | How tightly the page rolls (finite, more than 0) |

A setting outside its range throws an `ArgumentError` where the style draws a turn: in `PageTurnAnimation`, `PageTurnView` and `PageTurnDragProgress`.

### Shadows

The shadows are drawn as from a lamp along the hinge, `lampDistanceFromPage` page lengths above it; a page length is the page's length from the hinge to its free edge.

- **The page's shadow** falls on the content beneath the page and on the surface the page lands on beyond the hinge (see [Choosing Where the Page Lands](#choosing-where-the-page-lands)): the paper cast down by the lamp, in one darkness where the paper is opaque, blurred like a `BoxShadow` of `shadowBlurRadius` where the paper is a page length above the surface, and less the lower it is, in proportion to its height: sharp where the paper meets the surface, and softer the higher the paper is. It is blurred at a few heights, each half the one above, down to the lowest blurred by at least 1 logical pixel (as a sigma); paper between two of them casts its shadow at both, the more at the nearer, and paper below the lowest casts it both there and sharp. Each part of the page casts the coverage of its side facing the lamp, as the lamp sees the paper: where that side paints nothing, as outside rounded corners or in a hole, it contributes no shadow, and partly see-through paper contributes a lighter shadow. Blur softens the resulting coverage, and may spread it beyond its sharp outline. Paper lying on a receiving surface casts no shadow on itself. By default, the shadow stays within the page's own area, and beyond the hinge within a page length of it. With `shadowBeyondPage: true` it may also fall up to a page length past the sides of both and past the far end of the page's own area, as a shadow does on the table a page lies on: there it is drawn over what was painted before the page's widget and under what is painted after it, and a clip around the widget cuts it.
- **Shading**: paper turned away from the lamp is drawn darker than flat paper. Shading changes the colour of the paper without increasing its opacity.

Both are drawn in `shadowColor`, whose alpha is not used: the shadow of opaque paper at 60% of `shadowOpacity`, and the shading at no more than that. A nearer lamp throws the shadow further out. `shadowOpacity: 0` turns the shadows off, and they are then not worked out in any frame.

```dart
PageTurnStyle(
  shadowOpacity: 0.6,
  shadowBlurRadius: 30,
  lampDistanceFromPage: 3,
)
```

### Using copyWith

```dart
// Start with defaults and customize specific properties
final customStyle = PageTurnStyle.defaults.copyWith(
  shadowOpacity: 0.7,
  curlIntensity: 0.8,
);
```

## Best Practices

These are for `PageTurnAnimation`; `PageTurnView` captures its pages and drives its turns itself.

### Animation Controllers

1. **Use CurvedAnimation** for natural motion, except for a turn a drag drives, whose progress takes no curve ([Dragging the Page](#dragging-the-page)):
   ```dart
   final curved = CurvedAnimation(
     parent: controller,
     curve: Curves.easeOut,      // Forward animation
     reverseCurve: Curves.easeIn, // Reverse animation
   );
   ```

2. **Match duration to content size**: Larger content may need longer durations

### Performance Tips

- Lower `segments` value (e.g., 50-80) for better performance on lower-end devices
- A page much longer along its hinge than across, such as a wide strip turning over its long edge, costs the most when leaned, in proportion to `segments`: lower `segments` for it
- Set `shadowOpacity: 0` to skip the shadows' work each frame
- Each height the shadow is blurred at costs up to one more blurred draw per side of the page on each surface: 4 heights at the default `shadowBlurRadius` of 20, and about one more each time it doubles. Under about 0.866 the shadow is sharp and drawn without blurring
- Avoid capturing images during animations
- Consider caching captured images for repeated animations

## API Reference

### PageTurnView

A view of pages that turn like paper. See [Using PageTurnView](#using-pageturnview).

```dart
const PageTurnView.builder({
  required int itemCount,
  required IndexedWidgetBuilder itemBuilder,
  PageTurnController? controller,
  ValueChanged<int>? onPageChanged,
  ValueChanged<PageTurnStartDetails>? onTurnStart,
  ValueChanged<PageTurnEndDetails>? onTurnEnd,
  PageTurnEdge? edge, // From the reading direction
  PageTurnLayout layout = const PageTurnLayout.single(),
  PageTurnDrag? drag = const PageTurnDrag(),
  double Function(int page)? maxTurnTo,
  int preloadPages = 1,
  Duration duration = const Duration(milliseconds: 650),
  Curve curve = Curves.decelerate,
  PageTurnStyle style = const PageTurnStyle(),
})

PageTurnView({
  required List<Widget> children,
  // The settings PageTurnView.builder takes after its pages.
})

const PageTurnView.sheets({
  required int sheetCount,
  required NullableIndexedWidgetBuilder frontBuilder,
  NullableIndexedWidgetBuilder? backBuilder, // Plain backs
  // The settings PageTurnView.builder takes after its pages.
})
```

### PageTurnController

Reads the page a `PageTurnView` shows and turns its pages from code: `initialPage`, `page`, `hasNextPage`, `hasPreviousPage`, `isAttached`, `nextPage()`, `previousPage()`, `animateToPage(page)` and `jumpToPage(page)`. It notifies its listeners when `page`, `hasNextPage`, `hasPreviousPage` or `isAttached` changes. See [Turning Pages from Code](#turning-pages-from-code).

### PageTurnStartDetails and PageTurnEndDetails

What `onTurnStart` and `onTurnEnd` are told: the pages a turn starts `from` and turns `to` and its `cause`, and the `page` shown once it ends and whether it `completed`. See [Knowing When a Page Turns](#knowing-when-a-page-turns).

### PageTurnCause

Enum defining what started a turn:
- `drag`: The reader's drag, as the view claims it
- `controller`: The controller's `nextPage`, `previousPage` or `animateToPage`
- `screenReader`: A screen reader's scroll action

### PageTurnLayout

How a `PageTurnView` lays out its sheets:
- `PageTurnLayout.single()`: One sheet at a time (default)
- `PageTurnLayout.book({cover, backTurn})`: Two facing sides, as an open book

### PageTurnBackTurn

Enum defining how the book layout draws a turn back that runs on its own:
- `reversed`: The forward turn played backward (default)
- `turnedOver`: The facing page turns over the spine, as a drag back turns it

### PageTurnDrag

The settings of the reader's drag on a `PageTurnView`, compared by value (`==`), with `copyWith` and `toString`. See [Dragging](#dragging).

### PageTurnAnimation

Draws one page turn of an image you supply, driven by your animation, for a transition of your own. See [Drawing a Turn Yourself with PageTurnAnimation](#drawing-a-turn-yourself-with-pageturnanimation).

```dart
const PageTurnAnimation({
  required ui.Image image,
  required Animation<double> animation,
  required PageTurnDirection direction,
  PageTurnEdge edge = PageTurnEdge.top,
  ui.Image? backImage,
  double completionAngle = PageTurnInputs.standardCompletionAngle, // 360
  double fingerStart = PageTurnInputs.standardFingerStart, // 0
  double fingerAcross = PageTurnInputs.standardFingerAcross, // 0.5
  double leanAngle = PageTurnInputs.standardLeanAngle, // 0
  PageTurnStyle style = const PageTurnStyle(),
})
```

### PageTurnEdge and PageTurnDirection

The edge the page turns over (`top`, `bottom`, `left`, `right`), and whether it turns away from view (`forward`) or into view (`backward`). See [Edge and Direction](#edge-and-direction). An edge's `isVerticalAxis` (the page's length runs down the screen) and `requiresCoordinateFlip` (distances from the hinge are measured back from the bottom or right) measure a drag on the page, as in [Dragging the Page](#dragging-the-page); `apart` takes a move on screen apart into how far it goes toward the hinge and along it.

### PageTurnStyle

Configuration class for visual styling. See [Customization](#customization) for details.

### PageTurnInputs

The standard values and accepted ranges of the completion angle (180 to 360 degrees), the finger start (0 to 0.9), the finger across (0 to 1) and the lean angle (-90 to 90 degrees); `isValidCompletionAngle`, `isValidFingerStart`, `isValidFingerAcross` and `isValidLeanAngle`, which say whether a value is in its range; and `validate`, which throws an `ArgumentError` for a value outside its range.

### PageTurnDragProgress

Turns a drag's travel toward the hinge into the turn's progress, or the finger's move on screen into the progress and lean angle together, and eases the lean out as the turn settles. `hingeProgress` is the progress at which the pressed spot reaches the hinge. See [Dragging the Page](#dragging-the-page).

### StaticImagePainter

A `CustomPainter` for rendering static captured images:

```dart
CustomPaint(
  painter: StaticImagePainter(image: yourImage),
  size: Size.infinite,
)
```

## License

MIT License - see [LICENSE](LICENSE) for details.

## Contributing

Contributions are welcome! Please feel free to submit issues and pull requests on [GitHub](https://github.com/resengi/page_turn_animation).