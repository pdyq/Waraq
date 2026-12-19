import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'adaptive.dart';
import 'app_icons.dart';

const Object kChoiceNone = Object();
const Object kChoiceCancelled = Object();

Future<T?> showChoice<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required String Function(T) labelOf,
  required int initialIndex,
}) {
  if (values.isEmpty) return Future<T?>.value();
  final index = initialIndex.clamp(0, values.length - 1);
  if (!useCupertino) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (ctx) => _ChoiceSheet<T>(
        title: title,
        values: values,
        labelOf: labelOf,
        initialIndex: index,
      ),
    );
  }
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (ctx) => _ChoiceSheet<T>(
      title: title,
      values: values,
      labelOf: labelOf,
      initialIndex: index,
    ),
  );
}

/// An iOS-style choice list: a scrolling list of labelled rows with a
/// checkmark. This replaces the barrel-shaped wheel picker, which Apple only
/// uses for date and time selection.
class _ChoiceSheet<T> extends StatefulWidget {
  const _ChoiceSheet({
    required this.title,
    required this.values,
    required this.labelOf,
    required this.initialIndex,
    this.noneLabel,
    this.cancelValue,
  });

  final String title;
  final List<T> values;
  final String Function(T value) labelOf;
  final int initialIndex;
  final String? noneLabel;
  final Object? cancelValue;

  @override
  State<_ChoiceSheet<T>> createState() => _ChoiceSheetState<T>();
}

class _ChoiceSheetState<T> extends State<_ChoiceSheet<T>> {
  static const double _rowHeight = 48;
  static const double _headerHeight = 52;

  ScrollController? _controller;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final media = MediaQuery.sizeOf(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final wanted = _headerHeight +
        widget.values.length * _rowHeight +
        bottomInset +
        12;
    final height = wanted.clamp(280.0, media.height * 0.62);
    final viewport = height - _headerHeight - bottomInset;
    _controller ??= ScrollController(
      initialScrollOffset: (widget.initialIndex * _rowHeight -
              viewport / 2 +
              _rowHeight / 2)
          .clamp(0.0, double.infinity),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(26)),
        child: Material(
          color: scheme.surface,
          child: SizedBox(
            height: height,
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  SizedBox(
                    height: _headerHeight,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 64,
                            child: widget.noneLabel == null
                                ? null
                                : CupertinoButton(
                                    padding: EdgeInsets.zero,
                                    onPressed: () => Navigator.of(context)
                                        .pop(kChoiceNone),
                                    child: Text(
                                      widget.noneLabel!,
                                      textAlign: TextAlign.left,
                                    ),
                                  ),
                          ),
                          Expanded(
                            child: Text(
                              widget.title,
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                          SizedBox(
                            width: 64,
                            child: CupertinoButton(
                              padding: EdgeInsets.zero,
                              onPressed: () => Navigator.of(context)
                                  .pop(widget.cancelValue),
                              child: Text(
                                MaterialLocalizations.of(context)
                                    .cancelButtonLabel,
                                textAlign: TextAlign.right,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Divider(
                    height: 0.5,
                    thickness: 0.5,
                    color: scheme.outlineVariant.withValues(alpha: 0.6),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: _controller,
                      padding: EdgeInsets.zero,
                      itemExtent: _rowHeight,
                      itemCount: widget.values.length,
                      itemBuilder: (ctx, index) {
                        final selected = index == widget.initialIndex;
                        return CupertinoButton(
                          padding: EdgeInsets.zero,
                          pressedOpacity: 0.4,
                          onPressed: () =>
                              Navigator.of(ctx).pop(widget.values[index]),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.labelOf(widget.values[index]),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16.5,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                ),
                                if (selected)
                                  Icon(
                                    AppIcons.check,
                                    size: 20,
                                    color: scheme.primary,
                                  )
                                else
                                  const SizedBox(width: 20),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}


Future<Object?> showChoiceAllowingNone<T>(
  BuildContext context, {
  required String title,
  required List<T> values,
  required String Function(T) labelOf,
  required int initialIndex,
  required String noneLabel,
}) {
  final index = values.isEmpty ? 0 : initialIndex.clamp(0, values.length - 1);
  if (!useCupertino) {
    return showModalBottomSheet<Object?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (ctx) => _ChoiceSheet<T>(
        title: title,
        values: values,
        labelOf: labelOf,
        initialIndex: index,
        noneLabel: noneLabel,
        cancelValue: kChoiceCancelled,
      ),
    );
  }
  return showCupertinoModalPopup<Object?>(
    context: context,
    builder: (ctx) => _ChoiceSheet<T>(
      title: title,
      values: values,
      labelOf: labelOf,
      initialIndex: index,
      noneLabel: noneLabel,
      cancelValue: kChoiceCancelled,
    ),
  );
}

