## 1.1.1

 - **FIX**: Minor adjustment to shadow blur ([#16](https://github.com/resengi/page_turn_animation/issues/16)). ([965766d8](https://github.com/resengi/page_turn_animation/commit/965766d8c15fc6bd5aaf5134f0d2e7864cb8fd62))

## 1.1.0

 - **FEAT**: Allowing different page shapes and extended shadows ([#15](https://github.com/resengi/page_turn_animation/issues/15)). ([e03bf4e3](https://github.com/resengi/page_turn_animation/commit/e03bf4e31c65c3ab5370e26bc58a9c55ce531c6d))

## 1.0.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: 1.0 with PageTurnView, drag to turn, any hinge and a book layout ([#12](https://github.com/resengi/page_turn_animation/issues/12)). ([f2a3306b](https://github.com/resengi/page_turn_animation/commit/f2a3306b31619b08afb80597958950b3e0d499f2))

    PageTurnView is new: a drop-in view that turns its pages by drag, tap, keys or its controller, over any edge, as a single page or an open book.
    
    Breaking changes from 0.2.1:
    - The deprecated PageTurnEdge.shadowGradientBegin and shadowGradientEnd are removed.
    - A PageTurnStyle setting out of range now throws an ArgumentError in release builds too, where the style draws a turn. An infinite shadowBlurRadius is rejected.


## 0.2.1

 - **FIX**: minor animation timing adjustment and changing gifs to webps ([#11](https://github.com/resengi/page_turn_animation/issues/11)). ([2b0a2675](https://github.com/resengi/page_turn_animation/commit/2b0a267578ef1bc5ec381ae751489bf4a02ec063))

## 0.2.0

> Note: This release has breaking changes.

 - **BREAKING** **FEAT**: Major update to visual and new features ([#10](https://github.com/resengi/page_turn_animation/issues/10)). ([9d9163c1](https://github.com/resengi/page_turn_animation/commit/9d9163c1dedb429e14f58f9e8cbfb9c1944bd468))

## 0.1.4

 - **FIX**: Reverting earlier workflow changes and updating publish step ([#8](https://github.com/resengi/page_turn_animation/issues/8)). ([4780711e](https://github.com/resengi/page_turn_animation/commit/4780711e8d8fe8de89b2a1c9251e8ec8fe007efa))
 - **FIX**: Requiring the previous steps before pushing to pub.dev ([#7](https://github.com/resengi/page_turn_animation/issues/7)). ([6fa0f6c0](https://github.com/resengi/page_turn_animation/commit/6fa0f6c0b9478ac18e2e6237327effe4071e93ad))
 - **FIX**: Tabbing error ([#6](https://github.com/resengi/page_turn_animation/issues/6)). ([57a7ab9a](https://github.com/resengi/page_turn_animation/commit/57a7ab9aa3c079057da6bd6b2495291592e2dfb6))
 - **FIX**: Ensuring the release to pub.dev step gets executed ([#5](https://github.com/resengi/page_turn_animation/issues/5)). ([eef20fcd](https://github.com/resengi/page_turn_animation/commit/eef20fcdabf929713c42844032d85f3c9db4eb6f))
 - **FIX**: Using Github App ([#4](https://github.com/resengi/page_turn_animation/issues/4)). ([52fb4cf6](https://github.com/resengi/page_turn_animation/commit/52fb4cf68aff0a3fcf1d3acdfcce9ac8b65e1768))
 - **FIX**: Patching the Melos portion of the workflow. ([a21e9bd7](https://github.com/resengi/page_turn_animation/commit/a21e9bd70ae291ab6283dd111d043d5373e3fe13))
 - **FIX**: Initial attempt at patching melos step in workflow. ([a1451291](https://github.com/resengi/page_turn_animation/commit/a145129171515e47ceb2cebd777bca28fa5279da))
 - **FEAT**: Migration of the Package from Private repo to public. ([2ac0df59](https://github.com/resengi/page_turn_animation/commit/2ac0df5967d2ea26500d8c8b51cc22209a06f768))
 - **DOCS**: Adding example and updated documentation ([#9](https://github.com/resengi/page_turn_animation/issues/9)). ([bef637c6](https://github.com/resengi/page_turn_animation/commit/bef637c6edf40305ab65df98ad3ec54145e28d2f))

## 0.1.3

 - **FIX**: Reverting earlier workflow changes and updating publish step ([#8](https://github.com/resengi/page_turn_animation/issues/8)). ([4780711e](https://github.com/resengi/page_turn_animation/commit/4780711e8d8fe8de89b2a1c9251e8ec8fe007efa))
 - **FIX**: Requiring the previous steps before pushing to pub.dev ([#7](https://github.com/resengi/page_turn_animation/issues/7)). ([6fa0f6c0](https://github.com/resengi/page_turn_animation/commit/6fa0f6c0b9478ac18e2e6237327effe4071e93ad))
 - **FIX**: Tabbing error ([#6](https://github.com/resengi/page_turn_animation/issues/6)). ([57a7ab9a](https://github.com/resengi/page_turn_animation/commit/57a7ab9aa3c079057da6bd6b2495291592e2dfb6))
 - **FIX**: Ensuring the release to pub.dev step gets executed ([#5](https://github.com/resengi/page_turn_animation/issues/5)). ([eef20fcd](https://github.com/resengi/page_turn_animation/commit/eef20fcdabf929713c42844032d85f3c9db4eb6f))
 - **FIX**: Using Github App ([#4](https://github.com/resengi/page_turn_animation/issues/4)). ([52fb4cf6](https://github.com/resengi/page_turn_animation/commit/52fb4cf68aff0a3fcf1d3acdfcce9ac8b65e1768))
 - **FIX**: Patching the Melos portion of the workflow. ([a21e9bd7](https://github.com/resengi/page_turn_animation/commit/a21e9bd70ae291ab6283dd111d043d5373e3fe13))
 - **FIX**: Initial attempt at patching melos step in workflow. ([a1451291](https://github.com/resengi/page_turn_animation/commit/a145129171515e47ceb2cebd777bca28fa5279da))
 - **FEAT**: Migration of the Package from Private repo to public. ([2ac0df59](https://github.com/resengi/page_turn_animation/commit/2ac0df5967d2ea26500d8c8b51cc22209a06f768))

## 0.1.2

 - **FIX**: Requiring the previous steps before pushing to pub.dev ([#7](https://github.com/resengi/page_turn_animation/issues/7)). ([6fa0f6c0](https://github.com/resengi/page_turn_animation/commit/6fa0f6c0b9478ac18e2e6237327effe4071e93ad))
 - **FIX**: Tabbing error ([#6](https://github.com/resengi/page_turn_animation/issues/6)). ([57a7ab9a](https://github.com/resengi/page_turn_animation/commit/57a7ab9aa3c079057da6bd6b2495291592e2dfb6))
 - **FIX**: Ensuring the release to pub.dev step gets executed ([#5](https://github.com/resengi/page_turn_animation/issues/5)). ([eef20fcd](https://github.com/resengi/page_turn_animation/commit/eef20fcdabf929713c42844032d85f3c9db4eb6f))
 - **FIX**: Using Github App ([#4](https://github.com/resengi/page_turn_animation/issues/4)). ([52fb4cf6](https://github.com/resengi/page_turn_animation/commit/52fb4cf68aff0a3fcf1d3acdfcce9ac8b65e1768))
 - **FIX**: Patching the Melos portion of the workflow. ([a21e9bd7](https://github.com/resengi/page_turn_animation/commit/a21e9bd70ae291ab6283dd111d043d5373e3fe13))
 - **FIX**: Initial attempt at patching melos step in workflow. ([a1451291](https://github.com/resengi/page_turn_animation/commit/a145129171515e47ceb2cebd777bca28fa5279da))
 - **FEAT**: Migration of the Package from Private repo to public. ([2ac0df59](https://github.com/resengi/page_turn_animation/commit/2ac0df5967d2ea26500d8c8b51cc22209a06f768))

## 0.1.1

 - **FIX**: Using Github App ([#4](https://github.com/resengi/page_turn_animation/issues/4)). ([52fb4cf6](https://github.com/resengi/page_turn_animation/commit/52fb4cf68aff0a3fcf1d3acdfcce9ac8b65e1768))
 - **FIX**: Patching the Melos portion of the workflow. ([a21e9bd7](https://github.com/resengi/page_turn_animation/commit/a21e9bd70ae291ab6283dd111d043d5373e3fe13))
 - **FIX**: Initial attempt at patching melos step in workflow. ([a1451291](https://github.com/resengi/page_turn_animation/commit/a145129171515e47ceb2cebd777bca28fa5279da))
 - **FEAT**: Migration of the Package from Private repo to public. ([2ac0df59](https://github.com/resengi/page_turn_animation/commit/2ac0df5967d2ea26500d8c8b51cc22209a06f768))

## 0.1.0

* Added `PageTurnEdge` enum to control which edge the page curls over
* Supports all four edges: top, bottom, left, right
* All eight combinations of edge and direction are supported
* `PageTurnAnimation` now accepts optional `edge` parameter
* Full backward compatibility - existing code works without changes

## 0.0.1

* Initial release with vertical page turn animation
* Realistic 3D page curl effect
* Smooth, performant animations
* Fully customizable styling via `PageTurnStyle`
* Support for forward and backward page turns
* `StaticImagePainter` helper for static image rendering
